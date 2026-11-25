extends Node2D

const EnemyHitCooldown = preload("res://scenes/combat/hurtbox/enemy_hit_cooldown.gd")

signal defeated

enum State { PATROL, CHARGE, FIRE, RECOVER, BREAK }
const STOMPS_TO_DEFEAT := 3
const CONTACT_BOX := Rect2(-32.0, -31.0, 64.0, 77.0)
const BEAM_HALF_HEIGHT := 4.0

@export var patrol_range := 105.0
@export var patrol_period := 5.8
@export var patrol_phase := 0.0
@export var accent := Color("#e49aff")
@export var beam_y := 552.0
@export var left_edge := 70.0
@export var right_edge := 1210.0

var health := STOMPS_TO_DEFEAT
var state := State.PATROL
var time := 0.0
var duration := 1.0
var clock := 0.0
var hit_flash := 0.0
var direction := -1.0
var _origin: Vector2
var _patrol_time := 0.0
var _beam_hit := false
var _player: CharacterBody2D
@onready var _hurtbox: Area2D = get_node_or_null("Hurtbox")

func _ready() -> void:
	preload("res://scenes/vfx/combat_actor_vfx.gd").attach(self, "drone")
	_origin = position
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	reset_fight()

func reset_fight() -> void:
	EnemyHitCooldown.clear(self)
	visible = true
	set_physics_process(true)
	health = STOMPS_TO_DEFEAT
	direction = -1.0
	clock = 0.0
	hit_flash = 0.0
	_patrol_time = 0.0
	position = _patrol_position()
	reset_physics_interpolation()
	_beam_hit = false
	if is_instance_valid(_hurtbox):
		_hurtbox.set_deferred("monitorable", true)
	_set_state(State.PATROL, 1.0)

func deactivate_defeated() -> void:
	EnemyHitCooldown.clear(self)
	health = 0
	visible = false
	set_physics_process(false)
	if is_instance_valid(_hurtbox):
		_hurtbox.set_deferred("monitorable", false)
	queue_redraw()

func _set_state(next: State, seconds: float) -> void:
	state = next
	time = 0.0
	duration = seconds

func head_y() -> float:
	return _contact_bounds().position.y

func _contact_bounds() -> Rect2:
	return Rect2(global_position + CONTACT_BOX.position, CONTACT_BOX.size)

func touches_body(player_bounds: Rect2) -> bool:
	return health > 0 and _contact_bounds().intersects(player_bounds)

func try_stomp(from: Vector2, to: Vector2, half_width: float) -> bool:
	var bounds := _contact_bounds()
	var top := bounds.position.y
	if health == 0 or from.y > top or to.y < top or to.y <= from.y:
		return false
	var crossing_x := lerpf(from.x, to.x, inverse_lerp(from.y, to.y, top))
	if crossing_x + half_width <= bounds.position.x or crossing_x - half_width >= bounds.end.x:
		return false
	if not EnemyHitCooldown.try_start(self):
		return true
	_apply_hit()
	return true

func receive_hit(damage: int, _direction: Vector2, _point: Vector2) -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if health <= 0 or damage <= 0 or (is_instance_valid(_player) and _player.is_dead):
		return false
	if not EnemyHitCooldown.try_start(self):
		return false
	_apply_hit()
	return true

func _apply_hit() -> void:
	health = maxi(0, health - 1)
	hit_flash = 0.23
	if health == 0:
		if is_instance_valid(_hurtbox):
			_hurtbox.set_deferred("monitorable", false)
		_set_state(State.BREAK, 0.72)
		defeated.emit()
	elif state == State.CHARGE or state == State.FIRE:
		_set_state(State.RECOVER, 1.7)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if not is_instance_valid(_player) or _player.is_dead:
		return
	clock += delta
	time = minf(time + delta, duration)
	hit_flash = maxf(0.0, hit_flash - delta)
	if health > 0:
		_patrol_time += delta * lerpf(0.25, 1.0, 1.0 - hit_flash / 0.23)
		position = _patrol_position()
	match state:
		State.CHARGE:
			if time >= duration:
				_set_state(State.FIRE, 0.17)
				_check_beam()
		State.FIRE:
			_check_beam()
			if time >= duration:
				_set_state(State.RECOVER, 1.75)
		State.RECOVER:
			if time >= duration:
				_set_state(State.PATROL, 1.0)
	queue_redraw()

func _patrol_position() -> Vector2:
	var angle := _patrol_time * TAU / patrol_period + patrol_phase
	return _origin + Vector2(sin(angle) * patrol_range, 0.0)

func begin_charge() -> void:
	direction = -1.0 if _player.global_position.x < global_position.x else 1.0
	_beam_hit = false
	_set_state(State.CHARGE, 1.35)

func _beam_start() -> Vector2:
	return Vector2(position.x + direction * 25.0, beam_y)

func _beam_end() -> Vector2:
	return Vector2(left_edge if direction < 0.0 else right_edge, beam_y)

func _check_beam() -> void:
	if _beam_hit:
		return
	var start := _beam_start()
	var end := _beam_end()
	var beam := Rect2(minf(start.x, end.x), beam_y - BEAM_HALF_HEIGHT,
		absf(end.x - start.x), BEAM_HALF_HEIGHT * 2.0)
	var shape := _player.get_node("HurtboxArea/CollisionShape2D") as CollisionShape2D
	var half_size := (shape.shape as RectangleShape2D).size * 0.5
	var player_center := to_local(shape.global_position) + position
	if beam.intersects(Rect2(player_center - half_size, half_size * 2.0)):
		_beam_hit = true
		_player.take_damage(1, global_position)

func _draw() -> void:
	if state != State.CHARGE and state != State.FIRE:
		return
	var start := _beam_start() - position
	var end := _beam_end() - position
	var ratio := time / duration
	if state == State.CHARGE:
		var warning := Color(accent, 0.24 + ratio * 0.59)
		draw_dashed_line(start, end, warning, 1.4, 13.0, true, true)
		draw_arc(start, lerpf(16.0, 7.0, ratio), -PI * 0.5,
			-PI * 0.5 + TAU * ratio, 32, Color("#ffe8fc"), 1.6, true)
		draw_circle(start, 2.0 + ratio * 2.0, warning, true, -1, true)
		return
	var fade := 1.0 - smoothstep(0.38, 1.0, ratio) * 0.85
	draw_line(start, end, Color(accent, 0.16 * fade), 17.0, true)
	draw_line(start, end, Color("#e86aff", 0.58 * fade), BEAM_HALF_HEIGHT * 2.0, true)
	draw_line(start, end, Color("#fff4ff", fade), 2.0, true)
	for i in range(8):
		var offset := fposmod(i * 0.125 + ratio * 0.36, 1.0)
		var glint := start.lerp(end, offset)
		var hue := accent.lerp(Color("#d4fff8"), 0.55)
		draw_line(glint - Vector2(direction * 11.0, 0), glint, Color(hue, fade), 4.0, true)
	draw_arc(start, 7.0 + 9.0 * ratio, 0, TAU, 32, Color(accent, fade), 1.8, true)
	draw_circle(start, 3.5, Color("#fff4ff", fade), true, -1, true)

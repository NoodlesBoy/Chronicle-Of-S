extends Node2D

const EnemyHitCooldown = preload("res://scenes/combat/hurtbox/enemy_hit_cooldown.gd")

const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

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
var intro_paused := false
var _origin: Vector2
var _patrol_time := 0.0
var _beam_hit := false
var _player: CharacterBody2D
var _beam_vfx: Node2D
var _discharge := 1.0
var _discharge_start := Vector2.ZERO
var _discharge_end := Vector2.ZERO
@onready var _glow := PARTICLES.soft_texture()
@onready var _hurtbox: Area2D = get_node_or_null("Hurtbox")

func _ready() -> void:
	var feedback := preload("res://scenes/vfx/combat_actor_vfx.gd").attach(self, "drone")
	if is_instance_valid(feedback):
		# The muzzle owns the warning silhouette. Keep the shared release event.
		feedback.self_modulate.a = 0.0
	_beam_vfx = Node2D.new()
	_beam_vfx.name = "BeamVFX"
	_beam_vfx.z_index = 1
	_beam_vfx.draw.connect(_draw_beam_vfx)
	add_child(_beam_vfx)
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
	_discharge = 1.0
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
	_discharge = 1.0
	visible = false
	set_physics_process(false)
	if is_instance_valid(_hurtbox):
		_hurtbox.set_deferred("monitorable", false)
	_beam_vfx.queue_redraw()

func _set_state(next: State, seconds: float) -> void:
	if next == State.RECOVER and state == State.FIRE:
		_discharge_start = _beam_start()
		_discharge_end = _beam_end()
		_discharge = 0.0
	state = next
	time = 0.0
	duration = seconds
	_beam_vfx.queue_redraw()

func head_y() -> float:
	return _contact_bounds().position.y

func _contact_bounds() -> Rect2:
	return Rect2(global_position + CONTACT_BOX.position, CONTACT_BOX.size)

func touches_body(player_bounds: Rect2) -> bool:
	return health > 0 and _contact_bounds().intersects(player_bounds)

func is_parryable_attack() -> bool:
	return health > 0 and (state == State.CHARGE or state == State.FIRE)

func _play_sfx(key: String, variation: float = 0.05) -> void:
	if not is_inside_tree():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", key, variation, global_position)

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
	_apply_hit(Vector2.UP, Vector2(crossing_x, top))
	return true

func receive_hit(damage: int, hit_dir: Vector2, point: Vector2) -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if health <= 0 or damage <= 0 or (is_instance_valid(_player) and _player.is_dead):
		return false
	if not EnemyHitCooldown.try_start(self):
		return false
	_apply_hit(hit_dir, point)
	return true

func _apply_hit(hit_dir: Vector2 = Vector2.UP, point: Vector2 = Vector2.ZERO) -> void:
	health = maxi(0, health - 1)
	hit_flash = 0.23
	if get_parent() != null and is_inside_tree():
		var hit_pos := point if point != Vector2.ZERO else global_position
		var bdir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector2.UP
		if health == 0:
			VFX_ART.spawn_spark_burst(get_parent(), global_position, Vector2.UP, 16, accent.lightened(0.2), 1.15)
			VFX_ART.spawn_spark_burst(get_parent(), global_position, bdir, 10, Color(0.45, 0.96, 1.0, 1.0), 0.95)
		else:
			VFX_ART.spawn_spark_burst(get_parent(), hit_pos, bdir, 8, accent.lightened(0.25), 0.85)
	if health == 0:
		_play_sfx("monster_death", 0.06)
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
		_beam_vfx.queue_redraw()
		return
	if intro_paused:
		return
	clock += delta
	_discharge = minf(1.0, _discharge + delta / 0.23)
	time = minf(time + delta, duration)
	hit_flash = maxf(0.0, hit_flash - delta)
	if health > 0:
		_patrol_time += delta * lerpf(0.25, 1.0, 1.0 - hit_flash / 0.23)
		position = _patrol_position()
	match state:
		State.CHARGE:
			if time >= duration:
				_set_state(State.FIRE, 0.17)
				_play_sfx("monster_laser", 0.05)
				_check_beam()
		State.FIRE:
			_check_beam()
			if time >= duration:
				_set_state(State.RECOVER, 1.75)
		State.RECOVER:
			if time >= duration:
				_set_state(State.PATROL, 1.0)
	if state != State.PATROL:
		_beam_vfx.queue_redraw()

func _patrol_position() -> Vector2:
	var angle := _patrol_time * TAU / patrol_period + patrol_phase
	return _origin + Vector2(sin(angle) * patrol_range, 0.0)

func begin_charge() -> void:
	direction = -1.0 if _player.global_position.x < global_position.x else 1.0
	_beam_hit = false
	_set_state(State.CHARGE, 1.35)
	_play_sfx("boss_warning", 0.05)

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
		if _player.has_signal("impact_feedback"):
			_player.take_damage(1, global_position, true, &"energy")
		else:
			_player.take_damage(1, global_position)

func _draw_beam_vfx() -> void:
	if health <= 0 or not is_instance_valid(_player) or _player.is_dead:
		return
	if state == State.RECOVER and _discharge < 1.0:
		var tail := 1.0 - smoothstep(0.0, 0.78, _discharge)
		var from := _discharge_start - position
		var to := _discharge_end - position
		VFX_ART.draw_lightning_arc(_beam_vfx, from, to, 26.0, accent.lightened(0.25), tail * 0.62, int(_discharge * 28.0), true)
		VFX_ART.draw_energy_beam(_beam_vfx, from, to, 8.0 * tail, accent, tail * 0.35)
		return
	if state != State.CHARGE and state != State.FIRE:
		return
	var start := _beam_start() - position
	var end := _beam_end() - position
	var ratio := time / duration
	if state == State.CHARGE:
		_draw_muzzle_warning(start, end, ratio)
		return
	var flare := 1.0 - smoothstep(0.05, 0.78, ratio)
	var mid := (start + end) * 0.5
	var length := start.distance_to(end)
	var dir := start.direction_to(end)
	_draw_glow(mid, Vector2(length * 1.18, 46.0), 0.28 + flare * 0.34)
	VFX_ART.draw_energy_beam(_beam_vfx, start, end, 28.0, accent, 0.45 + 0.28 * flare)
	VFX_ART.draw_energy_beam(_beam_vfx, start, end, BEAM_HALF_HEIGHT * 2.6, accent.lightened(0.32), 0.92)
	VFX_ART.draw_energy_beam(_beam_vfx, start, end, 6.0, Color("#fff8ff"), 0.96)
	VFX_ART.draw_painted_bolt(_beam_vfx, start, end, 24.0, accent.lightened(0.45), 0.48 + flare * 0.35, int(clock * 30.0) % 2 == 0)
	VFX_ART.draw_muzzle_blast(_beam_vfx, start, dir, 62.0, 48.0, accent.lightened(0.38), 0.72 + flare * 0.25)
	VFX_ART.draw_muzzle_blast(_beam_vfx, end, -dir, 58.0, 52.0, accent.lightened(0.42), 0.68 + flare * 0.28)
	VFX_ART.draw_optical_flare(_beam_vfx, end, Vector2(96.0, 48.0), PI * 0.5, accent.lightened(0.35), 0.55 + flare * 0.38)


func _draw_glow(center: Vector2, extent: Vector2, power: float) -> void:
	_beam_vfx.draw_texture_rect(_glow, Rect2(center - extent * 0.5, extent), false, Color(accent, power))


func _draw_muzzle_warning(start: Vector2, end: Vector2, ratio: float) -> void:
	var imminent := smoothstep(0.58, 1.0, ratio)
	var tone := accent.lerp(Color("#fff4ff"), 0.74 * imminent)
	var axis := start.direction_to(end)
	var span := start.distance_to(end)
	_draw_glow(start, Vector2(54.0 + imminent * 26.0, 40.0), 0.22 + imminent * 0.68)
	VFX_ART.draw_energy_beam(_beam_vfx, start, end, 4.5 + imminent * 4.0, tone, 0.22 + ratio * 0.36)
	VFX_ART.draw_parry_star(_beam_vfx, start, lerpf(28.0, 54.0, ratio), ratio * 1.4, tone, 0.45 + imminent * 0.52)
	var run := minf(span, 180.0)
	for index in range(2):
		var phase := fposmod(ratio * (1.7 + ratio * 1.1) + float(index) * 0.5, 1.0)
		var pkt_pt := start + axis * lerpf(16.0, run, phase)
		VFX_ART.draw_optical_flare(_beam_vfx, pkt_pt, Vector2(36.0, 14.0), axis.angle(), tone, (1.0 - phase) * (0.45 + imminent * 0.45))

extends CharacterBody2D
class_name EnemyDroneJellyfish

signal defeated

@export var max_hp: float = 8.0
@export var patrol_width: float = 180.0
@export var float_speed: float = 75.0
@export var dive_speed: float = 260.0

var current_hp: float = 8.0
var base_pos: Vector2
var elapsed: float = 0.0
var state: int = 0 # 0=SinFloat, 1=Dive, 2=Return, 3=Dead
var dive_dir: Vector2 = Vector2.ZERO
var dive_timer: float = 0.0
var _knockback_left: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _player_ref: Node2D = null
var _redraw_accum: float = 0.0

@onready var hurtbox: Area2D = $Hurtbox
@onready var hitbox: Area2D = $Hitbox

func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	base_pos = global_position
	if hitbox:
		hitbox.body_entered.connect(_on_hitbox_body_entered)

func _physics_process(delta: float) -> void:
	if state == 3: return
	elapsed += delta
	if _knockback_left > 0.0:
		_knockback_left = maxf(0.0, _knockback_left - delta)
		velocity = _knockback_vel
		move_and_slide()
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 1400.0 * delta)
		if _knockback_left <= 0.0:
			state = 2
		queue_redraw()
		return

	match state:
		0: # Sin Wave Hovering
			var offset_x = sin(elapsed * 1.5) * (patrol_width * 0.5)
			var offset_y = sin(elapsed * 3.0) * 28.0
			global_position = base_pos + Vector2(offset_x, offset_y)

			# Check if Sam is underneath within 200px (cached player ref)
			if not is_instance_valid(_player_ref):
				_player_ref = get_tree().get_first_node_in_group("player") as Node2D
			if is_instance_valid(_player_ref):
				var dy := _player_ref.global_position.y - global_position.y
				var dx := _player_ref.global_position.x - global_position.x
				if dy > 30.0 and dy < 240.0 and absf(dx) < 140.0:
					state = 1
					dive_dir = (_player_ref.global_position - global_position).normalized()
					dive_timer = 0.7

		1: # Dive Attack
			global_position += dive_dir * dive_speed * delta
			dive_timer -= delta
			if dive_timer <= 0.0:
				state = 2

		2: # Ascend back to base
			global_position = global_position.move_toward(base_pos, float_speed * 1.5 * delta)
			if global_position.distance_to(base_pos) < 15.0:
				state = 0

	_redraw_accum += delta
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()

func is_dead() -> bool:
	return state == 3

func take_hit(damage: float, hit_dir: Vector2) -> void:
	if state == 3: return
	current_hp -= damage
	var tw = create_tween()
	tw.tween_property(self, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.05)
	tw.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.1)

	if current_hp <= 0.0:
		die()
		return
	var kb_vec := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector2.UP
	kb_vec = (kb_vec + Vector2(0.0, -0.2)).normalized()
	var mult := 1.35 if damage >= 5.0 else (1.15 if damage >= 3.0 else 1.0)
	_knockback_vel = kb_vec * 280.0 * mult
	_knockback_left = 0.20

func take_damage(dmg: float) -> void:
	take_hit(dmg, Vector2.ZERO)

func die() -> void:
	state = 3
	if hurtbox:
		hurtbox.set_deferred("monitorable", false)
	if hitbox:
		hitbox.set_deferred("monitoring", false)
	defeated.emit()

	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2(0.2, 0.2), 0.15)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)

func _on_hitbox_body_entered(body: Node2D) -> void:
	if state == 3: return
	if body.is_in_group("player"):
		var dir = Vector2(signf(body.global_position.x - global_position.x), -0.5).normalized()
		if body.has_method("take_hit"):
			body.take_hit(1.0, dir)
		elif body.has_method("take_damage"):
			body.take_damage(1)

func _draw() -> void:
	if state == 3: return
	# Cyber jellyfish dome
	draw_arc(Vector2.ZERO, 16.0, PI, TAU, 16, Color(0.2, 0.85, 1.0, 0.95), 3.0)
	draw_circle(Vector2(0, -6), 12.0, Color(0.1, 0.5, 0.8, 0.5))
	draw_circle(Vector2(0, -6), 6.0, Color(0.9, 0.3, 1.0, 0.9)) # Neon core

	# Trailing electric tentacles
	for i in range(-2, 3):
		var tx = float(i) * 6.0
		var ty = 14.0 + sin(elapsed * 6.0 + float(i)) * 6.0
		draw_line(Vector2(tx, 0), Vector2(tx + sin(elapsed * 4.0) * 4.0, ty), Color(0.4, 0.9, 1.0, 0.7), 2.0)

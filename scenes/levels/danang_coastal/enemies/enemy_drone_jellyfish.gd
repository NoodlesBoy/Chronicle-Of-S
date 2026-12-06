extends "res://scenes/levels/danang_coastal/enemies/coastal_enemy_base.gd"
class_name EnemyDroneJellyfish

@export var patrol_width: float = 180.0
@export var float_speed: float = 75.0
@export var dive_speed: float = 260.0

var base_pos: Vector2
var elapsed: float = 0.0
var state: int = 0 # 0=SinFloat, 1=Dive, 2=Return, 3=Dead
var dive_dir: Vector2 = Vector2.ZERO
var dive_timer: float = 0.0
var _knockback_left: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO

func _init() -> void:
	max_hp = 8.0

func _ready() -> void:
	_init_coastal_enemy()
	base_pos = global_position

func _physics_process(delta: float) -> void:
	if state == 3:
		return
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
		0:
			global_position = base_pos + Vector2(sin(elapsed * 1.5) * (patrol_width * 0.5), sin(elapsed * 3.0) * 28.0)
			var p := _get_player()
			if is_instance_valid(p):
				var diff := p.global_position - global_position
				if diff.y > 30.0 and diff.y < 240.0 and absf(diff.x) < 140.0:
					state = 1
					dive_dir = diff.normalized()
					dive_timer = 0.7
		1:
			global_position += dive_dir * dive_speed * delta
			dive_timer -= delta
			if dive_timer <= 0.0:
				state = 2
		2:
			global_position = global_position.move_toward(base_pos, float_speed * 1.5 * delta)
			if global_position.distance_to(base_pos) < 15.0:
				state = 0
	_tick_redraw(delta, 0.05)

func is_dead() -> bool:
	return state == 3

func take_hit(damage: float, hit_dir: Vector2 = Vector2.ZERO) -> void:
	if state == 3:
		return
	current_hp -= damage
	_flash_hit(Color(2.0, 2.0, 2.0, 1.0), 0.05, 0.1)
	if current_hp <= 0.0:
		die()
		return
	var kb_vec := (hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector2.UP) + Vector2(0.0, -0.2)
	var mult := 1.35 if damage >= 5.0 else (1.15 if damage >= 3.0 else 1.0)
	_knockback_vel = kb_vec.normalized() * 280.0 * mult
	_knockback_left = 0.20

func die() -> void:
	state = 3
	_finish_die()

func _on_hitbox_body_entered(body: Node2D) -> void:
	if state != 3:
		_deal_player_contact(body, Vector2(signf(body.global_position.x - global_position.x), -0.5).normalized())

func _draw() -> void:
	if state == 3:
		return
	draw_arc(Vector2.ZERO, 16.0, PI, TAU, 16, Color(0.2, 0.85, 1.0, 0.95), 3.0)
	draw_circle(Vector2(0, -6), 12.0, Color(0.1, 0.5, 0.8, 0.5))
	draw_circle(Vector2(0, -6), 6.0, Color(0.9, 0.3, 1.0, 0.9))
	for i in range(-2, 3):
		var tx := float(i) * 6.0
		draw_line(Vector2(tx, 0), Vector2(tx + sin(elapsed * 4.0) * 4.0, 14.0 + sin(elapsed * 6.0 + float(i)) * 6.0), Color(0.4, 0.9, 1.0, 0.7), 2.0)

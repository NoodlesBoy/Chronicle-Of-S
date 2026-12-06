extends "res://scenes/levels/danang_coastal/enemies/coastal_enemy_base.gd"
class_name EnemyFishLeaper

@export var jump_force_y: float = -420.0
@export var arc_speed_x: float = 140.0
@export var rest_delay: float = 4.0

var base_water_y: float = 0.0
var state: int = 0 # 0=Submerged, 1=Leaping, 2=Dead
var timer: float = 0.0
var leap_dir: float = 1.0

func _ready() -> void:
	_init_coastal_enemy()
	base_water_y = global_position.y
	timer = randf_range(0.5, rest_delay)

func _physics_process(delta: float) -> void:
	if state == 2:
		return
	if state == 0:
		timer -= delta
		visible = false
		velocity = Vector2.ZERO
		if timer <= 0.0:
			var p := _get_player()
			if is_instance_valid(p):
				leap_dir = 1.0 if p.global_position.x >= global_position.x else -1.0
			state = 1
			visible = true
			velocity = Vector2(leap_dir * arc_speed_x, jump_force_y)
			queue_redraw()
	else:
		velocity.y += 980.0 * delta
		move_and_slide()
		if is_on_floor() or (velocity.y > 0.0 and global_position.y >= base_water_y):
			state = 0
			if not is_on_floor():
				global_position.y = base_water_y
			timer = rest_delay
		else:
			_tick_redraw(delta, 0.05)

func is_dead() -> bool:
	return state == 2 or current_hp <= 0.0

func take_hit(damage: float, hit_dir: Vector2 = Vector2.ZERO) -> void:
	if state == 2:
		return
	current_hp -= damage
	_flash_hit(Color(2.0, 2.0, 2.0, 1.0), 0.05, 0.1)
	if current_hp <= 0.0:
		die()
		return
	var kb_dir := signf(hit_dir.x) if absf(hit_dir.x) > 0.01 else -leap_dir
	var mult := 1.35 if damage >= 5.0 else (1.15 if damage >= 3.0 else 1.0)
	velocity.x = kb_dir * 260.0 * mult
	velocity.y = minf(velocity.y, -180.0 * mult)

func die() -> void:
	state = 2
	_finish_die()

func _on_hitbox_body_entered(body: Node2D) -> void:
	if state == 1:
		_deal_player_contact(body, Vector2(leap_dir, -0.4).normalized())

func _draw() -> void:
	if state != 1:
		return
	draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
	draw_colored_polygon([Vector2(18, 0), Vector2(-12, -8), Vector2(-20, 0), Vector2(-12, 8)], Color(0.3, 0.75, 0.95))
	draw_circle(Vector2(10, -3), 3.0, Color(1.0, 0.2, 0.2))
	draw_line(Vector2(0, 0), Vector2(-8, -12), Color(0.8, 0.9, 1.0), 2.5)

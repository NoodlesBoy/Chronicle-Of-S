extends "res://scenes/levels/danang_coastal/enemies/coastal_enemy_base.gd"
class_name EnemyWallBeetle

## Bọ Bám Vách (Room 10): bám yên trên vách trụ; Sam leo tới ngang tầm -> lao ngang cắn rồi bám lại.
@export var wall_normal_x: float = 1.0
@export var lunge_distance: float = 128.0

var home_pos: Vector2
var state: int = 0 # 0=Cling, 1=Telegraph, 2=LungeOut, 3=ReturnWall, 4=Dead
var state_timer: float = 0.0
var cooldown: float = 0.0
var _time: float = 0.0

func _ready() -> void:
	_init_coastal_enemy()
	home_pos = global_position
	if hurtbox != null:
		hurtbox.add_to_group("hurtboxes")

func is_dead() -> bool:
	return state == 4

func _physics_process(delta: float) -> void:
	if state == 4:
		return
	_time += delta
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - delta)
	match state:
		0:
			global_position = home_pos + Vector2(0.0, sin(_time * 2.5) * 2.0)
			if cooldown <= 0.0:
				var p := _get_player()
				if is_instance_valid(p):
					var dy := absf(p.global_position.y - global_position.y)
					var dx := p.global_position.x - global_position.x
					if dy < 54.0 and absf(dx) < 200.0 and (dx * wall_normal_x >= -24.0):
						state = 1
						state_timer = 0.35
						queue_redraw()
		1:
			state_timer -= delta
			if state_timer <= 0.0:
				state = 2
				state_timer = 0.28
				queue_redraw()
		2:
			state_timer -= delta
			global_position.x += wall_normal_x * (lunge_distance / 0.28) * delta
			if state_timer <= 0.0:
				state = 3
				state_timer = 0.36
		3:
			state_timer -= delta
			global_position = global_position.move_toward(home_pos, (lunge_distance / 0.36) * delta)
			if state_timer <= 0.0 or global_position.distance_to(home_pos) < 4.0:
				global_position = home_pos
				state = 0
				cooldown = 1.6
				queue_redraw()

func take_hit(damage: float, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if state == 4:
		return
	current_hp -= damage
	_flash_hit(Color(2.2, 2.2, 2.2, 1.0), 0.05, 0.1)
	if current_hp <= 0.0:
		die()

func die() -> void:
	state = 4
	_finish_die(Vector2(0.15, 0.15), 0.14, 0.16)

func _on_hitbox_body_entered(body: Node2D) -> void:
	if state != 4:
		_deal_player_contact(body, Vector2(wall_normal_x, -0.35).normalized())

func _draw() -> void:
	if state == 4:
		return
	var col := Color(1.0, 0.32, 0.25) if state == 1 else Color(0.28, 0.34, 0.42)
	var rim := Color(1.0, 0.72, 0.25) if state == 1 else Color(0.45, 0.92, 0.85)
	draw_circle(Vector2.ZERO, 14.0, col)
	draw_arc(Vector2.ZERO, 14.0, 0, TAU, 18, rim, 2.2)
	draw_line(Vector2(wall_normal_x * 8, -7), Vector2(wall_normal_x * 20, -4), Color(1.0, 0.4, 0.25), 3.0)
	draw_line(Vector2(wall_normal_x * 8, 7), Vector2(wall_normal_x * 20, 4), Color(1.0, 0.4, 0.25), 3.0)
	draw_circle(Vector2(wall_normal_x * 6, -3), 3.0, Color(1.0, 0.2, 0.2))

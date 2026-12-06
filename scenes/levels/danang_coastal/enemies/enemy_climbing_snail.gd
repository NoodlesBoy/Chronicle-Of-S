@tool
extends "res://scenes/levels/danang_coastal/enemies/coastal_enemy_base.gd"
class_name EnemyClimbingSnail

## Ốc sên bám vách cột Trụ 3 (Room 10).
@export var wall_normal_x: float = 1.0
@export var patrol_y_min: float = 500.0
@export var patrol_y_max: float = 750.0
@export var crawl_speed: float = 24.0

var crawl_dir_y: float = 1.0
var is_dead := false
var _turn_pause_timer: float = 0.0
var _anim_time: float = 0.0
var _touch_cd: float = 0.0
var _slime_trail: Array[Vector2] = []

@onready var touch_hazard: Area2D = $TouchHazard

func _ready() -> void:
	_init_coastal_enemy(false)
	collision_layer = 4
	collision_mask = 0
	if not Engine.is_editor_hint() and touch_hazard != null:
		touch_hazard.body_entered.connect(_on_touch_body)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_anim_time += delta
	if _touch_cd > 0.0:
		_touch_cd = maxf(0.0, _touch_cd - delta)
	if not Engine.is_editor_hint():
		if _turn_pause_timer > 0.0:
			_turn_pause_timer -= delta
		else:
			global_position.y += crawl_dir_y * crawl_speed * delta
			if global_position.y >= patrol_y_max:
				global_position.y = patrol_y_max
				crawl_dir_y = -1.0
				_turn_pause_timer = 0.7
			elif global_position.y <= patrol_y_min:
				global_position.y = patrol_y_min
				crawl_dir_y = 1.0
				_turn_pause_timer = 0.7
			if _slime_trail.is_empty() or absf(_slime_trail[-1].y - global_position.y) > 8.0:
				_slime_trail.append(Vector2.ZERO)
				if _slime_trail.size() > 16:
					_slime_trail.pop_front()
	_tick_redraw(delta, 0.08)

func _on_touch_body(b: Node2D) -> void:
	if is_dead or _touch_cd > 0.0 or not b.is_in_group("player"):
		return
	_touch_cd = 0.95
	_deal_player_contact(b, Vector2(wall_normal_x * 160.0, -80.0).normalized())
	_flash_hit(Color(1.8, 1.2, 0.8), 0.08, 0.15)

func take_hit(dmg: float, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return
	current_hp -= dmg
	_flash_hit(Color(2.2, 1.8, 1.4, 1.0), 0.06, 0.12)
	if current_hp <= 0.0:
		die()

func is_dead_enemy() -> bool:
	return is_dead

func die() -> void:
	is_dead = true
	_finish_die(Vector2(0.2, 0.2), 0.2, 0.2)

func _draw() -> void:
	if is_dead:
		return
	var wall_dir := 1.0 if wall_normal_x == 0.0 else signf(wall_normal_x)
	var slime_x := -wall_dir * 10.0
	for si in range(1, 6):
		var sy := -crawl_dir_y * float(si) * 11.0
		var alpha := (1.0 - float(si) / 6.0) * 0.45
		draw_line(Vector2(slime_x, sy - 5.0), Vector2(slime_x, sy + 5.0), Color(0.75, 0.95, 0.90, alpha), 3.0)
		draw_circle(Vector2(slime_x + sin(_anim_time * 3.0 + float(si)) * 1.5, sy), 1.6, Color(0.9, 1.0, 0.95, alpha * 0.9))
	var head_y := crawl_dir_y * 14.0
	var tail_y := -crawl_dir_y * 16.0
	var foot_pts := PackedVector2Array([
		Vector2(slime_x, tail_y), Vector2(slime_x + wall_dir * 8.0, tail_y + 4.0),
		Vector2(slime_x + wall_dir * 12.0, sin(_anim_time * 5.0) * 2.0),
		Vector2(slime_x + wall_dir * 9.0, head_y - crawl_dir_y * 3.0),
		Vector2(slime_x + wall_dir * 5.0, head_y), Vector2(slime_x, head_y + crawl_dir_y * 2.0)
	])
	draw_colored_polygon(foot_pts, Color(0.72, 0.65, 0.52, 0.95))
	draw_polyline(foot_pts, Color(0.48, 0.42, 0.32, 0.90), 1.5, true)
	var sc := Vector2(slime_x + wall_dir * 14.0, -crawl_dir_y * 3.0)
	_draw_ellipse(sc + Vector2(wall_dir, 1.5), 14.0, 12.0, Color(0.25, 0.14, 0.06, 0.95))
	_draw_ellipse(sc, 13.0, 11.0, Color(0.58, 0.36, 0.16, 0.98))
	for wi in range(1, 4):
		var k := 1.0 - float(wi) * 0.24
		_draw_ellipse(sc + Vector2(-wall_dir * float(wi) * 2.2, crawl_dir_y * float(wi) * 1.2), 13.0 * k, 11.0 * k,
			Color(0.78, 0.54, 0.24, 0.95) if wi % 2 == 1 else Color(0.42, 0.24, 0.10, 0.95))
	var apex := sc + Vector2(-wall_dir * 6.5, crawl_dir_y * 3.2)
	draw_circle(apex, 2.5, Color(0.30, 0.16, 0.08, 0.98))
	draw_circle(apex, 1.2, Color(0.92, 0.78, 0.45, 0.95))
	draw_arc(sc + Vector2(0.0, -2.0), 10.66, -PI * 0.7, -PI * 0.1, 12, Color(1.0, 0.88, 0.65, 0.75), 1.8)
	var hp := Vector2(slime_x + wall_dir * 6.0, head_y)
	var a1 := (-0.35 if crawl_dir_y > 0.0 else -2.8) + sin(_anim_time * 2.5) * 0.15
	var a2 := (0.15 if crawl_dir_y > 0.0 else -2.3) + cos(_anim_time * 2.8) * 0.15
	for e in [[hp + Vector2(cos(a1), sin(a1)) * 9.0], [hp + Vector2(cos(a2), sin(a2)) * 8.1]]:
		var tip: Vector2 = e[0]
		draw_line(hp, tip, Color(0.68, 0.60, 0.48, 0.95), 1.8)
		draw_circle(tip, 1.8, Color(0.18, 0.12, 0.08, 0.98))
		draw_circle(tip + Vector2(0.4, -0.4), 0.7, Color.WHITE)
	draw_line(hp, hp + Vector2(wall_dir * 4.0, crawl_dir_y * 4.0), Color(0.65, 0.58, 0.46, 0.85), 1.4)

func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(16):
		var ang := float(i) * TAU / 16.0
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	draw_colored_polygon(pts, col)

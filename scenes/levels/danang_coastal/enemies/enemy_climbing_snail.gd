@tool
extends CharacterBody2D
class_name EnemyClimbingSnail

## Ốc sên bám vách cột Trụ 3 (Room 10):
## - Bám dọc theo vách đá cột cầu, di chuyển lên xuống với tốc độ chậm.
## - Tạo hình ốc sên chân thực: vỏ xoắn ốc nâu hổ phách nhiều tầng vân,
##   thân thịt mềm bám vách với vệt dịch nhầy óng ánh, 2 cuống mắt vươn dài cử động theo hướng bò.
## - Khi Sam nhảy bám tường va phải ốc sên sẽ bị trừ 1 HP máu (Sam cần nhảy tránh sang trụ đối diện).

signal defeated

@export var wall_normal_x: float = 1.0 # +1 = bám vách bên phải (hướng ra phải), -1 = bám vách bên trái
@export var patrol_y_min: float = 500.0
@export var patrol_y_max: float = 750.0
@export var crawl_speed: float = 24.0 # Bò chậm rãi, nhịp nhàng
@export var max_hp: float = 22.0

var current_hp: float = 22.0
var crawl_dir_y: float = 1.0 # +1 = đang bò xuống, -1 = đang bò lên
var is_dead := false
var _turn_pause_timer: float = 0.0
var _anim_time: float = 0.0
var _touch_cd: float = 0.0
var _slime_trail: Array[Vector2] = []

@onready var hurtbox: Area2D = $Hurtbox
@onready var touch_hazard: Area2D = $TouchHazard

func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	collision_layer = 4
	collision_mask = 0
	if not Engine.is_editor_hint():
		if touch_hazard:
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

			# Lưu vết dịch nhầy ốc sên bò trên vách cột
			if _slime_trail.is_empty() or absf(_slime_trail[-1].y - global_position.y) > 8.0:
				_slime_trail.append(Vector2(0.0, 0.0))
				if _slime_trail.size() > 16:
					_slime_trail.pop_front()

	queue_redraw()

func _on_touch_body(b: Node2D) -> void:
	if is_dead or _touch_cd > 0.0:
		return
	if b.is_in_group("player"):
		_touch_cd = 0.95
		var push_dir := Vector2(wall_normal_x * 160.0, -80.0)
		if b.has_method("take_hit"):
			b.take_hit(1.0, push_dir.normalized())
		elif b.has_method("take_damage"):
			b.take_damage(1)
		# Nháy phản hồi
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color(1.8, 1.2, 0.8), 0.08)
		tw.tween_property(self, "modulate", Color.WHITE, 0.15)

func take_hit(dmg: float, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if is_dead: return
	current_hp -= dmg
	var tw = create_tween()
	tw.tween_property(self, "modulate", Color(2.2, 1.8, 1.4, 1.0), 0.06)
	tw.tween_property(self, "modulate", Color.WHITE, 0.12)
	if current_hp <= 0.0:
		die()

func take_damage(dmg: float) -> void:
	take_hit(dmg)

func is_dead_enemy() -> bool:
	return is_dead

func die() -> void:
	is_dead = true
	defeated.emit()
	var gm = get_node_or_null("/root/GameManager")
	if gm and gm.has_method("spawn_golden_essence_orbs"):
		gm.spawn_golden_essence_orbs(global_position, 2)
	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2(0.2, 0.2), 0.2)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)

func _draw() -> void:
	if is_dead: return

	# 1. Vệt chất nhầy óng ánh bám vách đá (Slime Trail)
	var wall_dir := signf(wall_normal_x)
	if wall_dir == 0.0: wall_dir = 1.0
	var slime_x := -wall_dir * 10.0
	for si in range(1, 6):
		var sy := -crawl_dir_y * float(si) * 11.0
		var alpha := (1.0 - float(si) / 6.0) * 0.45
		draw_line(Vector2(slime_x, sy - 5.0), Vector2(slime_x, sy + 5.0), Color(0.75, 0.95, 0.90, alpha), 3.0)
		draw_circle(Vector2(slime_x + sin(_anim_time * 3.0 + float(si)) * 1.5, sy), 1.6, Color(0.9, 1.0, 0.95, alpha * 0.9))

	# 2. Thân thịt mềm (Muscular Foot) áp sát vách đá
	var crawl_wave := sin(_anim_time * 5.0) * 2.0
	var head_y := crawl_dir_y * 14.0
	var tail_y := -crawl_dir_y * 16.0
	var foot_pts := PackedVector2Array([
		Vector2(slime_x, tail_y),
		Vector2(slime_x + wall_dir * 8.0, tail_y + 4.0),
		Vector2(slime_x + wall_dir * 12.0, crawl_wave),
		Vector2(slime_x + wall_dir * 9.0, head_y - crawl_dir_y * 3.0),
		Vector2(slime_x + wall_dir * 5.0, head_y),
		Vector2(slime_x, head_y + crawl_dir_y * 2.0)
	])
	draw_colored_polygon(foot_pts, Color(0.72, 0.65, 0.52, 0.95)) # Màu da ốc thịt be xám
	draw_polyline(foot_pts, Color(0.48, 0.42, 0.32, 0.90), 1.5, true)

	# 3. Vỏ xoắn ốc chân thực (Realistic Spiral Shell)
	# Hình khối elip xoắn với các đường vân tầng màu nâu caramel, sọc hổ phách
	var shell_center := Vector2(slime_x + wall_dir * 14.0, -crawl_dir_y * 3.0)
	var shell_rx := 13.0
	var shell_ry := 11.0

	# Nền vỏ tối tạo bóng đổ
	_draw_ellipse(shell_center + Vector2(wall_dir * 1.0, 1.5), shell_rx + 1.0, shell_ry + 1.0, Color(0.25, 0.14, 0.06, 0.95))
	# Tầng vỏ chính: nâu hổ phách
	_draw_ellipse(shell_center, shell_rx, shell_ry, Color(0.58, 0.36, 0.16, 0.98))
	# Các đường vân xoắn ốc (Spiral Whorls)
	for wi in range(1, 4):
		var wrx := shell_rx * (1.0 - float(wi) * 0.24)
		var wry := shell_ry * (1.0 - float(wi) * 0.24)
		var w_offset := Vector2(-wall_dir * float(wi) * 2.2, crawl_dir_y * float(wi) * 1.2)
		var whorl_col := Color(0.78, 0.54, 0.24, 0.95) if wi % 2 == 1 else Color(0.42, 0.24, 0.10, 0.95)
		_draw_ellipse(shell_center + w_offset, wrx, wry, whorl_col)
	# Tâm rốn xoắn vỏ (Apex/Umbilicus)
	var apex_pos := shell_center + Vector2(-wall_dir * 6.5, crawl_dir_y * 3.2)
	draw_circle(apex_pos, 2.5, Color(0.30, 0.16, 0.08, 0.98))
	draw_circle(apex_pos, 1.2, Color(0.92, 0.78, 0.45, 0.95)) # Đốm sáng đỉnh vỏ

	# Sọc phản quang ánh sáng trên gờ vỏ
	draw_arc(shell_center + Vector2(0.0, -2.0), shell_rx * 0.82, -PI * 0.7, -PI * 0.1, 12, Color(1.0, 0.88, 0.65, 0.75), 1.8)

	# 4. Đầu ốc & Cuống mắt vươn dài (Eye Stalks / Tentacles)
	var head_pos := Vector2(slime_x + wall_dir * 6.0, head_y)
	# Cuống mắt trên dài hơn (vươn theo hướng đang bò)
	var stalk_len := 9.0
	var stalk_angle1 := (-0.35 if crawl_dir_y > 0.0 else -2.8) + sin(_anim_time * 2.5) * 0.15
	var stalk_angle2 := (0.15 if crawl_dir_y > 0.0 else -2.3) + cos(_anim_time * 2.8) * 0.15
	var eye1_tip := head_pos + Vector2(cos(stalk_angle1), sin(stalk_angle1)) * stalk_len
	var eye2_tip := head_pos + Vector2(cos(stalk_angle2), sin(stalk_angle2)) * (stalk_len * 0.9)

	draw_line(head_pos, eye1_tip, Color(0.68, 0.60, 0.48, 0.95), 1.8)
	draw_line(head_pos, eye2_tip, Color(0.68, 0.60, 0.48, 0.95), 1.8)
	# Con ngươi mắt ốc sên ở đầu cuống
	draw_circle(eye1_tip, 1.8, Color(0.18, 0.12, 0.08, 0.98))
	draw_circle(eye2_tip, 1.8, Color(0.18, 0.12, 0.08, 0.98))
	draw_circle(eye1_tip + Vector2(0.4, -0.4), 0.7, Color.WHITE)
	draw_circle(eye2_tip + Vector2(0.4, -0.4), 0.7, Color.WHITE)

	# Cuống xúc giác ngắn phía dưới miệng
	var feeler_tip := head_pos + Vector2(wall_dir * 4.0, crawl_dir_y * 4.0)
	draw_line(head_pos, feeler_tip, Color(0.65, 0.58, 0.46, 0.85), 1.4)

func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs := 16
	for i in range(segs):
		var ang := float(i) * TAU / float(segs)
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	draw_colored_polygon(pts, col)

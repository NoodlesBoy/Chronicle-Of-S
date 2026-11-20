@tool
extends Node2D
class_name DanangR09CoastalProps

## Bối cảnh mỹ thuật mặt sàn & props riêng cho Room 9 (Đấu Trường Boss iPhone 6 - 36 × 16 ô = 1728 px):
## - Cơ cấu mặt sàn đường gạch đá ven biển liền mạch với R08 (không bị khối hộp kim loại nhô cao)
## - Các tảng đá kè bờ biển cao thấp nhấp nhô tự nhiên ở hai mép và chân đê
## - Cây cỏ, lá cọ nhiệt đới & bụi cỏ biển xanh mướt bám quanh các tảng đá theo đúng phong cách ven biển Đà Nẵng
## - Cọc đá chắn sóng & rêu biển ven bờ kè

@export var origin_x: float = 4224.0:
	set(value):
		origin_x = value
		queue_redraw()

var _t: float = 0.0

func _ready() -> void:
	queue_redraw()
	if not Engine.is_editor_hint() and OS.has_feature("web"):
		set_process(false)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if int(_t * 10.0) != int((_t - delta) * 10.0):
		queue_redraw()

func _draw() -> void:
	var ox: float = origin_x
	var floor_y: float = 552.0
	var bot_y: float = 600.0
	var arena_w: float = 1728.0

	# 1. Mặt sàn đường kè đá ven biển sát khít mép dưới màn hình (x = ox..ox + 1728, y = 552..600)
	_draw_coastal_stone_dike_floor(ox, arena_w, floor_y, bot_y)

	# 2. Các tảng đá kè nhấp nhô cao thấp ở hai bên và mép sàn
	_draw_rock_clusters(ox, floor_y)

	# 3. Bụi cây cỏ, lá cọ nhiệt đới ven biển xanh mướt quanh các tảng đá
	_draw_coastal_vegetation(ox, floor_y)

func _draw_coastal_stone_dike_floor(ox: float, w: float, y_top: float, y_bot: float) -> void:
	var h: float = maxf(24.0, y_bot - y_top)

	# Lớp nền đá kè dày đặc sát đáy khung hình
	draw_rect(Rect2(ox, y_top, w, h), Color(0.11, 0.13, 0.17, 0.99), true)
	if h > 30.0:
		var sub_x: float = ox
		var sub_idx: int = 0
		while sub_x < ox + w:
			var sw: float = clampf(40.0 + fmod(float(sub_idx * 23 + 9), 24.0), 28.0, ox + w - sub_x)
			var sc: Color = Color(0.16, 0.19, 0.24, 0.96) if (sub_idx % 2 == 0) else Color(0.13, 0.16, 0.21, 0.96)
			draw_rect(Rect2(sub_x + 2.0, y_top + 20.0, maxf(4.0, sw - 4.0), h - 23.0), sc, true)
			draw_line(Vector2(sub_x, y_top + 19.0), Vector2(sub_x, y_bot - 2.0), Color(0.06, 0.08, 0.11, 0.92), 2.0)
			sub_x += sw
			sub_idx += 1
	draw_line(Vector2(ox, y_bot - 1.5), Vector2(ox + w, y_bot - 1.5), Color(0.05, 0.07, 0.10, 0.95), 2.5)

	# Các phiến đá lát mặt đường đê gạch đá tự nhiên liền mạch khớp R08
	var cursor_x: float = ox
	var idx: int = 0
	while cursor_x < ox + w:
		var stone_w: float = clampf(28.0 + fmod(float(idx * 19 + 5), 24.0), 22.0, ox + w - cursor_x)
		var stone_h: float = minf(h - 5.0, 14.0 + fmod(float(idx * 11), 6.0))
		var col_stone: Color = Color(0.24, 0.28, 0.34) if (idx % 3 == 0) else (Color(0.20, 0.23, 0.28) if (idx % 3 == 1) else Color(0.29, 0.33, 0.39))
		
		var pts := PackedVector2Array([
			Vector2(cursor_x + 1.0, y_top),
			Vector2(cursor_x + stone_w - 1.0, y_top),
			Vector2(cursor_x + stone_w - 2.0, y_top + stone_h),
			Vector2(cursor_x + stone_w * 0.5, y_top + stone_h + 2.0),
			Vector2(cursor_x + 2.0, y_top + stone_h - 1.0),
		])
		draw_colored_polygon(pts, col_stone)
		# Đường viền sáng trên mép đá đón ánh nắng hoàng hôn Đà Nẵng
		draw_line(Vector2(cursor_x + 2.0, y_top + 1.0), Vector2(cursor_x + stone_w - 2.0, y_top + 1.0), Color(0.55, 0.65, 0.78, 0.75), 1.6)
		# Khe nứt giữa các viên đá
		draw_line(Vector2(cursor_x, y_top), Vector2(cursor_x + 2.0, y_top + stone_h + 2.0), Color(0.06, 0.08, 0.11, 0.9), 1.5)
		
		# Rêu xanh biển bám ở khe đá
		if idx % 4 == 1:
			draw_line(Vector2(cursor_x + 4.0, y_top + 2.0), Vector2(cursor_x + 16.0, y_top + 2.0), Color(0.18, 0.42, 0.32, 0.70), 2.0)

		cursor_x += stone_w
		idx += 1

func _draw_rock_clusters(ox: float, floor_y: float) -> void:
	# 1. Cụm đá bên trái (tiếp giáp R08: x = ox + 20..ox + 160)
	_draw_single_rock(ox + 42.0, floor_y, 48.0, 36.0, Color(0.25, 0.29, 0.35))
	_draw_single_rock(ox + 82.0, floor_y, 56.0, 24.0, Color(0.20, 0.23, 0.28))
	_draw_single_rock(ox + 128.0, floor_y, 38.0, 18.0, Color(0.28, 0.33, 0.40))

	# 2. Cọc đá chắn sóng ven bờ kè rải rác
	for px_v in [220.0, 520.0, 1180.0, 1460.0]:
		var px: float = ox + float(px_v)
		draw_rect(Rect2(px - 5.0, floor_y - 12.0, 10.0, 24.0), Color(0.22, 0.26, 0.32), true)
		draw_rect(Rect2(px - 5.0, floor_y - 12.0, 10.0, 4.0), Color(0.85, 0.65, 0.18), true)
		draw_rect(Rect2(px - 5.0, floor_y - 12.0, 10.0, 24.0), Color(0.40, 0.48, 0.58), false, 1.2)

	# 3. Cụm đá bên phải (dưới chân trụ cổng R10: x = ox + 1540..ox + 1710)
	_draw_single_rock(ox + 1560.0, floor_y, 64.0, 42.0, Color(0.22, 0.26, 0.32))
	_draw_single_rock(ox + 1618.0, floor_y, 52.0, 28.0, Color(0.27, 0.32, 0.38))
	_draw_single_rock(ox + 1664.0, floor_y, 44.0, 20.0, Color(0.18, 0.22, 0.27))

func _draw_single_rock(rx: float, floor_y: float, rw: float, rh: float, base_col: Color) -> void:
	var top_y: float = floor_y - rh * 0.45
	var bot_y: float = floor_y + rh * 0.55
	var pts := PackedVector2Array([
		Vector2(rx - rw * 0.5, bot_y),
		Vector2(rx - rw * 0.42, top_y + rh * 0.3),
		Vector2(rx - rw * 0.15, top_y),
		Vector2(rx + rw * 0.25, top_y + rh * 0.1),
		Vector2(rx + rw * 0.5, bot_y - rh * 0.1),
		Vector2(rx + rw * 0.45, bot_y),
	])
	draw_colored_polygon(pts, base_col)
	# Cạnh phản quang ánh sáng
	draw_line(Vector2(rx - rw * 0.15, top_y), Vector2(rx + rw * 0.25, top_y + rh * 0.1), Color(0.6, 0.72, 0.85, 0.8), 2.0)
	draw_line(Vector2(rx - rw * 0.42, top_y + rh * 0.3), Vector2(rx - rw * 0.15, top_y), Color(0.45, 0.55, 0.68, 0.7), 1.5)

func _draw_coastal_vegetation(ox: float, floor_y: float) -> void:
	# Cụm lá cọ nhiệt đới & cây cỏ ven biển xanh mướt (như ở Đà Nẵng & R08)
	# Cụm 1: Mép trái quanh cụm đá (x = ox + 30..ox + 150)
	_draw_palm_bush(ox + 60.0, floor_y - 6.0, 1.1)
	_draw_palm_bush(ox + 115.0, floor_y - 4.0, 0.85)
	_draw_grass_tuft(ox + 95.0, floor_y - 2.0, 1.0)
	_draw_grass_tuft(ox + 145.0, floor_y - 2.0, 0.8)

	# Cụm 2: Dưới các cọc đá dọc bờ kè
	_draw_grass_tuft(ox + 235.0, floor_y - 2.0, 0.9)
	_draw_grass_tuft(ox + 505.0, floor_y - 2.0, 0.75)
	_draw_grass_tuft(ox + 1165.0, floor_y - 2.0, 0.85)
	_draw_grass_tuft(ox + 1475.0, floor_y - 2.0, 0.9)

	# Cụm 3: Mép phải quanh cụm đá trước cổng R10
	_draw_palm_bush(ox + 1545.0, floor_y - 8.0, 1.0)
	_draw_palm_bush(ox + 1640.0, floor_y - 5.0, 1.15)
	_draw_grass_tuft(ox + 1595.0, floor_y - 2.0, 1.1)
	_draw_grass_tuft(ox + 1680.0, floor_y - 2.0, 0.8)

func _draw_palm_bush(pos_x: float, pos_y: float, scale_factor: float) -> void:
	# Lá dừa nước/cọ nhiệt đới xòe cánh mềm mại
	var leaf_dark := Color(0.12, 0.38, 0.18, 0.95)
	var leaf_mid := Color(0.20, 0.58, 0.26, 0.95)
	var leaf_light := Color(0.38, 0.82, 0.35, 0.95)

	var angles := [-0.85, -0.55, -0.25, 0.1, 0.45, 0.75]
	for i in range(angles.size()):
		var base_ang: float = angles[i]
		var sway: float = sin(_t * 2.0 + float(i) * 0.7) * 0.08
		var ang: float = base_ang + sway
		var leaf_len: float = (30.0 + fmod(float(i * 7), 12.0)) * scale_factor
		var end_pt := Vector2(pos_x + sin(ang) * leaf_len, pos_y - cos(ang) * leaf_len)
		var mid_pt := Vector2(pos_x + sin(ang * 0.7) * (leaf_len * 0.55), pos_y - cos(ang * 0.7) * (leaf_len * 0.55))

		# Cuống lá
		draw_line(Vector2(pos_x, pos_y), mid_pt, leaf_dark, 3.2 * scale_factor)
		draw_line(mid_pt, end_pt, leaf_mid, 2.4 * scale_factor)

		# Tán lá nhọn tỏa sang 2 bên
		var norm := Vector2(-cos(ang), -sin(ang)).normalized() * (5.5 * scale_factor)
		draw_line(mid_pt - norm, mid_pt + norm, leaf_light, 1.8 * scale_factor)
		draw_circle(end_pt, 2.0 * scale_factor, leaf_light)

func _draw_grass_tuft(pos_x: float, pos_y: float, scale_factor: float) -> void:
	# Khóm cỏ ven biển nhấp nhô
	var col_grass := Color(0.25, 0.65, 0.32, 0.95)
	var col_tip := Color(0.50, 0.88, 0.42, 0.95)
	for k in range(5):
		var ang: float = -0.55 + float(k) * 0.28 + sin(_t * 3.0 + float(k)) * 0.06
		var blade_h: float = (14.0 + fmod(float(k * 5), 8.0)) * scale_factor
		var tip := Vector2(pos_x + sin(ang) * (blade_h * 0.6), pos_y - cos(ang) * blade_h)
		draw_line(Vector2(pos_x + (float(k) - 2.0) * 2.5, pos_y), tip, col_grass, 1.8 * scale_factor)
		draw_circle(tip, 1.2 * scale_factor, col_tip)

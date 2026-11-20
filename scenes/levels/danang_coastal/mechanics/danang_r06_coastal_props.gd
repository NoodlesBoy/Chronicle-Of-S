@tool
extends Node2D
class_name DanangR06CoastalProps

## Vẽ chi tiết môi trường Room 6 (Ven Biển & Tàu Đắm):
## Sàn cát phẳng + bọt sóng, cọc gỗ ven biển, thuyền thúng, ván bắc,
## thân tàu đắm, cột buồm buồm rách và khoang tàu đóng/mở.

@export var hold_opened: bool = false:
	set(value):
		hold_opened = value
		queue_redraw()

var _time: float = 0.0
var _redraw_accum: float = 0.0


func _ready() -> void:
	queue_redraw()
	if not Engine.is_editor_hint() and OS.has_feature("web"):
		set_process(false)


func set_hold_opened(opened: bool) -> void:
	hold_opened = opened
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.083:
		_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	_draw_coastal_sand_and_tide()
	_draw_basket_boat(Vector2(560.0, 600.0))
	_draw_shipwreck_and_mast()


func _draw_coastal_sand_and_tide() -> void:
	# Nền đất cát tầng đáy cao 155px (tương đương 1 cú nhảy của Sam, y = 600..755)
	draw_rect(Rect2(0.0, 600.0, 1800.0, 155.0), Color(0.24, 0.19, 0.13, 0.99), true)
	draw_rect(Rect2(0.0, 600.0, 1800.0, 48.0), Color(0.46, 0.36, 0.22, 0.98), true)
	draw_rect(Rect2(0.0, 600.0, 1800.0, 26.0), Color(0.68, 0.56, 0.36, 0.98), true)
	draw_rect(Rect2(0.0, 600.0, 1800.0, 5.0), Color(0.86, 0.76, 0.52, 0.96), true)
	draw_line(Vector2(0.0, 600.0), Vector2(1800.0, 600.0), Color(0.98, 0.90, 0.66, 0.94), 2.5)

	# Vân cát gợn sóng, tầng đá ngầm & vỏ sò/cuội rải đều trên nền 155px
	for i in range(52):
		var sx := 28.0 + float(i) * 34.0
		var sy := 608.0 + float((i * 5) % 14)
		draw_line(Vector2(sx, sy), Vector2(sx + 16.0, sy + 1.0), Color(0.50, 0.40, 0.24, 0.55), 1.6)
		if i % 3 == 0:
			draw_circle(Vector2(sx + 8.0, 605.0 + float(i % 6)), 2.0, Color(0.94, 0.88, 0.72, 0.75))
	for row in range(3):
		var ry := 654.0 + float(row) * 30.0
		for col in range(18):
			var rx := 36.0 + float(col) * 98.0 + float((row * 37) % 40)
			draw_rect(Rect2(rx, ry, 28.0 + float((col * 7) % 18), 10.0), Color(0.16, 0.13, 0.09, 0.65), true)
			draw_rect(Rect2(rx + 2.0, ry + 2.0, 16.0, 4.0), Color(0.32, 0.26, 0.18, 0.45), true)

	# Dải sóng biển ở mép dưới cùng (y = 743..755)
	var sway := sin(_time * 2.2) * 3.0
	draw_rect(Rect2(0.0, 743.0, 1800.0, 12.0), Color(0.08, 0.30, 0.46, 0.92), true)
	for wx in range(16, 1784, 48):
		draw_line(Vector2(float(wx), 747.0 + sway * 0.3), Vector2(float(wx + 28), 746.5 - sway * 0.3), Color(0.75, 0.95, 1.0, 0.78), 2.0)


func _draw_wooden_post(x0: float, x1: float, y_top: float, y_bot: float, with_rope: bool = true) -> void:
	var w := x1 - x0
	var h := y_bot - y_top
	var cx := x0 + w * 0.5
	var r := w * 0.5

	# 1. Mô cát vàng thoai thoải bao quanh chân cọc gỗ đóng cát
	var sand_base := PackedVector2Array([
		Vector2(x0 - 7.0, y_bot + 2.0),
		Vector2(x0 - 2.0, y_bot - 3.0),
		Vector2(cx, y_bot - 4.5),
		Vector2(x1 + 2.0, y_bot - 3.0),
		Vector2(x1 + 7.0, y_bot + 2.0)
	])
	draw_colored_polygon(sand_base, Color(0.82, 0.68, 0.44, 0.88))
	draw_polyline(sand_base, Color(0.68, 0.54, 0.32, 0.75), 1.5)

	# 2. Thân cọc gỗ hình trụ tròn đổ bóng 3D chân thực (Cylindrical Weathered Timber)
	# Lớp nền sẫm màu
	draw_rect(Rect2(x0, y_top + 4.0, w, h - 4.0), Color(0.22, 0.15, 0.09, 0.98), true)
	# Dải gỗ trung tâm thớ nâu ấm
	draw_rect(Rect2(x0 + 2.5, y_top + 4.0, w - 5.0, h - 4.0), Color(0.36, 0.25, 0.16, 0.98), true)
	# Dải sáng bề mặt gỗ phơi nắng biển bên trái (Sun-bleached Highlight)
	draw_rect(Rect2(x0 + 3.0, y_top + 5.0, maxf(2.0, w * 0.28), h - 7.0), Color(0.56, 0.42, 0.28, 0.92), true)
	draw_rect(Rect2(x0 + 4.5, y_top + 6.0, maxf(1.0, w * 0.14), h - 9.0), Color(0.72, 0.56, 0.38, 0.85), true)
	# Vệt bóng tối bên sườn phải (Shadow Edge)
	draw_rect(Rect2(x1 - maxf(3.0, w * 0.24), y_top + 4.0, maxf(3.0, w * 0.24), h - 4.0), Color(0.14, 0.09, 0.05, 0.98), true)

	# 3. Chân cọc ngấm nước biển sẫm màu & rêu tảo ẩm ướt ở đáy
	var wet_h := minf(18.0, h * 0.35)
	draw_rect(Rect2(x0, y_bot - wet_h, w, wet_h), Color(0.11, 0.08, 0.05, 0.70), true)
	draw_rect(Rect2(x0 + 1.0, y_bot - wet_h * 0.6, w - 2.0, wet_h * 0.6), Color(0.22, 0.34, 0.15, 0.65), true)

	# 4. Thớ gỗ uốn lượn tự nhiên & vết nứt phong hóa dọc thân cọc
	var grain_x1 := x0 + w * 0.32
	var grain_x2 := x0 + w * 0.68
	draw_line(Vector2(grain_x1, y_top + 8.0), Vector2(grain_x1 + 1.5, y_top + h * 0.45), Color(0.18, 0.11, 0.06, 0.82), 1.4)
	draw_line(Vector2(grain_x1 + 1.5, y_top + h * 0.45), Vector2(grain_x1 - 1.0, y_bot - 6.0), Color(0.18, 0.11, 0.06, 0.82), 1.2)
	draw_line(Vector2(grain_x2, y_top + 12.0), Vector2(grain_x2 - 1.5, y_top + h * 0.55), Color(0.16, 0.10, 0.05, 0.75), 1.4)
	draw_line(Vector2(grain_x2 - 1.5, y_top + h * 0.55), Vector2(grain_x2 + 0.5, y_bot - 8.0), Color(0.16, 0.10, 0.05, 0.75), 1.2)

	# Mắt gỗ mộc mạc tự nhiên (Knothole)
	if h >= 48.0 and int(x0) % 2 == 0:
		var knot_y := y_top + h * 0.38
		draw_ellipse_ring(Vector2(cx - 1.0, knot_y), 3.5, 5.0, Color(0.15, 0.09, 0.05, 0.95))
		draw_circle(Vector2(cx - 1.0, knot_y), 1.8, Color(0.10, 0.06, 0.03, 0.98))

	# 5. Đỉnh cọc cắt vát bo tròn mềm mại với vân vòng tuổi gỗ (Concentric Wood Rings)
	var cap_rx := r
	var cap_ry := minf(5.5, w * 0.28)
	var cap_center := Vector2(cx, y_top + cap_ry)
	# Mặt cắt gỗ
	draw_colored_polygon(_get_ellipse_points(cap_center, cap_rx, cap_ry, 16), Color(0.50, 0.36, 0.22, 0.98))
	draw_polyline(_get_ellipse_points(cap_center, cap_rx, cap_ry, 16), Color(0.24, 0.16, 0.09, 0.95), 1.6)
	# Vòng sinh trưởng của thân cây gỗ (Annual Rings)
	draw_polyline(_get_ellipse_points(cap_center, cap_rx * 0.65, cap_ry * 0.65, 12), Color(0.38, 0.27, 0.16, 0.85), 1.2)
	draw_polyline(_get_ellipse_points(cap_center, cap_rx * 0.32, cap_ry * 0.32, 10), Color(0.28, 0.19, 0.10, 0.85), 1.2)
	# Vết nứt tỏa tia từ tâm mặt cắt gỗ
	draw_line(cap_center, cap_center + Vector2(cap_rx * 0.8, -1.0), Color(0.16, 0.10, 0.05, 0.90), 1.4)
	draw_line(cap_center, cap_center + Vector2(-cap_rx * 0.6, 2.0), Color(0.16, 0.10, 0.05, 0.80), 1.2)

	# 6. Dây thừng xơ dừa quấn bện xoắn mềm mại quanh cọc (Coir Hemp Rope)
	if with_rope and h >= 36.0:
		var rope_y := y_top + minf(16.0, h * 0.26)
		# 3 vòng dây thừng quấn nghiêng tự nhiên
		for ri in range(3):
			var ry := rope_y + float(ri) * 4.5
			var rope_col := Color(0.78, 0.66, 0.42, 0.98) if ri % 2 == 0 else Color(0.65, 0.52, 0.32, 0.98)
			# Vòng dây ôm thân cọc cong võng nhẹ
			var rope_pts := PackedVector2Array([
				Vector2(x0 - 2.0, ry - 1.0),
				Vector2(cx, ry + 2.0),
				Vector2(x1 + 2.0, ry + 1.0)
			])
			draw_polyline(rope_pts, Color(0.20, 0.14, 0.08, 0.85), 4.2)
			draw_polyline(rope_pts, rope_col, 2.8)
			# Mắt xoắn sợi thừng
			for si in range(int(w / 6.0)):
				var sx := x0 + 2.0 + float(si) * 6.0
				draw_line(Vector2(sx, ry), Vector2(sx + 2.5, ry + 3.0), Color(0.38, 0.28, 0.16, 0.90), 1.2)

		# Nút thắt dây thừng gồ lên bên cạnh cọc
		draw_circle(Vector2(x0 - 1.0, rope_y + 4.5), 3.2, Color(0.72, 0.60, 0.38, 0.98))
		draw_circle(Vector2(x0 - 1.0, rope_y + 4.5), 1.8, Color(0.36, 0.26, 0.14, 0.98))
		# Đầu dây thừng buông thõng tự nhiên mềm mại
		var loose_pts := PackedVector2Array([
			Vector2(x0 - 1.0, rope_y + 4.5),
			Vector2(x0 - 4.5, rope_y + 13.0),
			Vector2(x0 - 2.5, rope_y + 22.0)
		])
		draw_polyline(loose_pts, Color(0.70, 0.58, 0.36, 0.95), 2.2)

	# 7. Vỏ hàu biển và ốc bám ở chân cọc gần mép cát (Coastal Barnacles)
	if h >= 42.0:
		var barnacle_col := Color(0.85, 0.85, 0.80, 0.92)
		draw_circle(Vector2(x0 + 3.0, y_bot - 8.0), 1.8, barnacle_col)
		draw_circle(Vector2(x0 + 4.0, y_bot - 14.0), 1.4, barnacle_col)
		draw_circle(Vector2(x1 - 3.5, y_bot - 10.0), 1.6, barnacle_col)

func _get_ellipse_points(center: Vector2, rx: float, ry: float, segs: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs):
		var a := float(i) * TAU / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func draw_ellipse_ring(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := _get_ellipse_points(center, rx, ry, 16)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.4)


func _draw_pilings_and_supports() -> void:
	# Cọc neo trang trí ven biển ở đầu bãi (không cản đường)
	_draw_wooden_post(152.0, 166.0, 566.0, 600.0, true)
	_draw_wooden_post(208.0, 222.0, 574.0, 600.0, false)
	draw_line(Vector2(159.0, 578.0), Vector2(215.0, 582.0), Color(0.68, 0.56, 0.34, 0.85), 2.2)

	# Cụm cọc x6–9 (288..424)
	_draw_wooden_post(292.0, 314.0, 552.0, 600.0, true)
	_draw_wooden_post(320.0, 342.0, 552.0, 600.0, true)
	_draw_wooden_post(368.0, 392.0, 504.0, 600.0, true)
	_draw_wooden_post(398.0, 422.0, 504.0, 600.0, true)

	# Chân cọc chống Platform P1 (x7..11 = 336..528, y=504)
	_draw_wooden_post(496.0, 512.0, 522.0, 600.0, false)

	# Cụm cọc x13–16 (624..768, cao 2 ô) gồm 4 cọc gỗ đóng cát + mặt ván gỗ thật
	for cx in [630.0, 666.0, 702.0, 738.0]:
		_draw_wooden_post(cx, cx + 24.0, 504.0, 600.0, true)
	_draw_realistic_coastal_plank(624.0, 504.0, 144.0, 16.0, 77)

	# Cọc gỗ thấp ven cát gần x17 & P2 (864..1056, y=456)
	_draw_wooden_post(808.0, 822.0, 568.0, 600.0, true)
	_draw_wooden_post(878.0, 894.0, 474.0, 600.0, true)
	_draw_wooden_post(1026.0, 1042.0, 474.0, 600.0, true)


func _draw_realistic_coastal_plank(x0: float, y0: float, w: float, h: float, seed_val: int = 101) -> void:
	var x1 := x0 + w
	var y1 := y0 + h

	# 1. Thân ván gỗ phong hóa (Weathered Coastal Driftwood Body)
	# Lớp nền sẫm màu đổ bóng đáy
	draw_rect(Rect2(x0, y0, w, h), Color(0.20, 0.13, 0.08, 0.98), true)
	# Lõi gỗ nâu trầm tự nhiên
	draw_rect(Rect2(x0 + 1.5, y0 + 2.0, w - 3.0, h - 3.5), Color(0.36, 0.25, 0.16, 0.98), true)
	# Dải sáng phơi nắng biển trên mặt sàn (Sun-bleached Highlight)
	draw_rect(Rect2(x0 + 2.0, y0, w - 4.0, 3.5), Color(0.72, 0.58, 0.38, 0.95), true)
	draw_line(Vector2(x0 + 1.0, y0 + 1.0), Vector2(x1 - 1.0, y0 + 1.0), Color(0.90, 0.78, 0.55, 0.95), 1.5)
	# Vệt bóng tối bên dưới sàn (Under-plank Ambient Shadow)
	draw_line(Vector2(x0, y1), Vector2(x1, y1), Color(0.12, 0.08, 0.04, 0.98), 2.0)

	# 2. Các thớ gỗ ngang uốn lượn tự nhiên dọc thân sàn
	for gi in range(3):
		var gy := y0 + 4.5 + float(gi) * (h - 7.0) / 2.0
		var wave_amp := 1.2 if gi % 2 == 0 else -1.0
		var pts := PackedVector2Array()
		var steps := int(w / 18.0)
		for s in range(steps + 1):
			var sx := x0 + float(s) * (w / float(steps))
			var sy := gy + sin(float(s) * 1.5 + float(gi) * 2.3 + float(seed_val)) * wave_amp
			pts.append(Vector2(sx, sy))
		draw_polyline(pts, Color(0.24, 0.16, 0.10, 0.75), 1.2)

	# 3. Các khe ghép nối ván gỗ phong hóa (Vertical Plank Joints)
	for jx in [x0 + 36.0, x0 + 72.0, x0 + 108.0]:
		# Khe nứt giữa 2 thanh ván ghép
		draw_line(Vector2(jx, y0), Vector2(jx, y1), Color(0.14, 0.09, 0.05, 0.95), 1.8)
		draw_line(Vector2(jx + 1.0, y0 + 2.0), Vector2(jx + 1.0, y1 - 1.0), Color(0.48, 0.36, 0.24, 0.65), 1.0)
		# Nứt vát nhẹ ở mép khe
		draw_line(Vector2(jx - 2.0, y0), Vector2(jx, y0 + 3.0), Color(0.16, 0.10, 0.06, 0.85), 1.2)

	# 4. Đầu vát bo tròn mềm mại 2 bên mép sàn gỗ
	draw_line(Vector2(x0, y0 + 1.0), Vector2(x0 + 3.0, y0), Color(0.55, 0.42, 0.28, 0.9), 1.5)
	draw_line(Vector2(x0, y1 - 1.0), Vector2(x0 + 3.0, y1), Color(0.15, 0.10, 0.05, 0.9), 1.5)
	draw_line(Vector2(x1, y0 + 1.0), Vector2(x1 - 3.0, y0), Color(0.55, 0.42, 0.28, 0.9), 1.5)
	draw_line(Vector2(x1, y1 - 1.0), Vector2(x1 - 3.0, y1), Color(0.15, 0.10, 0.05, 0.9), 1.5)

	# 5. Đinh sắt cổ đóng giữ ván vào 4 cọc trụ bên dưới (Rusted Iron Studs)
	for post_cx in [642.0, 678.0, 714.0, 750.0]:
		# Quầng rỉ sét màu nâu cam
		draw_circle(Vector2(post_cx, y0 + 4.5), 3.0, Color(0.45, 0.22, 0.10, 0.45))
		draw_circle(Vector2(post_cx, y0 + 11.5), 3.0, Color(0.45, 0.22, 0.10, 0.45))
		# Đầu đinh sắt đập tay sẫm màu
		draw_circle(Vector2(post_cx, y0 + 4.5), 1.8, Color(0.18, 0.15, 0.14, 0.95))
		draw_circle(Vector2(post_cx, y0 + 11.5), 1.8, Color(0.18, 0.15, 0.14, 0.95))
		# Điểm sáng kim loại
		draw_circle(Vector2(post_cx - 0.5, y0 + 4.0), 0.7, Color(0.65, 0.60, 0.55, 0.85))
		draw_circle(Vector2(post_cx - 0.5, y0 + 11.0), 0.7, Color(0.65, 0.60, 0.55, 0.85))

	# 6. Mắt gỗ phong hóa tự nhiên (Rustic Knotholes)
	for knot_pos in [Vector2(x0 + 52.0, y0 + 9.0), Vector2(x0 + 124.0, y0 + 8.0)]:
		draw_ellipse_ring(knot_pos, 4.0, 2.2, Color(0.16, 0.10, 0.05, 0.92))
		draw_circle(knot_pos, 1.2, Color(0.09, 0.05, 0.02, 0.98))

	# 7. Rêu tảo biển ẩm ướt ở mép dưới ván nơi tiếp giáp cọc gỗ
	for post_cx in [642.0, 678.0, 714.0, 750.0]:
		draw_rect(Rect2(post_cx - 10.0, y1 - 2.5, 20.0, 2.5), Color(0.20, 0.34, 0.14, 0.70), true)
		draw_line(Vector2(post_cx - 8.0, y1), Vector2(post_cx + 8.0, y1 + 1.2), Color(0.26, 0.42, 0.18, 0.60), 1.2)


func _draw_basket_boat(base_pos: Vector2) -> void:
	# Thuyền gỗ chèo tay chân thực nằm trên bãi cát lối đi (Realistic Coastal Wooden Rowing Skiff at x ≈ 560, y = 600)
	var x_c := base_pos.x
	var y_sand := base_pos.y

	# 1. Bóng đổ của thân thuyền trên mặt cát (Ambient Contact Shadow)
	draw_ellipse_boat(Vector2(x_c, y_sand + 1.0), 54.0, 5.0, Color(0.38, 0.28, 0.16, 0.65))
	draw_ellipse_boat(Vector2(x_c + 2.0, y_sand), 42.0, 3.2, Color(0.24, 0.16, 0.08, 0.85))

	# 2. Lòng trong thuyền gỗ nhìn ở góc phối cảnh nghiêng (Inner Hull Cavity)
	var inner_pts := PackedVector2Array([
		Vector2(x_c - 52.0, y_sand - 16.0),
		Vector2(x_c - 20.0, y_sand - 21.0),
		Vector2(x_c + 20.0, y_sand - 21.0),
		Vector2(x_c + 50.0, y_sand - 15.0),
		Vector2(x_c + 36.0, y_sand - 8.0),
		Vector2(x_c - 36.0, y_sand - 8.0),
	])
	draw_colored_polygon(inner_pts, Color(0.18, 0.12, 0.08, 0.98))
	# Sàn ván đáy thuyền (Floorboards)
	draw_line(Vector2(x_c - 30.0, y_sand - 10.0), Vector2(x_c + 30.0, y_sand - 10.0), Color(0.32, 0.22, 0.14), 2.0)
	draw_line(Vector2(x_c - 26.0, y_sand - 13.0), Vector2(x_c + 26.0, y_sand - 13.0), Color(0.26, 0.18, 0.10), 1.6)

	# Các xương sườn cong bằng gỗ chịu lực (Curved Wooden Ribs / Frames)
	for rx in [-28.0, -14.0, 14.0, 28.0]:
		draw_line(Vector2(x_c + rx, y_sand - 19.0), Vector2(x_c + rx * 0.82, y_sand - 8.0), Color(0.42, 0.30, 0.18), 1.8)

	# Ghế ngồi ván gỗ ngang giữa thuyền (Wooden Bench Thwart)
	var thwart_pts := PackedVector2Array([
		Vector2(x_c - 8.0, y_sand - 18.0),
		Vector2(x_c + 8.0, y_sand - 18.0),
		Vector2(x_c + 10.0, y_sand - 13.0),
		Vector2(x_c - 10.0, y_sand - 13.0),
	])
	draw_colored_polygon(thwart_pts, Color(0.52, 0.38, 0.24, 0.98))
	draw_line(Vector2(x_c - 8.0, y_sand - 18.0), Vector2(x_c + 8.0, y_sand - 18.0), Color(0.72, 0.55, 0.35), 1.2)
	draw_circle(Vector2(x_c - 6.0, y_sand - 15.5), 1.0, Color(0.18, 0.12, 0.06)) # Đinh chốt ván
	draw_circle(Vector2(x_c + 6.0, y_sand - 15.5), 1.0, Color(0.18, 0.12, 0.06))

	# 3. Vỏ ngoài thuyền ghép ván chồng mí (Clinker / Lapstrake Hull Planking)
	# Dải ván 1 (Garboard strake - dải sát sống đáy tiếp xúc cát, ẩm ướt & rêu tảo nhẹ)
	var strake1 := PackedVector2Array([
		Vector2(x_c - 46.0, y_sand - 6.0),
		Vector2(x_c + 44.0, y_sand - 6.0),
		Vector2(x_c + 34.0, y_sand),
		Vector2(x_c - 36.0, y_sand),
	])
	draw_colored_polygon(strake1, Color(0.24, 0.16, 0.10, 0.98))
	# Vệt rêu tảo biển ven đáy
	draw_line(Vector2(x_c - 32.0, y_sand - 1.0), Vector2(x_c + 30.0, y_sand - 1.0), Color(0.22, 0.38, 0.16, 0.70), 1.8)

	# Dải ván 2 (Dải ván thân giữa - vân gỗ tự nhiên)
	var strake2 := PackedVector2Array([
		Vector2(x_c - 50.0, y_sand - 12.0),
		Vector2(x_c + 48.0, y_sand - 12.0),
		Vector2(x_c + 44.0, y_sand - 6.0),
		Vector2(x_c - 46.0, y_sand - 6.0),
	])
	draw_colored_polygon(strake2, Color(0.40, 0.28, 0.18, 0.98))
	draw_line(Vector2(x_c - 46.0, y_sand - 6.0), Vector2(x_c + 44.0, y_sand - 6.0), Color(0.15, 0.10, 0.06), 1.5) # Đường khe ván
	draw_line(Vector2(x_c - 48.0, y_sand - 11.0), Vector2(x_c + 46.0, y_sand - 11.0), Color(0.56, 0.40, 0.26), 1.0) # Thớ gỗ sáng

	# Dải ván 3 (Sheer strake - dải ván mép trên phơi nắng gió biển)
	var strake3 := PackedVector2Array([
		Vector2(x_c - 54.0, y_sand - 18.0),
		Vector2(x_c + 52.0, y_sand - 17.0),
		Vector2(x_c + 48.0, y_sand - 12.0),
		Vector2(x_c - 50.0, y_sand - 12.0),
	])
	draw_colored_polygon(strake3, Color(0.55, 0.40, 0.26, 0.98))
	draw_line(Vector2(x_c - 50.0, y_sand - 12.0), Vector2(x_c + 48.0, y_sand - 12.0), Color(0.18, 0.12, 0.07), 1.5)

	# 4. Mạn thuyền vát dày & Mũi/Lái cong vút lượn mềm mại (Gunwale & Curving Stem/Stern Posts)
	# Mạn thuyền lượn sóng tự nhiên
	var gunwale_pts := PackedVector2Array([
		Vector2(x_c - 58.0, y_sand - 23.0),
		Vector2(x_c - 54.0, y_sand - 18.0),
		Vector2(x_c - 28.0, y_sand - 16.5),
		Vector2(x_c, y_sand - 16.0),
		Vector2(x_c + 28.0, y_sand - 16.5),
		Vector2(x_c + 52.0, y_sand - 17.0),
		Vector2(x_c + 55.0, y_sand - 21.0)
	])
	draw_polyline(gunwale_pts, Color(0.76, 0.58, 0.38), 2.5)
	draw_polyline(gunwale_pts, Color(0.92, 0.76, 0.52), 1.2) # Viền sáng mép trên

	# Bọc đồng mũi thuyền bo tròn thanh thoát
	draw_circle(Vector2(x_c - 58.0, y_sand - 23.0), 2.0, Color(0.85, 0.70, 0.25))
	draw_circle(Vector2(x_c + 55.0, y_sand - 21.0), 2.0, Color(0.85, 0.70, 0.25))

	# Cọc chèo bằng đồng hai bên mạn (Bronze Rowlocks)
	draw_line(Vector2(x_c - 16.0, y_sand - 22.0), Vector2(x_c - 16.0, y_sand - 18.0), Color(0.85, 0.72, 0.25), 2.0)
	draw_arc(Vector2(x_c - 16.0, y_sand - 22.0), 2.5, PI, TAU, 8, Color(0.85, 0.72, 0.25), 1.5)
	draw_line(Vector2(x_c + 18.0, y_sand - 22.0), Vector2(x_c + 18.0, y_sand - 18.0), Color(0.85, 0.72, 0.25), 2.0)
	draw_arc(Vector2(x_c + 18.0, y_sand - 22.0), 2.5, PI, TAU, 8, Color(0.85, 0.72, 0.25), 1.5)

	# 5. Mái chèo gỗ chạm khắc tinh xảo tựa ngang mạn thuyền (Carved Wooden Oar)
	# Cán chèo gỗ tần bì vát thon
	var oar_p1 := Vector2(x_c - 18.0, y_sand - 38.0)
	var oar_p2 := Vector2(x_c + 58.0, y_sand + 1.0)
	draw_line(oar_p1, oar_p2, Color(0.18, 0.12, 0.08), 3.2) # Bóng đổ cán
	draw_line(oar_p1, oar_p2, Color(0.75, 0.58, 0.38), 2.4) # Thân gỗ sáng
	draw_line(oar_p1, oar_p2, Color(0.92, 0.80, 0.58), 1.0) # Vệt chói nắng
	# Đai đồng giữ chèo ở cọc chèo
	draw_circle(Vector2(x_c + 18.0, y_sand - 19.0), 2.2, Color(0.85, 0.70, 0.25))

	# Lưỡi bơi mái chèo (Oar Blade)
	var blade_pts := PackedVector2Array([
		Vector2(x_c + 40.0, y_sand - 11.0),
		Vector2(x_c + 64.0, y_sand - 2.0),
		Vector2(x_c + 68.0, y_sand + 2.0),
		Vector2(x_c + 48.0, y_sand - 5.0),
	])
	draw_colored_polygon(blade_pts, Color(0.65, 0.48, 0.32, 0.98))
	draw_polyline(blade_pts + PackedVector2Array([blade_pts[0]]), Color(0.35, 0.22, 0.14), 1.2)
	draw_line(Vector2(x_c + 42.0, y_sand - 9.0), Vector2(x_c + 66.0, y_sand), Color(0.88, 0.72, 0.48), 1.0) # Gân sống lưỡi chèo

	# Cuộn dây thừng gai buộc ở mũi thuyền (Coiled Hemp Painter Rope)
	draw_arc(Vector2(x_c - 46.0, y_sand - 17.0), 3.8, 0.0, TAU, 10, Color(0.72, 0.62, 0.45), 1.5)
	draw_arc(Vector2(x_c - 45.0, y_sand - 16.0), 5.5, 0.0, TAU, 10, Color(0.65, 0.55, 0.38), 1.5)
	draw_line(Vector2(x_c - 42.0, y_sand - 16.0), Vector2(x_c - 30.0, y_sand - 10.0), Color(0.72, 0.62, 0.45), 1.4)

func draw_ellipse_boat(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs := 16
	for i in range(segs):
		var ang := float(i) * TAU / float(segs)
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	pts.append(pts[0])
	draw_colored_polygon(pts, col)


func _draw_shipwreck_and_mast() -> void:
	# 1. Thân tàu thép đắm cỡ lớn x = 1118..1536, y = 468..604 (nghiêng đâm vào bãi cát)
	# Lườn đáy chống hà (anti-fouling) màu đỏ gạch sẫm + rêu biển/hàu bám chân lườn
	var lower_keel := PackedVector2Array([
		Vector2(1172.0, 558.0),
		Vector2(1536.0, 558.0),
		Vector2(1536.0, 604.0),
		Vector2(1208.0, 604.0),
	])
	draw_colored_polygon(lower_keel, Color(0.36, 0.12, 0.12, 0.98))
	draw_line(Vector2(1208.0, 603.0), Vector2(1536.0, 603.0), Color(0.18, 0.08, 0.08, 0.95), 3.0)
	# Mảng rêu biển & cặn muối ven mép nước cát
	for rx in range(1216, 1530, 28):
		var r_h: float = 4.0 + float((rx * 7) % 6)
		draw_rect(Rect2(float(rx), 598.0 - r_h * 0.5, 18.0, r_h), Color(0.18, 0.32, 0.16, 0.65), true)

	# Thân chính bọc thép đa giác (vỏ tàu chiến bọc giáp với đường lượn naval mạn tàu mềm mại)
	var main_hull := PackedVector2Array([
		Vector2(1116.0, 492.0),
		Vector2(1368.0, 492.0),
		Vector2(1374.0, 486.0),
		Vector2(1378.0, 474.0),
		Vector2(1384.0, 468.0),
		Vector2(1536.0, 468.0),
		Vector2(1536.0, 566.0),
		Vector2(1174.0, 566.0),
		Vector2(1154.0, 556.0),
		Vector2(1136.0, 540.0),
		Vector2(1124.0, 520.0),
		Vector2(1118.0, 504.0),
	])
	draw_colored_polygon(main_hull, Color(0.12, 0.16, 0.22, 0.98))
	# Lớp đổ bóng dầm giáp dưới
	draw_colored_polygon(PackedVector2Array([
		Vector2(1116.0, 492.0),
		Vector2(1368.0, 492.0),
		Vector2(1368.0, 508.0),
		Vector2(1136.0, 508.0),
	]), Color(0.08, 0.11, 0.15, 0.85))
	# Viền thép góc mạn tàu bo mềm
	draw_polyline(main_hull + PackedVector2Array([main_hull[0]]), Color(0.48, 0.60, 0.72, 0.95), 2.2)

	# Các tấm giáp thép ghép nối, đường hàn & đinh tán đôi chân thực
	for panel_x in [1204.0, 1276.0, 1348.0, 1424.0, 1492.0]:
		draw_line(Vector2(panel_x, 500.0), Vector2(panel_x, 564.0), Color(0.08, 0.10, 0.14, 0.95), 2.2)
		draw_line(Vector2(panel_x + 1.2, 500.0), Vector2(panel_x + 1.2, 564.0), Color(0.48, 0.58, 0.72, 0.65), 1.0)
		# Vệt rỉ sét kim loại chảy dọc mối nối
		draw_rect(Rect2(panel_x + 3.0, 514.0, 8.0, 42.0), Color(0.40, 0.20, 0.10, 0.65), true)
		for ry in [508.0, 524.0, 540.0, 556.0]:
			draw_circle(Vector2(panel_x - 3.5, ry), 1.6, Color(0.60, 0.70, 0.80, 0.9))
			draw_circle(Vector2(panel_x - 3.5, ry), 0.7, Color(0.08, 0.10, 0.14))

	# Dải sơn cảnh báo vàng-đen dọc mạn boong tàu
	draw_rect(Rect2(1146.0, 500.0, 230.0, 8.0), Color(0.85, 0.68, 0.18, 0.92), true)
	for hx in range(1150, 1372, 20):
		draw_rect(Rect2(float(hx), 500.0, 10.0, 8.0), Color(0.10, 0.11, 0.14, 0.95), true)

	# Vết thủng nổ lớn giữa mạn tàu lộ dầm thép xoắn cong + tia lửa điện chập
	var gash := PackedVector2Array([
		Vector2(1288.0, 532.0),
		Vector2(1336.0, 522.0),
		Vector2(1360.0, 546.0),
		Vector2(1324.0, 564.0),
		Vector2(1282.0, 556.0),
	])
	draw_colored_polygon(gash, Color(0.04, 0.05, 0.08, 0.98))
	draw_polyline(gash + PackedVector2Array([gash[0]]), Color(0.65, 0.38, 0.18, 0.95), 2.2)
	draw_line(Vector2(1298.0, 530.0), Vector2(1334.0, 558.0), Color(0.42, 0.48, 0.58), 2.6)
	draw_line(Vector2(1346.0, 528.0), Vector2(1304.0, 556.0), Color(0.42, 0.48, 0.58), 2.2)
	var spark_pulse := 0.5 + 0.5 * sin(_time * 11.0)
	if spark_pulse > 0.45:
		draw_circle(Vector2(1326.0, 542.0), 4.5 * spark_pulse, Color(1.0, 0.82, 0.35, 0.95))
		draw_line(Vector2(1326.0, 542.0), Vector2(1332.0, 536.0), Color(0.4, 0.9, 1.0, 0.9), 1.8)

	# Cửa sổ tròn bọc đồng đúc dày (Heavy Bronze Portholes)
	for px in [1220.0, 1260.0, 1404.0, 1464.0]:
		var py := 542.0 if px < 1380.0 else 532.0
		draw_circle(Vector2(px, py), 11.5, Color(0.68, 0.52, 0.22, 0.98))
		draw_circle(Vector2(px, py), 8.5, Color(0.04, 0.06, 0.10, 0.98))
		draw_circle(Vector2(px - 1.5, py - 1.5), 5.5, Color(0.20, 0.65, 0.85, 0.65))
		draw_line(Vector2(px - 4.0, py - 4.0), Vector2(px + 4.0, py + 4.0), Color(0.92, 0.98, 1.0, 0.70), 1.4)
		for bi in range(6):
			var bang := float(bi) * (TAU / 6.0)
			draw_circle(Vector2(px + cos(bang) * 10.0, py + sin(bang) * 10.0), 1.1, Color(0.18, 0.14, 0.08))

	# Mỏ neo sắt khổng lồ và dây xích rỉ trước mũi tàu
	draw_line(Vector2(1152.0, 510.0), Vector2(1152.0, 574.0), Color(0.32, 0.25, 0.20), 4.2)
	for cy in range(514, 572, 9):
		draw_arc(Vector2(1152.0, float(cy)), 3.5, 0.0, TAU, 10, Color(0.62, 0.46, 0.28), 1.8)
	draw_rect(Rect2(1146.0, 572.0, 12.0, 20.0), Color(0.20, 0.22, 0.26), true)
	draw_arc(Vector2(1152.0, 588.0), 16.0, 0.20, PI - 0.20, 16, Color(0.35, 0.38, 0.44), 5.0)
	draw_line(Vector2(1136.0, 578.0), Vector2(1168.0, 578.0), Color(0.48, 0.38, 0.26), 3.2)

	# 2. Cầu thang lên boong tàu (x = 1080..1152) với bậc kim loại và lan can an toàn
	draw_line(Vector2(1084.0, 570.0), Vector2(1084.0, 600.0), Color(0.40, 0.48, 0.58), 3.5)
	draw_line(Vector2(1116.0, 524.0), Vector2(1116.0, 554.0), Color(0.40, 0.48, 0.58), 3.2)
	draw_line(Vector2(1150.0, 474.0), Vector2(1150.0, 504.0), Color(0.40, 0.48, 0.58), 3.5)
	draw_line(Vector2(1084.0, 570.0), Vector2(1150.0, 474.0), Color(0.88, 0.68, 0.22, 0.98), 3.0)
	draw_line(Vector2(1084.0, 584.0), Vector2(1150.0, 488.0), Color(0.55, 0.64, 0.74, 0.88), 2.0)
	for st_i in range(5):
		var st_t: float = float(st_i) / 4.0
		var st_x := lerpf(1084.0, 1150.0, st_t)
		var st_y := lerpf(600.0, 504.0, st_t)
		draw_rect(Rect2(st_x - 3.0, st_y, 14.0, 5.0), Color(0.24, 0.30, 0.38, 0.98), true)
		draw_line(Vector2(st_x - 3.0, st_y), Vector2(st_x + 11.0, st_y), Color(0.75, 0.85, 0.95), 1.5)

	# 3. Đài chỉ huy (Superstructure) tàu bọc thép 2 tầng + ống khói + radar + cờ hải tặc
	var bridge_body := PackedVector2Array([
		Vector2(1386.0, 468.0),
		Vector2(1396.0, 314.0),
		Vector2(1536.0, 314.0),
		Vector2(1536.0, 468.0),
	])
	draw_colored_polygon(bridge_body, Color(0.10, 0.13, 0.18, 0.96))
	draw_polyline(bridge_body, Color(0.42, 0.52, 0.62, 0.92), 2.2)

	# Cabin lái trên cao với kính nứt vỡ
	var wheelhouse := PackedVector2Array([
		Vector2(1380.0, 266.0),
		Vector2(1536.0, 266.0),
		Vector2(1536.0, 314.0),
		Vector2(1392.0, 314.0),
	])
	draw_colored_polygon(wheelhouse, Color(0.15, 0.20, 0.28, 0.96))
	draw_polyline(wheelhouse + PackedVector2Array([wheelhouse[0]]), Color(0.55, 0.66, 0.78, 0.95), 2.2)
	for wx in [1398.0, 1434.0, 1470.0]:
		draw_rect(Rect2(wx, 276.0, 28.0, 20.0), Color(0.07, 0.18, 0.26, 0.95), true)
		draw_rect(Rect2(wx, 276.0, 28.0, 20.0), Color(0.44, 0.68, 0.80, 0.9), false, 1.6)
		draw_line(Vector2(wx + 4.0, 278.0), Vector2(wx + 18.0, 294.0), Color(0.88, 0.96, 1.0, 0.65), 1.5)

	# Ống khói tàu nghiêng & rỉ sét với sọc cảnh báo đỏ
	var funnel := PackedVector2Array([
		Vector2(1486.0, 214.0),
		Vector2(1522.0, 220.0),
		Vector2(1514.0, 266.0),
		Vector2(1476.0, 266.0),
	])
	draw_colored_polygon(funnel, Color(0.22, 0.16, 0.16, 0.98))
	draw_rect(Rect2(1484.0, 224.0, 34.0, 8.0), Color(0.78, 0.20, 0.18, 0.92), true)

	# Cột tháp radar thép giàn tại x = 1414 & đèn báo đỏ nhấp nháy
	draw_line(Vector2(1414.0, 150.0), Vector2(1414.0, 314.0), Color(0.48, 0.58, 0.68), 4.5)
	draw_line(Vector2(1426.0, 172.0), Vector2(1426.0, 314.0), Color(0.36, 0.45, 0.54), 3.0)
	for truss_y in range(180, 310, 24):
		draw_line(Vector2(1414.0, float(truss_y)), Vector2(1426.0, float(truss_y + 14)), Color(0.40, 0.50, 0.60), 1.8)
	draw_line(Vector2(1372.0, 206.0), Vector2(1468.0, 218.0), Color(0.58, 0.66, 0.74), 3.5)
	var beacon_alpha := 0.35 + 0.65 * maxf(0.0, sin(_time * 4.5))
	draw_circle(Vector2(1414.0, 148.0), 4.5, Color(1.0, 0.22, 0.18, beacon_alpha))
	draw_circle(Vector2(1414.0, 148.0), 12.0, Color(1.0, 0.22, 0.18, beacon_alpha * 0.35))

	# Cờ Hải Tặc sọ đầu lâu bay phấp phới theo gió biển
	var sway := sin(_time * 2.8) * 6.5
	var flag_pts := PackedVector2Array([
		Vector2(1426.0, 162.0),
		Vector2(1498.0 + sway, 174.0),
		Vector2(1486.0 + sway * 1.1, 202.0),
		Vector2(1456.0 + sway * 0.6, 196.0),
		Vector2(1426.0, 212.0),
	])
	draw_colored_polygon(flag_pts, Color(0.12, 0.08, 0.11, 0.95))
	draw_polyline(flag_pts, Color(0.88, 0.24, 0.22, 0.92), 2.0)
	var skull_center := Vector2(1456.0 + sway * 0.45, 186.0)
	draw_circle(skull_center, 6.5, Color(0.94, 0.92, 0.86, 0.95))
	draw_circle(skull_center + Vector2(-2.2, -1.0), 1.6, Color(0.10, 0.08, 0.10))
	draw_circle(skull_center + Vector2(2.2, -1.0), 1.6, Color(0.10, 0.08, 0.10))
	draw_line(skull_center + Vector2(-8.0, 6.0), skull_center + Vector2(8.0, -5.0), Color(0.92, 0.90, 0.84, 0.88), 1.8)
	draw_line(skull_center + Vector2(-8.0, -5.0), skull_center + Vector2(8.0, 6.0), Color(0.92, 0.90, 0.84, 0.88), 1.8)
	draw_line(Vector2(1414.0, 192.0), Vector2(1152.0, 496.0), Color(0.35, 0.42, 0.48, 0.75), 1.8)

	# 4. Cửa sập khoang boong tàu bọc thép (x = 1442..1504, y = 408..468)
	var hatch_rect := Rect2(1442.0, 408.0, 62.0, 60.0)
	if not hold_opened:
		draw_rect(hatch_rect, Color(0.10, 0.13, 0.18, 0.98), true)
		draw_rect(hatch_rect, Color(0.85, 0.45, 0.18, 0.96), false, 2.5)
		draw_line(Vector2(1446.0, 412.0), Vector2(1500.0, 464.0), Color(0.35, 0.42, 0.48), 2.2)
		draw_line(Vector2(1500.0, 412.0), Vector2(1446.0, 464.0), Color(0.35, 0.42, 0.48), 2.2)
		draw_circle(Vector2(1473.0, 438.0), 8.5, Color(0.98, 0.28, 0.18, 0.90))
	else:
		draw_rect(hatch_rect, Color(0.04, 0.06, 0.10, 0.92), true)
		draw_rect(hatch_rect, Color(0.30, 0.92, 1.0, 0.98), false, 2.5)
		var h_pulse: float = 0.85 + 0.15 * sin(_time * 5.0)
		draw_circle(Vector2(1473.0, 438.0), 26.0 * h_pulse, Color(0.30, 0.92, 1.0, 0.25))
		draw_circle(Vector2(1473.0, 438.0), 10.0, Color(0.85, 0.98, 1.0, 0.95))

@tool
extends Control
class_name UltimateOrbsGauge

## Hiển thị năng lượng Ultimate dưới dạng các viên năng lượng màu vàng hình tròn.
## - Mỗi 100 điểm = 1 viên tròn đầy.
## - Khi đánh quái ăn năng lượng, mức vàng bên trong viên tròn đầy dần lên mượt mà.
## - Khi đầy 100%, viên tròn sáng rực + tỏa hào quang nhấp nháy báo hiệu có thể dùng Ultimate.
## - Tự động mở rộng lên 2 viên (hoặc nhiều hơn) khi Sam nhặt thêm ô Ultimate ở khu vực ẩn.

@export_range(8.0, 28.0, 1.0) var orb_radius: float = 13.0:
	set(value):
		orb_radius = value
		_update_min_size()
		queue_redraw()

@export_range(4.0, 24.0, 1.0) var orb_spacing: float = 10.0:
	set(value):
		orb_spacing = value
		_update_min_size()
		queue_redraw()

@export_range(2.0, 16.0, 1.0) var glow_padding: float = 7.0:
	set(value):
		glow_padding = value
		_update_min_size()
		queue_redraw()

var _max_cells: int = 1
var _target_charge: float = 0.0
var _display_charge: float = 0.0
var _time: float = 0.0
var _redraw_accum: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_min_size()
	queue_redraw()


func set_ultimate_state(current_charge: float, max_cells: int, instant: bool = false) -> void:
	var clamped_cells := maxi(1, max_cells)
	if clamped_cells != _max_cells:
		_max_cells = clamped_cells
		_update_min_size()
	_target_charge = clampf(current_charge, 0.0, float(_max_cells) * 100.0)
	if instant or Engine.is_editor_hint():
		_display_charge = _target_charge
	queue_redraw()


func _update_min_size() -> void:
	var count := maxi(1, _max_cells)
	var diameter := orb_radius * 2.0
	var total_w := float(count) * diameter + float(maxi(0, count - 1)) * orb_spacing + glow_padding * 2.0
	var total_h := diameter + glow_padding * 2.0
	custom_minimum_size = Vector2(total_w, total_h)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_visible_in_tree():
		return
	_time += delta
	var diff := _target_charge - _display_charge
	var is_animating := absf(diff) > 0.05
	if is_animating:
		_display_charge = move_toward(_display_charge, _target_charge, maxf(90.0, absf(diff) * 6.0) * delta)
	else:
		_display_charge = _target_charge
	var has_energy := _display_charge > 0.5
	if not is_animating and not has_energy:
		return
	_redraw_accum += delta
	var min_interval := 0.033 if OS.has_feature("web") else 0.016
	if is_animating or _redraw_accum >= min_interval:
		_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	var count := maxi(1, _max_cells)
	var diameter := orb_radius * 2.0
	var cy := size.y * 0.5
	var start_x := glow_padding + orb_radius

	for i in range(count):
		var center := Vector2(start_x + float(i) * (diameter + orb_spacing), cy)
		var fill := clampf((_display_charge - float(i) * 100.0) / 100.0, 0.0, 1.0)
		_draw_orb(center, fill, i)


func _draw_orb(center: Vector2, fill: float, index: int) -> void:
	var r := orb_radius
	var inner_r := r - 2.0
	var is_full := fill >= 0.995
	var pulse := 0.5 + 0.5 * sin(_time * 5.2 + float(index) * 0.85)

	# 1. Hào quang sáng rực khi viên năng lượng đã đầy
	if is_full:
		draw_circle(center, r + 4.5 + pulse * 3.0, Color(1.0, 0.78, 0.12, 0.18 + pulse * 0.16))
		draw_circle(center, r + 2.2 + pulse * 1.6, Color(1.0, 0.92, 0.35, 0.34 + pulse * 0.24))
		# 4 tia sáng tỏa ra xung quanh viên đầy
		var ray_len := r + 3.5 + pulse * 2.5
		for k in range(4):
			var ang := float(k) * PI * 0.5 + _time * 0.9
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(center + dir * (r + 0.5), center + dir * ray_len, Color(1.0, 0.96, 0.65, 0.55 + pulse * 0.35), 1.4, true)
	elif fill > 0.01:
		draw_circle(center, r + 2.0, Color(1.0, 0.78, 0.15, 0.10 + fill * 0.12))

	# 2. Lõi nền tối của viên tròn
	draw_circle(center, r, Color(0.05, 0.06, 0.11, 0.90))
	draw_circle(center, inner_r, Color(0.08, 0.09, 0.16, 0.94))

	# 3. Phần năng lượng màu vàng đầy dần từ dưới lên bên trong hình tròn
	if is_full:
		draw_circle(center, inner_r, Color(0.98, 0.76, 0.10, 0.98))
		draw_circle(center + Vector2(0.0, -inner_r * 0.08), inner_r * 0.76, Color(1.0, 0.93, 0.34, 0.96))
		draw_circle(center + Vector2(-inner_r * 0.12, -inner_r * 0.16), inner_r * 0.44, Color(1.0, 0.99, 0.82, 0.92 + pulse * 0.08))
		# Ngôi sao sáng lóe nhỏ ở tâm báo hiệu sẵn sàng
		var star_r := inner_r * (0.34 + pulse * 0.12)
		draw_line(center + Vector2(-star_r, 0.0), center + Vector2(star_r, 0.0), Color(1.0, 1.0, 0.92, 0.88), 1.4, true)
		draw_line(center + Vector2(0.0, -star_r), center + Vector2(0.0, star_r), Color(1.0, 1.0, 0.92, 0.88), 1.4, true)
	elif fill > 0.005:
		_draw_circular_liquid_fill(center, inner_r, fill, index)

	# 4. Ánh phản chiếu kính ở góc trên bên trái viên tròn
	draw_circle(center + Vector2(-r * 0.34, -r * 0.34), maxf(1.6, r * 0.18), Color(1.0, 1.0, 0.95, 0.58 if is_full else 0.32))

	# 5. Viền tròn kim loại vàng
	var rim_col := Color(1.0, 0.95, 0.52, 1.0) if is_full else Color(0.76, 0.62, 0.24, 0.90)
	draw_arc(center, r, 0.0, TAU, 36, Color(0.08, 0.05, 0.02, 0.88), 2.4, true)
	draw_arc(center, r - 0.6, 0.0, TAU, 36, rim_col, 1.8 if is_full else 1.4, true)


func _draw_circular_liquid_fill(center: Vector2, inner_r: float, fill: float, index: int) -> void:
	# Vẽ phần chất lỏng năng lượng vàng cắt gọn đúng theo biên hình tròn, dâng dần từ đáy lên đỉnh
	var y_top := center.y + inner_r - 2.0 * inner_r * fill
	var dy := clampf((y_top - center.y) / inner_r, -1.0, 1.0)
	var half_angle := asin(dy) # -PI/2 (đỉnh) .. +PI/2 (đáy)
	var start_ang := half_angle
	var end_ang := PI - half_angle

	var pts := PackedVector2Array()
	var arc_steps := 22
	for s in range(arc_steps + 1):
		var a := lerpf(start_ang, end_ang, float(s) / float(arc_steps))
		pts.append(center + Vector2(cos(a) * inner_r, sin(a) * inner_r))

	# Gợn sóng nhẹ trên bề mặt năng lượng đang nạp
	var left_x := center.x + cos(end_ang) * inner_r
	var right_x := center.x + cos(start_ang) * inner_r
	var wave_amp := minf(1.4, inner_r * 0.12) * sin(fill * PI)
	var wave_pts := PackedVector2Array()
	var wave_steps := 8
	for w in range(wave_steps + 1):
		var t := float(w) / float(wave_steps)
		var wx := lerpf(left_x, right_x, t)
		var wy := y_top + sin(t * PI * 2.0 + _time * 4.5 + float(index)) * wave_amp
		# Giữ bề mặt sóng nằm trong hình tròn
		var max_dy := sqrt(maxf(0.0, inner_r * inner_r - (wx - center.x) * (wx - center.x)))
		wy = clampf(wy, center.y - max_dy, center.y + max_dy)
		wave_pts.append(Vector2(wx, wy))
		if w > 0 and w < wave_steps:
			pts.append(Vector2(wx, wy))

	if pts.size() >= 3:
		draw_colored_polygon(pts, Color(0.96, 0.72, 0.10, 0.94))
	if wave_pts.size() >= 2:
		draw_polyline(wave_pts, Color(1.0, 0.95, 0.55, 0.95), 1.6, true)

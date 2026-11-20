@tool
extends Node2D

## Visual Cổng Đón Thang Máy R03 (Elevator Reception Terminal from R02)
## Vẽ giếng thang máy và khung trạm tiếp nhận khớp chính xác với hệ thống thang nâng từ R02 lên

var _time: float = 0.0

func _ready() -> void:
	z_index = -2
	queue_redraw()

func _process(dt: float) -> void:
	_time += dt
	queue_redraw()

func _draw() -> void:
	var shaft_w: float = 72.0
	var half_w: float = shaft_w * 0.5
	var shaft_top: float = -20.0
	var shaft_bot: float = 120.0
	var h: float = shaft_bot - shaft_top
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)
	var cyan := Color(0.22, 0.92, 1.0, 0.88)
	var emerald := Color(0.28, 1.0, 0.72, 0.95)

	# 1. Trục kính thang máy trong suốt kéo sâu xuống cổng R02
	draw_rect(Rect2(-half_w, shaft_top, shaft_w, h), Color(0.03, 0.08, 0.15, 0.72), true)
	draw_rect(Rect2(-8.0, shaft_top, 16.0, h), Color(0.10, 0.32, 0.48, 0.32), true)

	# 2. Hai ray trượt từ tính hai bên thành trục
	draw_rect(Rect2(-half_w - 4.0, shaft_top, 8.0, h), Color(0.12, 0.22, 0.34, 0.98), true)
	draw_rect(Rect2(half_w - 4.0, shaft_top, 8.0, h), Color(0.12, 0.22, 0.34, 0.98), true)
	draw_line(Vector2(-half_w, shaft_top), Vector2(-half_w, shaft_bot), cyan, 2.2)
	draw_line(Vector2(half_w, shaft_top), Vector2(half_w, shaft_bot), cyan, 2.2)

	# 3. Cuộn cảm từ tính & mũi tên chỉ hướng đẩy lên (Upward chevrons)
	var step: float = 40.0
	var scroll_ofs: float = fmod(_time * 75.0, step)
	for i in range(5):
		var y: float = shaft_bot - float(i) * step - scroll_ofs
		if y > shaft_top + 10.0 and y < shaft_bot - 10.0:
			var chev_col := Color(0.28, 1.0, 0.78, 0.55 * pulse)
			draw_line(Vector2(-10.0, y + 5.0), Vector2(0.0, y - 4.0), chev_col, 2.0, true)
			draw_line(Vector2(0.0, y - 4.0), Vector2(10.0, y + 5.0), chev_col, 2.0, true)

	# 4. Trụ đỡ cơ khí kết nối với mép sàn hai bên (x = -80 đến +80)
	# Mép sàn trái x=-80, mép sàn phải x=+80
	var beam_col := Color(0.14, 0.20, 0.28, 0.96)
	var rim_col := Color(0.35, 0.85, 1.0, 0.85)
	draw_rect(Rect2(-80.0, 0.0, 42.0, 22.0), beam_col, true)
	draw_rect(Rect2(-80.0, 0.0, 42.0, 22.0), rim_col, false, 1.5)
	draw_rect(Rect2(38.0, 0.0, 42.0, 22.0), beam_col, true)
	draw_rect(Rect2(38.0, 0.0, 42.0, 22.0), rim_col, false, 1.5)

	# Vạch sơn cảnh báo mép sàn (Hazard stripes)
	for s in range(3):
		var sx_left: float = -74.0 + float(s) * 12.0
		draw_line(Vector2(sx_left, 18.0), Vector2(sx_left + 8.0, 4.0), Color(0.98, 0.82, 0.22, 0.85), 2.0)
		var sx_right: float = 44.0 + float(s) * 12.0
		draw_line(Vector2(sx_right, 18.0), Vector2(sx_right + 8.0, 4.0), Color(0.98, 0.82, 0.22, 0.85), 2.0)

	# 5. Khung vòm tiếp nhận trên đỉnh (Top Arrival Arch & Sensors)
	draw_rect(Rect2(-half_w - 6.0, shaft_top - 6.0, shaft_w + 12.0, 10.0), Color(0.10, 0.18, 0.28, 0.98), true)
	draw_rect(Rect2(-half_w - 6.0, shaft_top - 6.0, shaft_w + 12.0, 10.0), cyan, false, 2.0)
	# Đèn tín hiệu tiếp nhận xanh ngọc
	draw_circle(Vector2(-half_w, shaft_top - 1.0), 4.0, emerald)
	draw_circle(Vector2(half_w, shaft_top - 1.0), 4.0, emerald)

	# 6. Biển hiệu Hologram "THANG MÁY R02"
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			Vector2(-70.0, shaft_top - 14.0),
			"THANG MÁY TỪ R02",
			HORIZONTAL_ALIGNMENT_CENTER,
			140.0,
			11,
			Color(0.4, 0.95, 1.0, 0.85 * pulse)
		)

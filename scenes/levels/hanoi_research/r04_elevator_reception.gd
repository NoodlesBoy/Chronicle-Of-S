@tool
extends Node2D

## Visual Cổng Đón Thang Máy R04 (Elevator Reception Terminal from R03)
## Giếng thang máy tiếp nối từ R03 lên sàn R04, nằm an toàn trên nền sàn vững chãi

var _time: float = 0.0
var _redraw_accum: float = 0.0

func _ready() -> void:
	z_index = -2
	queue_redraw()

func _process(dt: float) -> void:
	_time += dt
	_redraw_accum += dt
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()

func _draw() -> void:
	var shaft_w: float = 72.0
	var half_w: float = shaft_w * 0.5
	var shaft_top: float = -20.0
	var shaft_bot: float = 140.0
	var h: float = shaft_bot - shaft_top
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)
	var cyan := Color(0.25, 0.95, 0.85, 0.90)
	var gold := Color(1.0, 0.82, 0.28, 0.95)

	# 1. Trục kính thang máy trong suốt kéo sâu xuống cổng R03
	draw_rect(Rect2(-half_w, shaft_top, shaft_w, h), Color(0.04, 0.10, 0.14, 0.75), true)
	draw_rect(Rect2(-8.0, shaft_top, 16.0, h), Color(0.12, 0.35, 0.42, 0.35), true)

	# 2. Hai ray trượt từ tính hai bên thành trục
	draw_rect(Rect2(-half_w - 4.0, shaft_top, 8.0, h), Color(0.10, 0.18, 0.22, 0.98), true)
	draw_rect(Rect2(half_w - 4.0, shaft_top, 8.0, h), Color(0.10, 0.18, 0.22, 0.98), true)
	draw_line(Vector2(-half_w, shaft_top), Vector2(-half_w, shaft_bot), cyan, 2.2)
	draw_line(Vector2(half_w, shaft_top), Vector2(half_w, shaft_bot), cyan, 2.2)

	# 3. Mũi tên chỉ hướng đẩy lên (Upward Chevrons)
	var step: float = 38.0
	var scroll_ofs: float = fmod(_time * 75.0, step)
	for i in range(5):
		var y: float = shaft_bot - float(i) * step - scroll_ofs
		if y > shaft_top + 10.0 and y < shaft_bot - 10.0:
			var chev_col := Color(0.35, 1.0, 0.82, 0.55 * pulse)
			draw_line(Vector2(-10.0, y + 5.0), Vector2(0.0, y - 4.0), chev_col, 2.0, true)
			draw_line(Vector2(0.0, y - 4.0), Vector2(10.0, y + 5.0), chev_col, 2.0, true)

	# 4. Trụ đỡ cơ khí hai bên mép sàn
	var beam_col := Color(0.14, 0.22, 0.25, 0.98)
	var rim_col := Color(0.4, 0.95, 0.85, 0.85)
	draw_rect(Rect2(-72.0, 0.0, 36.0, 22.0), beam_col, true)
	draw_rect(Rect2(-72.0, 0.0, 36.0, 22.0), rim_col, false, 1.5)
	draw_rect(Rect2(36.0, 0.0, 36.0, 22.0), beam_col, true)
	draw_rect(Rect2(36.0, 0.0, 36.0, 22.0), rim_col, false, 1.5)

	# Vạch sơn cảnh báo mép sàn (Hazard stripes)
	for s in range(3):
		var sx_left: float = -68.0 + float(s) * 11.0
		draw_line(Vector2(sx_left, 18.0), Vector2(sx_left + 7.0, 4.0), gold, 2.0)
		var sx_right: float = 40.0 + float(s) * 11.0
		draw_line(Vector2(sx_right, 18.0), Vector2(sx_right + 7.0, 4.0), gold, 2.0)

	# 5. Khung vòm tiếp nhận trên đỉnh (Top Arrival Arch & Sensors)
	draw_rect(Rect2(-half_w - 6.0, shaft_top - 6.0, shaft_w + 12.0, 10.0), Color(0.10, 0.18, 0.22, 0.98), true)
	draw_rect(Rect2(-half_w - 6.0, shaft_top - 6.0, shaft_w + 12.0, 10.0), cyan, false, 2.0)
	draw_circle(Vector2(-half_w, shaft_top - 1.0), 4.0, cyan)
	draw_circle(Vector2(half_w, shaft_top - 1.0), 4.0, cyan)

	# 6. Biển hiệu Hologram "THANG MÁY TỪ R03"
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			Vector2(-70.0, shaft_top - 14.0),
			"THANG MÁY TỪ R03",
			HORIZONTAL_ALIGNMENT_CENTER,
			140.0,
			11,
			Color(0.4, 0.98, 0.88, 0.85 * pulse)
		)

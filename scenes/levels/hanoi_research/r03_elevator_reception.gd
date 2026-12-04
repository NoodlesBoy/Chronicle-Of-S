@tool
extends Node2D

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

## Visual Cổng Đón Thang Máy R03 (Elevator Reception Terminal from R02)
## Vẽ giếng thang máy và khung trạm tiếp nhận khớp chính xác với hệ thống thang nâng từ R02 lên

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
	var shaft_top: float = 36.0
	var shaft_bot: float = 120.0
	var h: float = shaft_bot - shaft_top
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)
	var cyan := Color(0.22, 0.92, 1.0, 0.88)
	var emerald := Color(0.28, 1.0, 0.72, 0.95)

	# 1. Trục kính thang máy trong suốt kéo sâu xuống cổng R02
	draw_rect(Rect2(-half_w, shaft_top, shaft_w, h), Color(0.03, 0.08, 0.15, 0.72), true)
	draw_rect(Rect2(-8.0, shaft_top, 16.0, h), Color(0.10, 0.32, 0.48, 0.32), true)

	# 2. Hai ray trượt từ tính hai bên thành trục
	SURFACE_ART.plate(self, Rect2(-half_w - 4.0, shaft_top, 8.0, h), Color(0.12, 0.22, 0.34, 0.98))
	SURFACE_ART.plate(self, Rect2(half_w - 4.0, shaft_top, 8.0, h), Color(0.12, 0.22, 0.34, 0.98))
	draw_line(Vector2(-half_w, shaft_top), Vector2(-half_w, shaft_bot), cyan, 2.2)
	draw_line(Vector2(half_w, shaft_top), Vector2(half_w, shaft_bot), cyan, 2.2)

	# 3. Cột nâng từ tính & luồng năng lượng đẩy lên (Mag-Lev Energy Ribbons)
	VFX_ART.draw_soft_light(self, Vector2(0.0, (shaft_top + shaft_bot) * 0.5), Vector2(shaft_w * 1.45, h * 1.1), emerald, 0.22 * pulse)
	var step: float = 42.0
	var scroll_ofs: float = fmod(_time * 82.0, step)
	for i in range(4):
		var y: float = shaft_bot - float(i) * step - scroll_ofs
		if y > shaft_top + 14.0 and y < shaft_bot - 6.0:
			var y_top := maxf(shaft_top + 8.0, y - 28.0)
			VFX_ART.draw_energy_beam(self, Vector2(0.0, y), Vector2(0.0, y_top), 24.0, emerald, 0.44 * pulse)
			VFX_ART.draw_optical_flare(self, Vector2(0.0, y_top), Vector2(36.0, 12.0), 0.0, cyan, 0.52 * pulse)

	# 4. Trụ đỡ cơ khí kết nối với mép sàn hai bên (x = -80 đến +80)
	# Mép sàn trái x=-80, mép sàn phải x=+80
	var beam_col := Color(0.14, 0.20, 0.28, 0.96)
	var rim_col := Color(0.35, 0.85, 1.0, 0.85)
	SURFACE_ART.plate(self, Rect2(-80.0, 0.0, 42.0, 22.0), beam_col)
	SURFACE_ART.plate(self, Rect2(38.0, 0.0, 42.0, 22.0), beam_col)

	# Vạch sơn cảnh báo mép sàn (Hazard stripes)
	for s in range(3):
		var sx_left: float = -74.0 + float(s) * 12.0
		draw_line(Vector2(sx_left, 18.0), Vector2(sx_left + 8.0, 4.0), Color(0.98, 0.82, 0.22, 0.85), 2.0)
		var sx_right: float = 44.0 + float(s) * 12.0
		draw_line(Vector2(sx_right, 18.0), Vector2(sx_right + 8.0, 4.0), Color(0.98, 0.82, 0.22, 0.85), 2.0)

	# 5. Khung vòm tiếp nhận trên đỉnh (chạm sát đáy platform R03_StepLeft_4)
	SURFACE_ART.plate(self, Rect2(-half_w - 6.0, shaft_top, shaft_w + 12.0, 10.0), Color(0.10, 0.18, 0.28, 0.98))
	# Đèn tín hiệu tiếp nhận xanh ngọc (Optical Flares)
	VFX_ART.draw_optical_flare(self, Vector2(-half_w, shaft_top + 5.0), Vector2(44.0, 16.0), 0.0, emerald, 0.78 * pulse)
	VFX_ART.draw_optical_flare(self, Vector2(half_w, shaft_top + 5.0), Vector2(44.0, 16.0), 0.0, emerald, 0.78 * pulse)
	VFX_ART.draw_energy_beam(self, Vector2(-half_w, shaft_top + 5.0), Vector2(half_w, shaft_top + 5.0), 8.0, cyan, 0.42 * pulse)

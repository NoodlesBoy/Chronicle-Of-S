@tool
extends Node2D

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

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
	SURFACE_ART.plate(self, Rect2(-half_w - 4.0, shaft_top, 8.0, h), Color(0.10, 0.18, 0.22, 0.98))
	SURFACE_ART.plate(self, Rect2(half_w - 4.0, shaft_top, 8.0, h), Color(0.10, 0.18, 0.22, 0.98))
	draw_line(Vector2(-half_w, shaft_top), Vector2(-half_w, shaft_bot), cyan, 2.2)
	draw_line(Vector2(half_w, shaft_top), Vector2(half_w, shaft_bot), cyan, 2.2)

	# 3. Cột từ tính đẩy lên (Mag-Lev Energy Ribbons + Volumetric Shaft Glow)
	VFX_ART.draw_soft_light(self, Vector2(0.0, (shaft_top + shaft_bot) * 0.5), Vector2(shaft_w * 1.45, h * 1.05), cyan, 0.24 * pulse)
	var step: float = 42.0
	var scroll_ofs: float = fmod(_time * 82.0, step)
	for i in range(5):
		var y: float = shaft_bot - float(i) * step - scroll_ofs
		if y > shaft_top + 14.0 and y < shaft_bot - 6.0:
			var y_top := maxf(shaft_top + 8.0, y - 30.0)
			VFX_ART.draw_energy_beam(self, Vector2(0.0, y), Vector2(0.0, y_top), 24.0, cyan, 0.45 * pulse)
			VFX_ART.draw_optical_flare(self, Vector2(0.0, y_top), Vector2(36.0, 12.0), 0.0, Color(0.58, 1.0, 0.90, 1.0), 0.52 * pulse)

	# 4. Trụ đỡ cơ khí hai bên mép sàn
	var beam_col := Color(0.14, 0.22, 0.25, 0.98)
	var rim_col := Color(0.4, 0.95, 0.85, 0.85)
	SURFACE_ART.plate(self, Rect2(-72.0, 0.0, 36.0, 22.0), beam_col)
	SURFACE_ART.plate(self, Rect2(36.0, 0.0, 36.0, 22.0), beam_col)

	# Vạch sơn cảnh báo mép sàn (Hazard stripes)
	for s in range(3):
		var sx_left: float = -68.0 + float(s) * 11.0
		draw_line(Vector2(sx_left, 18.0), Vector2(sx_left + 7.0, 4.0), gold, 2.0)
		var sx_right: float = 40.0 + float(s) * 11.0
		draw_line(Vector2(sx_right, 18.0), Vector2(sx_right + 7.0, 4.0), gold, 2.0)

	# 5. Khung vòm tiếp nhận trên đỉnh (Top Arrival Arch & Optical Sensors)
	SURFACE_ART.plate(self, Rect2(-half_w - 6.0, shaft_top - 6.0, shaft_w + 12.0, 10.0), Color(0.10, 0.18, 0.22, 0.98))
	VFX_ART.draw_optical_flare(self, Vector2(-half_w, shaft_top - 1.0), Vector2(46.0, 16.0), 0.0, cyan, 0.82 * pulse)
	VFX_ART.draw_optical_flare(self, Vector2(half_w, shaft_top - 1.0), Vector2(46.0, 16.0), 0.0, cyan, 0.82 * pulse)
	VFX_ART.draw_soft_light(self, Vector2(0.0, shaft_top - 18.0), Vector2(160.0, 44.0), cyan, 0.20 * pulse)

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

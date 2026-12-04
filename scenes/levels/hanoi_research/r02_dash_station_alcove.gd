@tool
extends Polygon2D

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const GODRAYS_SHADER: Shader = preload("res://scenes/vfx/map1_ultra/shaders/volumetric_godrays.gdshader")

## Vòm Trạm Trang Bị Dash (R02 Tech Alcove) - Tạo vòm công nghệ đẹp mắt bao trọn Trạm Học Kỹ Năng & KCC
var _pulse: float = 0.0
var _redraw_accum: float = 0.0
var _arch_pts := PackedVector2Array()
var _truss_pts := PackedVector2Array()

func _ready() -> void:
	color = Color(0, 0, 0, 0)
	z_index = -4
	var x0: float = 1885.0
	var x1: float = 2125.0
	var y0: float = 960.0
	var w: float = x1 - x0
	var num_pts := 24
	_arch_pts.resize(num_pts + 1)
	_truss_pts.resize(num_pts + 1)
	for i in range(num_pts + 1):
		var t := float(i) / float(num_pts)
		var px := x0 + t * w
		_arch_pts[i] = Vector2(px, (y0 + 28.0) - sin(t * PI) * 28.0)
		_truss_pts[i] = Vector2(px, (y0 + 40.0) - sin(t * PI) * 22.0)
	if not Engine.is_editor_hint():
		_setup_spotlights(x0, y0, w, 180.0)
	queue_redraw()

func _setup_spotlights(x0: float, y0: float, w: float, h: float) -> void:
	var specs := [
		{"name": "R02AlcoveConeCyan", "x": x0 + w * 0.06, "tint": Color(0.32, 0.94, 1.0, 1.0), "slant": 0.06},
		{"name": "R02AlcoveConeGold", "x": x0 + w * 0.46, "tint": Color(1.0, 0.84, 0.42, 1.0), "slant": -0.06},
	]
	for sp in specs:
		if get_node_or_null(str(sp["name"])) != null:
			continue
		var cr := ColorRect.new()
		cr.name = str(sp["name"])
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.position = Vector2(float(sp["x"]), y0 + 26.0)
		cr.size = Vector2(w * 0.48, h - 22.0)
		var mat := ShaderMaterial.new()
		mat.shader = GODRAYS_SHADER
		mat.set_shader_parameter("noise_tex", VFX_ART.noise_multi())
		mat.set_shader_parameter("ray_tint", sp["tint"])
		mat.set_shader_parameter("gain", 0.22)
		mat.set_shader_parameter("slant", float(sp["slant"]))
		mat.set_shader_parameter("speed", 0.05)
		mat.set_shader_parameter("beam_softness", 0.30)
		cr.material = mat
		add_child(cr)

func _process(dt: float) -> void:
	_pulse += dt
	_redraw_accum += dt
	if _redraw_accum >= 0.066:
		_redraw_accum = 0.0
		queue_redraw()

func _draw() -> void:
	var x0: float = 1885.0
	var x1: float = 2125.0
	var y0: float = 960.0
	var y1: float = 1140.0
	var w: float = x1 - x0
	var h: float = y1 - y0

	# 1. Khung vòm mở thoáng đãng - KHÔNG vẽ mảng nền che lấp Background R02

	# 2. Dải mạch phát sáng nhẹ
	var wire_col := Color(0.2, 0.55, 0.72, 0.28)
	for i in range(4):
		var ry: float = y0 + 55.0 + float(i) * 28.0
		draw_line(Vector2(x0 + 16.0, ry), Vector2(x1 - 16.0, ry), wire_col, 1.5)

	# 3. Hai cột vòm chịu lực hai bên (Left & Right Tech Pillars)
	var pillar_col := Color(0.12, 0.18, 0.26, 0.96)
	var trim_col := Color(0.35, 0.85, 1.0, 0.85)
	# Cột trái
	SURFACE_ART.plate(self, Rect2(x0 - 8.0, y0 + 18.0, 20.0, h - 18.0), pillar_col)
	draw_line(Vector2(x0 + 2.0, y0 + 30.0), Vector2(x0 + 2.0, y1 - 10.0), Color(0.35, 0.95, 1.0, 0.9), 2.0)

	# Cột phải
	SURFACE_ART.plate(self, Rect2(x1 - 12.0, y0 + 18.0, 20.0, h - 18.0), pillar_col)
	draw_line(Vector2(x1 - 2.0, y0 + 30.0), Vector2(x1 - 2.0, y1 - 10.0), Color(0.35, 0.95, 1.0, 0.9), 2.0)

	# 4. Mái Vòm Thép Công Nghệ (Arched Canopy Roof — cached polyline)
	if not _arch_pts.is_empty():
		draw_polyline(_arch_pts, Color(0.35, 0.92, 1.0, 0.95), 3.5)
	if not _truss_pts.is_empty():
		draw_polyline(_truss_pts, Color(0.18, 0.32, 0.44, 0.85), 2.0)

	# Đèn xưởng chiếu sáng thể tích (Optical Flares + Soft Light Pools)
	var glow_alpha := 0.62 + 0.22 * sin(_pulse * 3.5)
	var left_lamp := Vector2(x0 + w * 0.30, y0 + 34.0)
	var right_lamp := Vector2(x0 + w * 0.70, y0 + 34.0)
	VFX_ART.draw_soft_light(self, left_lamp + Vector2(0.0, 28.0), Vector2(115.0, 110.0), Color(0.35, 0.95, 1.0, 1.0), 0.22 * glow_alpha)
	VFX_ART.draw_optical_flare(self, left_lamp, Vector2(78.0, 20.0), 0.0, Color(0.45, 0.98, 1.0, 1.0), 0.76 * glow_alpha)
	VFX_ART.draw_soft_light(self, right_lamp + Vector2(0.0, 28.0), Vector2(115.0, 110.0), Color(0.98, 0.85, 0.45, 1.0), 0.22 * glow_alpha)
	VFX_ART.draw_optical_flare(self, right_lamp, Vector2(78.0, 20.0), 0.0, Color(1.0, 0.88, 0.50, 1.0), 0.76 * glow_alpha)

	# 5. Biển hiệu trạm trên vòm
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			Vector2(x0, y0 + 20.0),
			"TRẠM LƯU DỮ LIỆU",
			HORIZONTAL_ALIGNMENT_CENTER,
			w,
			13,
			Color(0.4, 0.95, 1.0, 0.95)
		)

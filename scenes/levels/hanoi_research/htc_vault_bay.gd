@tool
extends Polygon2D

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const GODRAYS_SHADER: Shader = preload("res://scenes/vfx/map1_ultra/shaders/volumetric_godrays.gdshader")

## Vòm Buồng Chứa Dữ Liệu HTC (Server Vault Bay) - Thay thế cho ô vuông đỏ cũ
var _pulse: float = 0.0
var _beacon_mats: Array[ShaderMaterial] = []

func _ready() -> void:
	color = Color(0, 0, 0, 0) # Ẩn mảng màu đặc đỏ cũ
	z_index = -5
	if not Engine.is_editor_hint():
		_setup_alert_cones()
	queue_redraw()

func _setup_alert_cones() -> void:
	if not _beacon_mats.is_empty():
		return
	var x0: float = 2720.0
	var x1: float = 3500.0
	var y0: float = -210.0
	var y1: float = 220.0
	if polygon.size() >= 4:
		x0 = polygon[0].x
		x1 = polygon[0].x
		y0 = polygon[0].y
		y1 = polygon[0].y
		for pt in polygon:
			x0 = minf(x0, pt.x)
			x1 = maxf(x1, pt.x)
			y0 = minf(y0, pt.y)
			y1 = maxf(y1, pt.y)
	var w: float = x1 - x0
	var h: float = y1 - y0
	var xs := [x0 + 110.0, x0 + w * 0.5, x1 - 110.0]
	for i in range(xs.size()):
		var cr := ColorRect.new()
		cr.name = "HTCVaultAlertCone_%d" % i
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.position = Vector2(float(xs[i]) - 85.0, y0 + 20.0)
		cr.size = Vector2(170.0, minf(260.0, h * 0.65))
		var mat := ShaderMaterial.new()
		mat.shader = GODRAYS_SHADER
		mat.set_shader_parameter("noise_tex", VFX_ART.noise_multi())
		mat.set_shader_parameter("ray_tint", Color(1.0, 0.24, 0.34, 1.0))
		mat.set_shader_parameter("gain", 0.18)
		mat.set_shader_parameter("slant", -0.08 if i == 0 else (0.08 if i == 2 else 0.0))
		mat.set_shader_parameter("speed", 0.09)
		mat.set_shader_parameter("beam_softness", 0.32)
		cr.material = mat
		add_child(cr)
		_beacon_mats.append(mat)

func _process(dt: float) -> void:
	_pulse += dt
	var blink := 0.45 + 0.55 * sin(_pulse * 4.2)
	for mat in _beacon_mats:
		if mat != null:
			mat.set_shader_parameter("gain", 0.10 + 0.14 * blink)
	queue_redraw()

func _draw() -> void:
	var x0: float = 2720.0
	var x1: float = 3500.0
	var y0: float = -210.0
	var y1: float = 220.0
	if polygon.size() >= 4:
		x0 = polygon[0].x
		x1 = polygon[0].x
		y0 = polygon[0].y
		y1 = polygon[0].y
		for pt in polygon:
			x0 = minf(x0, pt.x)
			x1 = maxf(x1, pt.x)
			y0 = minf(y0, pt.y)
			y1 = maxf(y1, pt.y)
	var w: float = x1 - x0
	var h: float = y1 - y0

	# 1. Khung vòm mở thoáng đãng - KHÔNG vẽ mảng nền che lấp Background máy chủ R03

	# 2. Hai cột vòm chịu lực cảnh báo (Reinforced Vault Blast Columns)
	var col_w: float = 26.0
	var pillar_col := Color(0.12, 0.10, 0.18, 0.96)
	var alert_col := Color(1.0, 0.32, 0.38, 0.90)

	# Cột trái
	draw_rect(Rect2(x0 - 8.0, y0, col_w, h), pillar_col, true)
	draw_rect(Rect2(x0 - 8.0, y0, col_w, h), alert_col, false, 2.0)
	# Vạch cảnh báo an ninh trên cột
	for i in range(8):
		var sy: float = y0 + 35.0 + float(i) * 45.0
		draw_line(Vector2(x0 - 6.0, sy), Vector2(x0 + 16.0, sy + 14.0), Color(1.0, 0.35, 0.35, 0.45), 2.0)

	# Cột phải
	draw_rect(Rect2(x1 - 18.0, y0, col_w, h), pillar_col, true)
	draw_rect(Rect2(x1 - 18.0, y0, col_w, h), alert_col, false, 2.0)
	for i in range(8):
		var sy: float = y0 + 35.0 + float(i) * 45.0
		draw_line(Vector2(x1 - 16.0, sy), Vector2(x1 + 6.0, sy + 14.0), Color(1.0, 0.35, 0.35, 0.45), 2.0)

	# 3. Giàn dầm thép trần (Top Ceiling Girder Truss)
	draw_rect(Rect2(x0, y0, w, 28.0), Color(0.10, 0.08, 0.16, 0.95), true)
	draw_line(Vector2(x0, y0 + 28.0), Vector2(x1, y0 + 28.0), alert_col, 2.5)

	# Đèn chớp cảnh báo Mini-Boss trên giàn trần (Optical Flares + Soft Pools)
	var blink := 0.45 + 0.55 * sin(_pulse * 4.2)
	var alert_flare := Color(1.0, 0.26, 0.36, 1.0)
	for lx in [x0 + 110.0, x0 + w * 0.5, x1 - 110.0]:
		var lp := Vector2(lx, y0 + 14.0)
		VFX_ART.draw_soft_light(self, lp + Vector2(0.0, 22.0), Vector2(110.0, 88.0), alert_flare, 0.26 * blink)
		VFX_ART.draw_optical_flare(self, lp, Vector2(88.0, 22.0), 0.0, alert_flare, 0.84 * blink)
		draw_circle(lp, 3.2, Color(1.0, 0.92, 0.92, blink))

	# 4. Viền giới hạn đấu trường phát sáng năng lượng (Sleek Arena Boundary Ribbon)
	VFX_ART.draw_energy_beam(self, Vector2(x0 + 22.0, y1), Vector2(x1 - 22.0, y1), 10.0, alert_flare, 0.52 + 0.20 * blink)

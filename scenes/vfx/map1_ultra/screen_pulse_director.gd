extends CanvasLayer
## Zero-idle-cost screen-space shockwave & contrast-pop layer driven by baked 512x512 multi-noise.

const SHOCKWAVE_SHADER := preload("res://scenes/vfx/map1_ultra/shaders/chromatic_shockwave.gdshader")
const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

var _rect: ColorRect
var _mat: ShaderMaterial
var _wave_active := false
var _wave_world_pos := Vector2.ZERO
var _wave_age := 0.0
var _wave_duration := 0.55
var _wave_max_radius := 1.25
var _wave_thickness := 0.095
var _wave_warp := 0.020
var _wave_chroma := 0.009
var _wave_glow := 0.55
var _wave_tint := Color(0.52, 0.94, 1.0, 1.0)

var _contrast_pop_left := 0.0
var _contrast_pop_duration := 0.18
var _contrast_world_pos := Vector2.ZERO
var _contrast_gain := 1.0


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rect = ColorRect.new()
	_rect.name = "Map1ScreenPulseRect"
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHOCKWAVE_SHADER
	_mat.set_shader_parameter("noise_tex", ART.noise_multi())
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)


func clear_all() -> void:
	_wave_active = false
	_contrast_pop_left = 0.0
	if is_instance_valid(_rect):
		_rect.visible = false


func trigger_wave(world_pos: Vector2, duration: float, max_radius: float, warp: float, chroma: float, glow: float, tint: Color) -> void:
	_wave_active = true
	_wave_world_pos = world_pos
	_wave_age = 0.0
	_wave_duration = maxf(0.08, duration)
	_wave_max_radius = max_radius
	_wave_thickness = clampf(max_radius * 0.042, 0.024, 0.052)
	_wave_warp = warp
	_wave_chroma = chroma
	_wave_glow = glow
	_wave_tint = tint
	if is_instance_valid(_rect):
		_rect.visible = true


func trigger_contrast_pop(world_pos: Vector2, duration: float, gain: float) -> void:
	if gain <= 0.01:
		return
	_contrast_world_pos = world_pos
	_contrast_pop_duration = maxf(0.08, duration)
	_contrast_pop_left = _contrast_pop_duration
	_contrast_gain = gain
	if is_instance_valid(_rect):
		_rect.visible = true


func is_effect_running() -> bool:
	return _wave_active or _contrast_pop_left > 0.0


func _world_to_screen_uv(world_pos: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(0.5, 0.5)
	var vp_size := vp.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return Vector2(0.5, 0.5)
	var screen_pt := vp.get_canvas_transform() * world_pos
	return Vector2(
		clampf(screen_pt.x / vp_size.x, 0.0, 1.0),
		clampf(screen_pt.y / vp_size.y, 0.0, 1.0)
	)


func _process(dt: float) -> void:
	if not is_instance_valid(_rect) or not is_instance_valid(_mat):
		return
	if not is_effect_running():
		if _rect.visible:
			_rect.visible = false
		return

	var vp := get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	_mat.set_shader_parameter("aspect", vp_size.x / maxf(1.0, vp_size.y))

	var center_uv := Vector2(0.5, 0.5)
	if _wave_active:
		_wave_age += dt
		var t := clampf(_wave_age / _wave_duration, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 2.35)
		var fade := 1.0 - smoothstep(0.42, 1.0, t)
		center_uv = _world_to_screen_uv(_wave_world_pos)
		_mat.set_shader_parameter("radius", eased * _wave_max_radius)
		_mat.set_shader_parameter("thickness", _wave_thickness * (0.75 + 0.45 * eased))
		_mat.set_shader_parameter("warp_strength", _wave_warp * fade)
		_mat.set_shader_parameter("chroma_split", _wave_chroma * fade)
		_mat.set_shader_parameter("ring_glow", _wave_glow * fade)
		_mat.set_shader_parameter("ring_tint", _wave_tint)
		if t >= 1.0:
			_wave_active = false
	else:
		_mat.set_shader_parameter("radius", 0.0)
		_mat.set_shader_parameter("warp_strength", 0.0)
		_mat.set_shader_parameter("chroma_split", 0.0)
		_mat.set_shader_parameter("ring_glow", 0.0)

	if _contrast_pop_left > 0.0:
		_contrast_pop_left = maxf(0.0, _contrast_pop_left - dt)
		var ct := _contrast_pop_left / _contrast_pop_duration
		if not _wave_active:
			center_uv = _world_to_screen_uv(_contrast_world_pos)
		_mat.set_shader_parameter("contrast_dim", clampf(ct * 0.82 * _contrast_gain, 0.0, 0.88))
	else:
		_mat.set_shader_parameter("contrast_dim", 0.0)

	_mat.set_shader_parameter("center_uv", center_uv)
	_rect.visible = is_effect_running()

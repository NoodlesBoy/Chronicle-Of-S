extends MeshInstance2D
## One pooled, world-anchored stroke. All light is drawn in one additive pass.

const SLASH_SHADER := preload("res://scenes/combat/nail/horizontal_slash.gdshader")
const CLEAN_SHADER := preload("res://scenes/combat/nail/clean_crescent.gdshader")
const CORE_A := preload("res://assets/vfx/sam/sam_slash_user_option_b_v1.png")
const CORE_B := preload("res://assets/vfx/sam/sam_slash_user_option_b_v1.png")
const TORN_CORE := preload("res://assets/vfx/sam/sam_slash_user_torn_v1.png")
var _style: Resource = preload("res://assets/vfx/sam/hollow_knight_style.tres")

var live := false
var variant_name := "standard"
var age := 0.0
var sweep_duration := 0.16
var lifetime := 0.26
var _arc_lifetime := 0.26
var _anchored := false
var _shader_material: ShaderMaterial

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	top_level = true
	var quad := QuadMesh.new()
	quad.size = Vector2(800.0, 360.0)
	mesh = quad
	_shader_material = ShaderMaterial.new()
	_shader_material.shader = SLASH_SHADER
	_shader_material.set_shader_parameter("brush_flipbook", CORE_A)
	material = _shader_material
	visible = false

func begin(origin: Vector2, direction: Vector2, alternate: bool, style: String, swing_time: float, delay: float, torn: bool = false) -> void:
	var use_clean: bool = style == "CLEAN_FIRST" and _style.clean_first_enabled
	use_clean = use_clean or (_style.clean_combo_enabled and style in ["SECOND", "THIRD", "CHARGED", "COUNTER", "AIR"])
	_shader_material.shader = CLEAN_SHADER if use_clean else SLASH_SHADER
	global_position = origin
	global_rotation = direction.angle()
	scale = Vector2.ONE
	var edge: Color = _style.crescent_tint
	match style:
		"THIRD":
			scale = Vector2.ONE if use_clean else Vector2(1.12, 1.12)
			edge = Color(0.68, 0.88, 1.0)
		"CHARGED":
			scale = Vector2.ONE if use_clean else Vector2(1.45, 1.02)
			edge = Color(0.40, 0.88, 1.0)
		"COUNTER":
			scale = Vector2.ONE if use_clean else Vector2(1.35, 1.12)
			edge = Color(1.0, 0.35, 0.40)
	# Mirror horizontally without reversing the sweep's vertical handedness.
	if direction.x < 0.0:
		scale.y *= -1.0
	sweep_duration = maxf(swing_time, 0.08)
	_arc_lifetime = sweep_duration + _style.afterglow
	lifetime = _arc_lifetime
	variant_name = ("clean_first" if style == "CLEAN_FIRST" else "clean_" + style.to_lower()) if use_clean else ("torn" if torn else "standard")
	age = -maxf(delay, 0.0)
	_anchored = false
	live = true
	visible = age >= 0.0
	_shader_material.set_shader_parameter("edge_color", edge)
	if use_clean:
		var dimensions: Vector2 = _style.clean_size
		match style:
			"SECOND": dimensions = _style.second_size
			"THIRD": dimensions = _style.third_size
			"CHARGED": dimensions = _style.charged_size
			"COUNTER": dimensions = _style.counter_size
			"AIR": dimensions = _style.air_size
		var heavy: bool = style in ["THIRD", "CHARGED", "COUNTER"]
		_shader_material.set_shader_parameter("core_size", dimensions)
		_shader_material.set_shader_parameter("hand_offset", _style.clean_offset)
		_shader_material.set_shader_parameter("belly", _style.heavy_belly if heavy else _style.clean_belly)
		_shader_material.set_shader_parameter("halo_gain", _style.heavy_glow if heavy else _style.clean_glow)
		_shader_material.set_shader_parameter("halo_width", _style.clean_glow_width)
		_shader_material.set_shader_parameter("draw_end", _style.clean_draw_end)
		_shader_material.set_shader_parameter("erase_start", _style.clean_erase_start)
		_shader_material.set_shader_parameter("erase_end", _style.clean_erase_end)
	else:
		_shader_material.set_shader_parameter("core_size", _style.crescent_size)
		_shader_material.set_shader_parameter("brush_body", _style.brush_body)
		_shader_material.set_shader_parameter("draw_end", _style.draw_end)
		_shader_material.set_shader_parameter("erase_start", _style.erase_start)
		_shader_material.set_shader_parameter("erase_end", _style.erase_end)
		_shader_material.set_shader_parameter("brush_flipbook", TORN_CORE if torn else (CORE_B if alternate else CORE_A))
	_shader_material.set_shader_parameter("swing_sign", -1.0 if alternate else 1.0)
	_shader_material.set_shader_parameter("progress", 0.0)

func advance(dt: float, origin: Vector2) -> void:
	if not live:
		return
	age += dt
	# Follow the hand during anticipation; let the released light hang in space.
	if not _anchored:
		global_position = origin
		_anchored = age >= 0.0
	if age >= lifetime:
		cancel()
		return
	visible = age >= 0.0
	if visible:
		_shader_material.set_shader_parameter("progress", age / _arc_lifetime)

func cancel() -> void:
	live = false
	visible = false

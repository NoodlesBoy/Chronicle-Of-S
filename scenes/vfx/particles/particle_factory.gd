extends RefCounted
## Native GPU particle presets with generated particle textures.

static var _texture: GradientTexture2D
static var _wisp_quad: GradientTexture2D
static var _glint: ImageTexture
static var _mat_add: CanvasItemMaterial
static var _mat_mix: CanvasItemMaterial
static var _mat_wisp_dust: ShaderMaterial
static var _mat_wisp_smoke: ShaderMaterial
static var _pm_motes_default: ParticleProcessMaterial
static var _pm_sparkle: ParticleProcessMaterial
static var _pm_smoke: ParticleProcessMaterial
static var _pm_dust_right: ParticleProcessMaterial
static var _pm_dust_left: ParticleProcessMaterial
static var _pm_dash: ParticleProcessMaterial
static var _pm_air_jump: ParticleProcessMaterial
static var _pm_landing_sparks: ParticleProcessMaterial
const WISP := preload("res://scenes/vfx/particles/soft_wisp.gdshader")
const WORLD_PROFILE := preload("res://assets/vfx/world/polished_world.tres")

static func glint_texture() -> ImageTexture:
	if _glint == null:
		var bytes := PackedByteArray()
		bytes.resize(32 * 64 * 4)
		bytes.fill(255)
		for y in range(32):
			var py := (float(y) + 0.5) / 32.0 - 1.0
			var taper := pow(maxf(1.0 - absf(py), 0.0), 0.7)
			var inv_denom := 1.0 / maxf(taper * 0.13, 0.02)
			var my := 63 - y
			for x in range(16):
				var px := (float(x) + 0.5) / 16.0 - 1.0
				var rx := px * inv_denom
				var core := exp(-(rx * rx))
				var halo := exp(-absf(px) * 5.0) * 0.12
				var a8 := clampi(int(roundf((core + halo) * taper * 255.0)), 0, 255)
				var mx := 31 - x
				bytes[(y * 32 + x) * 4 + 3] = a8
				bytes[(y * 32 + mx) * 4 + 3] = a8
				bytes[(my * 32 + x) * 4 + 3] = a8
				bytes[(my * 32 + mx) * 4 + 3] = a8
		var image := Image.create_from_data(32, 64, false, Image.FORMAT_RGBA8, bytes)
		_glint = ImageTexture.create_from_image(image)
	return _glint

static func _wisp_material(dust: bool) -> ShaderMaterial:
	if dust:
		if _mat_wisp_dust == null:
			_mat_wisp_dust = ShaderMaterial.new()
			_mat_wisp_dust.shader = WISP
			_mat_wisp_dust.set_shader_parameter("ground_dust", true)
		return _mat_wisp_dust
	else:
		if _mat_wisp_smoke == null:
			_mat_wisp_smoke = ShaderMaterial.new()
			_mat_wisp_smoke.shader = WISP
			_mat_wisp_smoke.set_shader_parameter("ground_dust", false)
		return _mat_wisp_smoke

static func _canvas_material(additive: bool) -> CanvasItemMaterial:
	if additive:
		if _mat_add == null:
			_mat_add = CanvasItemMaterial.new()
			_mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			_mat_add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		return _mat_add
	else:
		if _mat_mix == null:
			_mat_mix = CanvasItemMaterial.new()
			_mat_mix.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
			_mat_mix.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		return _mat_mix

static func soft_texture() -> GradientTexture2D:
	if _texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.8), Color(1,1,1,0.22), Color(1,1,1,0)])
		_texture = GradientTexture2D.new()
		_texture.width = 32
		_texture.height = 32
		_texture.fill = GradientTexture2D.FILL_RADIAL
		_texture.fill_from = Vector2(0.5, 0.5)
		_texture.fill_to = Vector2(1.0, 0.5)
		_texture.gradient = gradient
	return _texture

static func _curve(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	curve.max_value = 4.0
	for point in points:
		curve.add_point(point)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture

static func wisp_texture() -> GradientTexture2D:
	if _wisp_quad == null:
		_wisp_quad = soft_texture().duplicate()
		_wisp_quad.width = 64
		_wisp_quad.height = 64
	return _wisp_quad

static func _build_process_material(tint: Color) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	pm.gravity = Vector3.ZERO
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 35.0
	pm.initial_velocity_min = 8.0
	pm.initial_velocity_max = 16.0
	pm.scale_min = 0.12
	pm.scale_max = 0.22
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.60, 1.0])
	gradient.colors = PackedColorArray([Color(tint, 0), tint, Color(tint, tint.a * 0.65), Color(tint, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	pm.color_ramp = ramp
	return pm

static func _base_node(label: String, count: int, life: float, additive: bool, burst: bool) -> GPUParticles2D:
	var fx := GPUParticles2D.new()
	fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	fx.name = label
	fx.emitting = false
	fx.amount = count
	fx.lifetime = life
	fx.one_shot = burst
	fx.explosiveness = 1.0 if burst else 0.0
	fx.local_coords = false
	fx.texture = soft_texture()
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fx.visibility_rect = Rect2(-500, -400, 1000, 800)
	fx.material = _canvas_material(additive)
	return fx

static func _base(label: String, count: int, life: float, tint: Color, additive: bool, burst: bool) -> GPUParticles2D:
	var fx := _base_node(label, count, life, additive, burst)
	fx.process_material = _build_process_material(tint)
	return fx

static func ambient_motes(area := Vector2(1100, 650)) -> GPUParticles2D:
	var fx := _base_node("AmbientMotes", 24, 5.0, true, false)
	if area == Vector2(1100, 650):
		if _pm_motes_default == null:
			var pm := _build_process_material(Color(0.46, 0.76, 1.0, 0.90))
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(area.x * 0.5, area.y * 0.5, 0)
			pm.initial_velocity_min = 3.0
			pm.initial_velocity_max = 9.0
			pm.scale_min = 0.16
			pm.scale_max = 0.32
			_pm_motes_default = pm
		fx.process_material = _pm_motes_default
	else:
		var pm := _build_process_material(Color(0.46, 0.76, 1.0, 0.90))
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(area.x * 0.5, area.y * 0.5, 0)
		pm.initial_velocity_min = 3.0
		pm.initial_velocity_max = 9.0
		pm.scale_min = 0.16
		pm.scale_max = 0.32
		fx.process_material = pm
	fx.visibility_rect = Rect2(-area * 0.5 - Vector2(100,200), area + Vector2(200,400))
	fx.preprocess = 0.0 if OS.has_feature("web") else 5.0
	return fx

static func interact_sparkle() -> GPUParticles2D:
	var fx := _base_node("InteractSparkle", 12, 0.85, true, true)
	fx.explosiveness = 0.9
	fx.texture = glint_texture()
	if _pm_sparkle == null:
		var pm := _build_process_material(Color(1,0.85,0.45,0.85))
		pm.particle_flag_align_y = true
		pm.spread = 22.0
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(12,3,0)
		pm.initial_velocity_min = 38.0
		pm.initial_velocity_max = 88.0
		pm.damping_min = 45.0
		pm.damping_max = 80.0
		pm.scale_min = 0.08
		pm.scale_max = 0.18
		pm.gravity = Vector3(0,-8,0)
		_pm_sparkle = pm
	fx.process_material = _pm_sparkle
	return fx

static func smoke_puff() -> GPUParticles2D:
	var world_style: Resource = WORLD_PROFILE
	var fx := _base_node("SmokePuff", 8, 1.15, false, true)
	fx.material = _wisp_material(false)
	fx.texture = wisp_texture()
	fx.self_modulate = Color(world_style.smoke_tint, world_style.smoke_tint.a * world_style.smoke_gain)
	if _pm_smoke == null:
		var pm := _build_process_material(Color(1,1,1,0.85))
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 8.0
		pm.scale_min = 0.65
		pm.scale_max = 1.10
		pm.scale_3d_min = Vector3(2.0,1.0,1)
		pm.scale_3d_max = Vector3(2.8,1.4,1)
		pm.angle_min = -20.0
		pm.angle_max = 20.0
		pm.initial_velocity_min = 5.0
		pm.initial_velocity_max = 12.0
		pm.scale_curve = _curve([Vector2(0,0.7), Vector2(1,2.0)])
		_pm_smoke = pm
	fx.process_material = _pm_smoke
	return fx

static func dust_burst() -> GPUParticles2D:
	var fx := _dust_side(1.0)
	fx.name = "DustBurst"
	var left := _dust_side(-1.0)
	left.name = "LeftWisp"
	fx.add_child(left)
	return fx

static func run_dust() -> GPUParticles2D:
	var fx := _base_node("RunFootDust",2,0.32,false,true)
	fx.texture = wisp_texture()
	fx.material = _wisp_material(true)
	var pm := _build_process_material(Color(1,1,1,0.8))
	pm.direction = Vector3(-1,-0.15,0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.0,0.5,0)
	pm.emission_shape_offset = Vector3(0,-3.0,0)
	pm.spread = 12.0
	pm.initial_velocity_min = 25.0; pm.initial_velocity_max = 45.0
	pm.damping_min = 65.0; pm.damping_max = 95.0
	pm.gravity = Vector3(0,18,0)
	pm.scale_min = 0.28; pm.scale_max = 0.38
	pm.scale_3d_min = Vector3(1.5,0.45,1); pm.scale_3d_max = Vector3(2.1,0.6,1)
	pm.scale_curve = _curve([Vector2(0,0.55),Vector2(0.5,1.0),Vector2(1,1.3)])
	fx.process_material = pm
	return fx

static func _dust_side(side: float) -> GPUParticles2D:
	var world_style: Resource = WORLD_PROFILE
	var fx := _base_node("DustWisp", 5, 0.46, false, true)
	fx.material = _wisp_material(true)
	fx.texture = wisp_texture()
	fx.self_modulate = world_style.dust_tint
	if side > 0.0:
		if _pm_dust_right == null:
			_pm_dust_right = _build_dust_pm(1.0)
		fx.process_material = _pm_dust_right
	else:
		if _pm_dust_left == null:
			_pm_dust_left = _build_dust_pm(-1.0)
		fx.process_material = _pm_dust_left
	return fx

static func _build_dust_pm(side: float) -> ParticleProcessMaterial:
	var pm := _build_process_material(Color(1,1,1,0.85))
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4,1,0)
	pm.direction = Vector3(side,-0.12,0)
	pm.spread = 9.0
	pm.initial_velocity_min = 70.0 if side > 0.0 else 85.0
	pm.initial_velocity_max = 140.0 if side > 0.0 else 160.0
	pm.damping_min = 120.0
	pm.damping_max = 180.0
	pm.gravity = Vector3(0,35,0)
	pm.scale_min = 0.40
	pm.scale_max = 0.70
	pm.scale_3d_min = Vector3(2.2,0.55,1)
	pm.scale_3d_max = Vector3(3.2,0.8,1)
	pm.scale_curve = _curve([Vector2(0,0.45),Vector2(0.35,1.1),Vector2(1,1.5)])
	return pm

static func dash_trail() -> GPUParticles2D:
	var fx := _base_node("DashTrail", 16, 0.20, true, false)
	if _pm_dash == null:
		var pm := _build_process_material(Color(0.55,0.95,1,0.75))
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(4,13,0)
		pm.initial_velocity_min = 0.0
		pm.initial_velocity_max = 8.0
		pm.angle_min = 90.0
		pm.angle_max = 90.0
		pm.scale_3d_min = Vector3(0.35,1.8,1)
		pm.scale_3d_max = Vector3(0.50,2.7,1)
		pm.scale_min = 0.12
		pm.scale_max = 0.27
		pm.scale_curve = _curve([Vector2(0,1),Vector2(1,0.15)])
		_pm_dash = pm
	fx.texture = glint_texture()
	fx.process_material = _pm_dash
	return fx

static func _ensure_landing_sparks_material() -> ParticleProcessMaterial:
	if _pm_landing_sparks == null:
		var pm := _build_process_material(Color(0.51, 0.90, 1.0, 0.95))
		pm.direction = Vector3.RIGHT
		pm.spread = 14.0
		pm.gravity = Vector3(0.0, 105.0, 0.0)
		pm.particle_flag_align_y = true
		pm.initial_velocity_min = 148.0
		pm.initial_velocity_max = 265.0
		pm.lifetime_randomness = 0.30
		pm.scale_min = 0.19
		pm.scale_max = 0.30
		pm.scale_curve = _curve([Vector2(0.0, 1.0), Vector2(1.0, 0.24)])
		_pm_landing_sparks = pm
	return _pm_landing_sparks

static func warmup_movement_resources() -> void:
	soft_texture()
	wisp_texture()
	glint_texture()
	_ensure_landing_sparks_material()

static func landing_sparks() -> GPUParticles2D:
	var fx := _base_node("LandingSparks", 3, 0.18, true, true)
	fx.explosiveness = 0.88
	fx.texture = glint_texture()
	fx.process_material = _ensure_landing_sparks_material()
	return fx

static func air_jump_exhaust() -> GPUParticles2D:
	var fx := _base_node("AirJumpExhaust", 8, 0.27, true, true)
	fx.explosiveness = 0.78
	if _pm_air_jump == null:
		var pm := _build_process_material(Color(0.64, 0.93, 1.0, 0.95))
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 29.0
		pm.gravity = Vector3(0.0, 120.0, 0.0)
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(12.0, 3.0, 0.0)
		pm.particle_flag_align_y = true
		pm.initial_velocity_min = 120.0
		pm.initial_velocity_max = 235.0
		pm.lifetime_randomness = 0.23
		pm.scale_min = 0.105
		pm.scale_max = 0.18
		pm.scale_curve = _curve([Vector2(0.0, 1.0), Vector2(1.0, 0.22)])
		_pm_air_jump = pm
	fx.process_material = _pm_air_jump
	return fx

static func spawn(parent: Node, fx: GPUParticles2D, world_position: Vector2) -> GPUParticles2D:
	parent.add_child(fx)
	fx.global_position = world_position
	if fx.one_shot:
		fx.add_to_group("world_vfx_transients")
		fx.finished.connect(fx.queue_free)
		fx.restart()
		for child in fx.get_children():
			if child is GPUParticles2D:
				child.restart()
	else:
		fx.emitting = true
	return fx

extends MeshInstance2D
## One pooled, world-anchored studio VFX slash rig:
## - Self (BLEND_MODE_ADD): painted + noise-eroded HDR core & plasma/steel glow (`clean_crescent.gdshader`)
## - BackingMesh (BLEND_MODE_MIX): saturated crimson-steel / cobalt-indigo ink smear (`slash_backing.gdshader`)
## - LightSpill (BLEND_MODE_ADD): soft atmospheric light cookie around the strike
## - ApexFlare (BLEND_MODE_ADD): razor anime katana / forged-metal glint at release peak
## - SwingSparks (GPUParticles2D): velocity-aligned directional spark & plasma ember spray

const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const SLASH_SHADER := preload("res://scenes/combat/nail/horizontal_slash.gdshader")
const CLEAN_SHADER := preload("res://scenes/combat/nail/clean_crescent.gdshader")
const BACKING_SHADER := preload("res://scenes/combat/nail/slash_backing.gdshader")
const CORE_A := preload("res://assets/vfx/sam/sam_slash_user_option_b_v1.png")
const CORE_B := preload("res://assets/vfx/sam/sam_slash_user_option_b_v1.png")
const TORN_CORE := preload("res://assets/vfx/sam/sam_slash_user_torn_v1.png")

const PATH_CROWBAR_SLASH := "res://assets/vfx/sam/sam_crowbar_slash_512.png"
const PATH_CROWBAR_HEAVY := "res://assets/vfx/sam/sam_crowbar_heavy_512.png"
const PATH_SWORD_SLASH := "res://assets/vfx/sam/sam_sword_slash_512.png"
const PATH_SWORD_FINISHER := "res://assets/vfx/sam/sam_sword_finisher_512.png"
const PATH_SWORD_PIERCE := "res://assets/vfx/sam/sam_sword_pierce_512x256.png"
const PATH_BRUSH_MAP := "res://assets/vfx/sam/sam_slash_brush_map_512.png"
const PATH_SPARK_STREAK := "res://assets/vfx/sam/sam_slash_spark_streak_128.png"
const PATH_KATANA_GLINT := "res://assets/vfx/sam/sam_katana_glint_256.png"

var _style: Resource = preload("res://assets/vfx/sam/hollow_knight_style.tres")

var _spark_scale_curve: CurveTexture
var _ramp_pierce: GradientTexture1D
var _ramp_crowbar: GradientTexture1D
var _ramp_sword: GradientTexture1D
var _ramp_default: GradientTexture1D

var live := false
var variant_name := "standard"
var age := 0.0
var sweep_duration := 0.16
var lifetime := 0.26
var _arc_lifetime := 0.26
var _anchored := false
var _use_clean := true
var _attack_mode := 0
var _weapon := 0
var _style_tag := "CLEAN_FIRST"
var _swing_sign := 1.0
var _sparks_fired := false

var _shader_material: ShaderMaterial
var _backing_mesh: MeshInstance2D
var _backing_mat: ShaderMaterial
var _light_spill: Sprite2D
var _apex_flare: Sprite2D
var _sparks: GPUParticles2D
var _sparks_mat: ParticleProcessMaterial

var _flare_base_pos := Vector2.ZERO
var _flare_base_scale := Vector2.ONE
var _flare_base_rot := 0.0
var _flare_tint := Color.WHITE
var _flare_gain := 0.0
var _spill_base_pos := Vector2.ZERO
var _spill_base_scale := Vector2.ONE
var _spill_tint := Color.WHITE
var _spill_gain := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	z_as_relative = false
	z_index = 14

	var quad := QuadMesh.new()
	quad.size = Vector2(820.0, 480.0)
	mesh = quad

	_shader_material = ShaderMaterial.new()
	_shader_material.shader = SLASH_SHADER
	_shader_material.set_shader_parameter("brush_flipbook", CORE_A)
	material = _shader_material

	# Paired saturated ink / kinetic smear under-layer (BLEND_MODE_MIX)
	_backing_mesh = MeshInstance2D.new()
	_backing_mesh.name = "BackingMesh"
	_backing_mesh.mesh = quad
	_backing_mesh.z_as_relative = false
	_backing_mesh.z_index = 13
	_backing_mat = ShaderMaterial.new()
	_backing_mat.shader = BACKING_SHADER
	_backing_mesh.material = _backing_mat
	_backing_mesh.visible = false
	add_child(_backing_mesh)

	# Soft atmospheric light cookie
	_light_spill = Sprite2D.new()
	_light_spill.name = "LightSpill"
	_light_spill.z_as_relative = false
	_light_spill.z_index = 12
	_light_spill.material = ART.additive_material()
	_light_spill.texture = ART.kenney_light_soft()
	_light_spill.visible = false
	add_child(_light_spill)

	# Razor anime katana / forged-metal release flare
	_apex_flare = Sprite2D.new()
	_apex_flare.name = "ApexFlare"
	_apex_flare.z_as_relative = false
	_apex_flare.z_index = 15
	_apex_flare.material = ART.additive_material()
	_apex_flare.texture = ART.tex(PATH_KATANA_GLINT)
	_apex_flare.visible = false
	add_child(_apex_flare)

	# Directional velocity-aligned sparks / plasma embers
	_sparks = GPUParticles2D.new()
	_sparks.name = "SwingSparks"
	_sparks.z_as_relative = false
	_sparks.z_index = 15
	_sparks.local_coords = true
	_sparks.one_shot = true
	_sparks.explosiveness = 0.88
	_sparks.emitting = false
	_sparks.visible = false
	_sparks.amount = 14
	_sparks.lifetime = 0.24
	_sparks.texture = ART.tex(PATH_SPARK_STREAK)
	_sparks.material = ART.additive_material()
	_sparks.visibility_rect = Rect2(-220.0, -220.0, 560.0, 440.0)
	_sparks_mat = ParticleProcessMaterial.new()
	_sparks_mat.particle_flag_disable_z = true
	_sparks_mat.particle_flag_align_y = true
	_sparks_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	if _spark_scale_curve == null:
		_spark_scale_curve = ART.build_scale_curve([Vector2(0.0, 1.25), Vector2(0.45, 0.85), Vector2(1.0, 0.08)])
	_sparks_mat.scale_curve = _spark_scale_curve
	_ramp_crowbar = ART.build_color_ramp(
		PackedColorArray([Color(1.0, 0.98, 0.88, 1.0), Color(1.0, 0.62, 0.18, 0.95), Color(0.88, 0.16, 0.14, 0.0)]),
		PackedFloat32Array([0.0, 0.38, 1.0])
	)
	_ramp_sword = ART.build_color_ramp(
		PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(0.14, 0.95, 1.0, 0.95), Color(0.18, 0.38, 1.0, 0.0)]),
		PackedFloat32Array([0.0, 0.36, 1.0])
	)
	_ramp_pierce = ART.build_color_ramp(
		PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(0.18, 0.96, 1.0, 0.95), Color(0.08, 0.42, 1.0, 0.0)]),
		PackedFloat32Array([0.0, 0.36, 1.0])
	)
	_ramp_default = ART.build_color_ramp(
		PackedColorArray([Color(1.0, 1.0, 1.0, 0.95), Color(0.68, 0.88, 1.0, 0.75), Color(0.45, 0.72, 1.0, 0.0)]),
		PackedFloat32Array([0.0, 0.4, 1.0])
	)
	_sparks_mat.color_ramp = _ramp_crowbar
	_sparks.process_material = _sparks_mat
	add_child(_sparks)

	visible = false


func _select_art_texture(weapon: int, style: String, mode: int) -> Texture2D:
	if mode == 1:
		return ART.tex(PATH_SWORD_PIERCE)
	if weapon == 1:
		return ART.tex(PATH_CROWBAR_HEAVY if style in ["THIRD", "CHARGED", "COUNTER"] else PATH_CROWBAR_SLASH)
	if weapon == 2:
		return ART.tex(PATH_SWORD_FINISHER if style in ["THIRD", "COUNTER"] else PATH_SWORD_SLASH)
	return ART.tex(PATH_SWORD_FINISHER if style in ["THIRD", "CHARGED", "COUNTER"] else PATH_SWORD_SLASH)


func _configure_sparks(weapon: int, style: String, mode: int, dimensions: Vector2, offset: Vector2, s_sign: float) -> void:
	var heavy := style in ["THIRD", "CHARGED", "COUNTER"]
	var is_crowbar := weapon == 1
	var is_sword := weapon == 2

	_sparks.lifetime = clampf(_arc_lifetime * 0.92, 0.16, 0.30)
	if mode == 1:
		# Sonic Pierce: high-velocity horizontal streaming plasma needles
		_sparks.amount = 20
		_sparks.position = offset + Vector2(dimensions.x * 0.48, 0.0)
		_sparks_mat.emission_box_extents = Vector3(dimensions.x * 0.42, 22.0, 0.0)
		_sparks_mat.direction = Vector3(1.0, 0.0, 0.0)
		_sparks_mat.spread = 16.0
		_sparks_mat.initial_velocity_min = 260.0
		_sparks_mat.initial_velocity_max = 560.0
		_sparks_mat.gravity = Vector3(0.0, 0.0, 0.0)
		_sparks_mat.damping_min = 120.0
		_sparks_mat.damping_max = 220.0
		_sparks_mat.scale_min = 0.08
		_sparks_mat.scale_max = 0.16
		if _ramp_pierce == null:
			_ramp_pierce = ART.build_color_ramp(
				PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(0.18, 0.96, 1.0, 0.95), Color(0.08, 0.42, 1.0, 0.0)]),
				PackedFloat32Array([0.0, 0.36, 1.0])
			)
		_sparks_mat.color_ramp = _ramp_pierce
		return

	var count := 15 if heavy else 8
	if weapon == 0:
		count = 10 if heavy else 5
	_sparks.amount = count
	# Anchor sparks near the sweeping outer belly of the crescent
	_sparks.position = offset + Vector2(dimensions.x * 0.72, s_sign * dimensions.y * 0.08)
	_sparks_mat.emission_box_extents = Vector3(dimensions.x * 0.22, dimensions.y * 0.34, 0.0)
	# Tangent fan following the exact sweep direction (top->bottom or bottom->top)
	_sparks_mat.direction = Vector3(0.78, s_sign * 0.52, 0.0).normalized()
	_sparks_mat.spread = 46.0 if heavy else 38.0
	_sparks_mat.initial_velocity_min = 180.0 if heavy else 135.0
	_sparks_mat.initial_velocity_max = 420.0 if heavy else 290.0

	if is_crowbar:
		# Heavy forged-iron friction sparks with snappy gravity arc
		_sparks_mat.gravity = Vector3(0.0, 520.0, 0.0)
		_sparks_mat.damping_min = 95.0
		_sparks_mat.damping_max = 180.0
		_sparks_mat.scale_min = 0.07 if heavy else 0.055
		_sparks_mat.scale_max = 0.14 if heavy else 0.105
		if _ramp_crowbar == null:
			_ramp_crowbar = ART.build_color_ramp(
				PackedColorArray([Color(1.0, 0.98, 0.88, 1.0), Color(1.0, 0.62, 0.18, 0.95), Color(0.88, 0.16, 0.14, 0.0)]),
				PackedFloat32Array([0.0, 0.38, 1.0])
			)
		_sparks_mat.color_ramp = _ramp_crowbar
	elif is_sword:
		# Weightless electric-cyan & cobalt energy splinters
		_sparks_mat.gravity = Vector3(0.0, 45.0, 0.0)
		_sparks_mat.damping_min = 150.0
		_sparks_mat.damping_max = 260.0
		_sparks_mat.scale_min = 0.075 if heavy else 0.055
		_sparks_mat.scale_max = 0.145 if heavy else 0.105
		if _ramp_sword == null:
			_ramp_sword = ART.build_color_ramp(
				PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(0.14, 0.95, 1.0, 0.95), Color(0.18, 0.38, 1.0, 0.0)]),
				PackedFloat32Array([0.0, 0.36, 1.0])
			)
		_sparks_mat.color_ramp = _ramp_sword
	else:
		_sparks_mat.gravity = Vector3(0.0, 90.0, 0.0)
		_sparks_mat.damping_min = 140.0
		_sparks_mat.damping_max = 220.0
		_sparks_mat.scale_min = 0.05
		_sparks_mat.scale_max = 0.095
		if _ramp_default == null:
			_ramp_default = ART.build_color_ramp(
				PackedColorArray([Color(1.0, 1.0, 1.0, 0.95), Color(0.68, 0.88, 1.0, 0.75), Color(0.45, 0.72, 1.0, 0.0)]),
				PackedFloat32Array([0.0, 0.4, 1.0])
			)
		_sparks_mat.color_ramp = _ramp_default


func begin(origin: Vector2, direction: Vector2, alternate: bool, style: String, swing_time: float, delay: float, torn: bool = false, weapon: int = 0) -> void:
	var use_clean: bool = style == "CLEAN_FIRST" and _style.clean_first_enabled
	use_clean = use_clean or weapon != 0 or (_style.clean_combo_enabled and style in ["SECOND", "THIRD", "CHARGED", "COUNTER", "AIR"])
	_use_clean = use_clean
	_weapon = weapon
	_style_tag = style
	_attack_mode = 1 if (use_clean and weapon == 2 and style == "CHARGED" and is_zero_approx(direction.y)) else 0
	_sparks_fired = false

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
	if use_clean and weapon != 0:
		if _attack_mode == 1:
			_arc_lifetime = maxf(_arc_lifetime, 0.30)
		elif style in ["THIRD", "CHARGED"]:
			_arc_lifetime = maxf(_arc_lifetime, 0.28)
		else:
			_arc_lifetime = maxf(_arc_lifetime, 0.22)
	lifetime = _arc_lifetime
	variant_name = ("clean_first" if style == "CLEAN_FIRST" else "clean_" + style.to_lower()) if use_clean else ("torn" if torn else "standard")
	age = -maxf(delay, 0.0)
	_anchored = false
	live = true
	visible = age >= 0.0

	# Reset child accents before arming
	_sparks.emitting = false
	_sparks.visible = false
	_backing_mesh.visible = false
	_light_spill.visible = false
	_apex_flare.visible = false

	_swing_sign = -1.0 if alternate else 1.0

	if use_clean:
		var dimensions: Vector2 = _style.clean_size
		match style:
			"SECOND": dimensions = _style.second_size
			"THIRD": dimensions = _style.third_size
			"CHARGED": dimensions = _style.charged_size
			"COUNTER": dimensions = _style.counter_size
			"AIR": dimensions = _style.air_size

		var heavy: bool = style in ["THIRD", "CHARGED", "COUNTER"]
		var belly: float = _style.heavy_belly if heavy else _style.clean_belly
		var glow: float = _style.heavy_glow if heavy else _style.clean_glow
		var hand_off: Vector2 = _style.clean_offset
		var pitch := 0.0
		var draw_end_val: float = _style.clean_draw_end
		var erase_start_val: float = _style.clean_erase_start
		var erase_end_val: float = _style.clean_erase_end
		var core_tint := Color.WHITE
		var ink_dark := Color(0.08, 0.18, 0.36, 1.0)
		var ink_mid := Color(0.32, 0.68, 0.96, 1.0)
		var backing_alpha := 0.50
		var intensity := 1.18
		var erode_strength := 0.72
		var chromatic_split := 0.0

		if weapon == 1:
			# === CROWBAR: Brutal Crimson-Steel Dry-Brush Kinetic Smear + Forged Amber Sparks ===
			edge = Color(1.0, 0.50, 0.16) if heavy else Color(0.96, 0.56, 0.28)
			core_tint = Color(1.02, 0.96, 0.92)
			ink_dark = Color(0.32, 0.03, 0.05, 1.0)
			ink_mid = Color(0.80, 0.13, 0.14, 1.0)
			backing_alpha = 0.90 if heavy else 0.84
			intensity = 1.08 if heavy else 0.98
			erode_strength = 0.78
			glow = 0.26 if heavy else 0.16
			draw_end_val = 0.20 if not heavy else 0.22
			erase_start_val = 0.34 if not heavy else 0.38
			match style:
				"CLEAN_FIRST":
					# Rig swings overhead -> low-front (TOP -> BOTTOM)
					_swing_sign = 1.0
					dimensions = Vector2(126.0, 126.0)
					hand_off = Vector2(10.0, -16.0)
					pitch = -0.07
				"SECOND":
					# Rig whips low-back -> shoulder-forward (BOTTOM -> TOP)
					_swing_sign = -1.0
					dimensions = Vector2(134.0, 124.0)
					hand_off = Vector2(18.0, -14.0)
					pitch = 0.12
				"THIRD":
					# Heavy crushing overhead slam (TOP -> BOTTOM)
					_swing_sign = 1.0
					dimensions = Vector2(158.0, 148.0)
					hand_off = Vector2(16.0, -18.0)
					pitch = -0.04
				"CHARGED":
					# Extended heavy power sweep connected right to outstretched crowbar without stretching over Sam's head!
					# (slash.position is already +36x in nail_combat.gd)
					_swing_sign = -1.0
					dimensions = Vector2(186.0, 152.0)
					hand_off = Vector2(2.0, -16.0)
					pitch = 0.02
					intensity = 1.18
					glow = 0.32
				"AIR":
					_swing_sign = 1.0
					dimensions = Vector2(114.0, 114.0)
					hand_off = Vector2(8.0, -6.0)
					if not is_zero_approx(direction.y):
						dimensions = Vector2(96.0, 116.0)
						hand_off = Vector2(4.0, 0.0)
				"COUNTER":
					_swing_sign = 1.0
					dimensions = Vector2(170.0, 150.0)
					hand_off = Vector2(14.0, -14.0)

			_flare_tint = Color(1.0, 0.78, 0.38) if heavy else Color(1.0, 0.88, 0.68)
			_flare_gain = 0.85 if heavy else 0.52
			_flare_base_pos = hand_off + Vector2(dimensions.x * 0.84, _swing_sign * dimensions.y * 0.06)
			_flare_base_scale = Vector2(0.50, 0.38) if heavy else Vector2(0.32, 0.25)
			_flare_base_rot = _swing_sign * 0.22
			_apex_flare.texture = ART.tex(PATH_KATANA_GLINT)

			_spill_tint = Color(1.0, 0.32, 0.12) if heavy else Color(0.95, 0.28, 0.14)
			_spill_gain = 0.32 if heavy else 0.18
			_spill_base_pos = hand_off + Vector2(dimensions.x * 0.62, 0.0)
			_spill_base_scale = Vector2(dimensions.x / 180.0, dimensions.y / 180.0)

		elif weapon == 2:
			# === SWORD (S-BEAM KATANA): Nine Sols x Katana ZERO Electric Cyan & Cobalt Energy ===
			edge = Color(0.10, 0.90, 1.0)
			core_tint = Color(1.0, 1.02, 1.06)
			ink_dark = Color(0.03, 0.11, 0.54, 1.0)
			ink_mid = Color(0.03, 0.62, 0.98, 1.0)
			backing_alpha = 0.86 if heavy else 0.78
			intensity = 1.24 if heavy else 1.12
			erode_strength = 0.68
			glow = 0.32 if heavy else 0.22
			chromatic_split = 0.0085 if heavy else 0.0040
			draw_end_val = 0.18 if not heavy else 0.20
			erase_start_val = 0.35 if not heavy else 0.40

			if _attack_mode == 1:
				# S-BEAM SONIC PIERCE (matches V1.9 Pierce lunge animation 1:1!)
				_swing_sign = 1.0
				dimensions = Vector2(252.0, 132.0)
				hand_off = Vector2(-2.0, -4.0) # slash.pos is +36x -> lance erupts from +34x (Sam blade hilt) to +286x!
				pitch = 0.0
				draw_end_val = 0.16
				erase_start_val = 0.38
				erase_end_val = 0.96
				intensity = 1.38
				backing_alpha = 0.84
				chromatic_split = 0.010
				# Compact razor glint at the lance muzzle/spearhead — ZERO beam poking behind Sam's back!
				_flare_tint = Color(0.76, 0.98, 1.0)
				_flare_gain = 1.0
				_flare_base_pos = hand_off + Vector2(dimensions.x * 0.78, 0.0)
				_flare_base_scale = Vector2(0.58, 0.34)
				_flare_base_rot = 0.0
				_apex_flare.texture = ART.tex(PATH_KATANA_GLINT)
				_spill_tint = Color(0.08, 0.88, 1.0)
				_spill_gain = 0.40
				_spill_base_pos = hand_off + Vector2(dimensions.x * 0.60, 0.0)
				_spill_base_scale = Vector2(1.65, 0.78)
			else:
				match style:
					"CLEAN_FIRST":
						# V1.9 Sword Attack1 is a RISING Iaijutsu draw-slash (BOTTOM -> TOP)!
						_swing_sign = -1.0
						dimensions = Vector2(146.0, 136.0)
						hand_off = Vector2(10.0, -16.0)
						pitch = 0.10
					"SECOND":
						# V1.9 Sword Attack2 is a DESCENDING forward lunge slash (TOP -> BOTTOM)!
						_swing_sign = 1.0
						dimensions = Vector2(158.0, 140.0)
						hand_off = Vector2(24.0, -10.0)
						pitch = -0.09
					"THIRD":
						# V1.9 Sword Attack3 is a FULL-BODY LUNGING FINISHER CLEAVE!
						_swing_sign = 1.0
						dimensions = Vector2(186.0, 150.0)
						hand_off = Vector2(26.0, -12.0)
						pitch = -0.03
					"AIR":
						_swing_sign = -1.0 if is_zero_approx(direction.y) else 1.0
						dimensions = Vector2(128.0, 122.0)
						hand_off = Vector2(10.0, -6.0)
						if not is_zero_approx(direction.y):
							dimensions = Vector2(104.0, 124.0)
							hand_off = Vector2(4.0, 0.0)
					"COUNTER":
						_swing_sign = 1.0
						dimensions = Vector2(188.0, 152.0)
						hand_off = Vector2(20.0, -10.0)
						edge = Color(1.0, 0.42, 0.50)
						ink_dark = Color(0.42, 0.04, 0.16, 1.0)
						ink_mid = Color(0.95, 0.18, 0.32, 1.0)

				_flare_tint = Color(0.80, 0.98, 1.0) if style != "COUNTER" else Color(1.0, 0.72, 0.78)
				_flare_gain = 0.92 if heavy else 0.62
				# Keep star-glint anchored tightly ON the blazing leading shoulder of the crescent!
				_flare_base_pos = hand_off + Vector2(dimensions.x * 0.80, _swing_sign * -dimensions.y * 0.14)
				_flare_base_scale = Vector2(0.48, 0.38) if heavy else Vector2(0.36, 0.30)
				_flare_base_rot = _swing_sign * -0.18
				_apex_flare.texture = ART.tex(PATH_KATANA_GLINT)

				_spill_tint = Color(0.06, 0.82, 1.0) if style != "COUNTER" else Color(1.0, 0.25, 0.35)
				_spill_gain = 0.36 if heavy else 0.24
				_spill_base_pos = hand_off + Vector2(dimensions.x * 0.64, 0.0)
				_spill_base_scale = Vector2(dimensions.x / 170.0, dimensions.y / 170.0)
		else:
			# Default / Unarmed / VFXStudio preview
			_flare_tint = edge.lightened(0.45)
			_flare_gain = 0.60 if heavy else 0.38
			_flare_base_pos = hand_off + Vector2(dimensions.x * 0.85, 0.0)
			_flare_base_scale = Vector2(0.36, 0.28)
			_flare_base_rot = 0.0
			_apex_flare.texture = ART.tex(PATH_KATANA_GLINT)
			_spill_tint = edge
			_spill_gain = 0.24 if heavy else 0.16
			_spill_base_pos = hand_off + Vector2(dimensions.x * 0.60, 0.0)
			_spill_base_scale = Vector2(dimensions.x / 190.0, dimensions.y / 190.0)

		var art_tex := _select_art_texture(weapon, style, _attack_mode)
		var brush_tex := ART.tex(PATH_BRUSH_MAP)
		var noise_tex := ART.noise_multi()

		# Configure primary additive core shader
		_shader_material.set_shader_parameter("slash_art", art_tex)
		_shader_material.set_shader_parameter("brush_grain", brush_tex)
		_shader_material.set_shader_parameter("noise_map", noise_tex)
		_shader_material.set_shader_parameter("edge_color", edge)
		_shader_material.set_shader_parameter("core_tint", core_tint)
		_shader_material.set_shader_parameter("weapon_style", weapon)
		_shader_material.set_shader_parameter("attack_mode", _attack_mode)
		_shader_material.set_shader_parameter("sweep_pitch", pitch)
		_shader_material.set_shader_parameter("core_size", dimensions)
		_shader_material.set_shader_parameter("hand_offset", hand_off)
		_shader_material.set_shader_parameter("belly", belly)
		_shader_material.set_shader_parameter("halo_gain", glow)
		_shader_material.set_shader_parameter("halo_width", _style.clean_glow_width)
		_shader_material.set_shader_parameter("draw_end", draw_end_val)
		_shader_material.set_shader_parameter("erase_start", erase_start_val)
		_shader_material.set_shader_parameter("erase_end", erase_end_val)
		_shader_material.set_shader_parameter("intensity", intensity)
		_shader_material.set_shader_parameter("erode_strength", erode_strength)
		_shader_material.set_shader_parameter("chromatic_split", chromatic_split)

		# Configure paired saturated ink/smear backing shader
		_backing_mat.set_shader_parameter("slash_art", art_tex)
		_backing_mat.set_shader_parameter("brush_grain", brush_tex)
		_backing_mat.set_shader_parameter("noise_map", noise_tex)
		_backing_mat.set_shader_parameter("ink_dark", ink_dark)
		_backing_mat.set_shader_parameter("ink_mid", ink_mid)
		_backing_mat.set_shader_parameter("attack_mode", _attack_mode)
		_backing_mat.set_shader_parameter("sweep_pitch", pitch)
		_backing_mat.set_shader_parameter("swing_sign", _swing_sign)
		_backing_mat.set_shader_parameter("core_size", dimensions)
		_backing_mat.set_shader_parameter("hand_offset", hand_off)
		_backing_mat.set_shader_parameter("draw_end", draw_end_val)
		_backing_mat.set_shader_parameter("erase_start", erase_start_val)
		_backing_mat.set_shader_parameter("erase_end", erase_end_val)
		_backing_mat.set_shader_parameter("backing_alpha", backing_alpha)
		_backing_mat.set_shader_parameter("erode_strength", erode_strength)
		_backing_mat.set_shader_parameter("progress", 0.0)

		_configure_sparks(weapon, style, _attack_mode, dimensions, hand_off, _swing_sign)
	else:
		_shader_material.set_shader_parameter("edge_color", edge)
		_shader_material.set_shader_parameter("core_size", _style.crescent_size)
		_shader_material.set_shader_parameter("brush_body", _style.brush_body)
		_shader_material.set_shader_parameter("draw_end", _style.draw_end)
		_shader_material.set_shader_parameter("erase_start", _style.erase_start)
		_shader_material.set_shader_parameter("erase_end", _style.erase_end)
		_shader_material.set_shader_parameter("brush_flipbook", TORN_CORE if torn else (CORE_B if alternate else CORE_A))

	_shader_material.set_shader_parameter("swing_sign", _swing_sign)
	_shader_material.set_shader_parameter("progress", 0.0)
	if visible:
		_sync_accents(0.0)


func _sync_accents(phase: float) -> void:
	if not _use_clean:
		_backing_mesh.visible = false
		_light_spill.visible = false
		_apex_flare.visible = false
		return

	_backing_mesh.visible = true
	_backing_mat.set_shader_parameter("progress", phase)

	if not _sparks_fired and phase >= 0.02:
		_sparks_fired = true
		_sparks.visible = true
		_sparks.restart()
		_sparks.emitting = true

	# Brief luminous spill peaking on release then fading softly
	var spill_env := smoothstep(0.0, 0.12, phase) * (1.0 - smoothstep(0.24, 0.82, phase))
	var spill_a := spill_env * _spill_gain
	_light_spill.visible = spill_a > 0.008
	if _light_spill.visible:
		_light_spill.position = _spill_base_pos
		_light_spill.scale = _spill_base_scale * lerpf(0.85, 1.18, phase)
		_light_spill.modulate = Color(_spill_tint.r, _spill_tint.g, _spill_tint.b, spill_a)

	# Sharp anime glint snapping open right at the blade apex / pierce muzzle
	var flare_env := smoothstep(0.02, 0.11, phase) * (1.0 - smoothstep(0.18, 0.56, phase))
	var flare_a := flare_env * _flare_gain
	_apex_flare.visible = flare_a > 0.01
	if _apex_flare.visible:
		var stretch := lerpf(0.72, 1.28, smoothstep(0.02, 0.22, phase))
		var pinch := lerpf(1.15, 0.35, smoothstep(0.16, 0.56, phase))
		_apex_flare.position = _flare_base_pos + (Vector2(phase * 38.0, 0.0) if _attack_mode == 1 else Vector2.ZERO)
		_apex_flare.scale = Vector2(_flare_base_scale.x * stretch, _flare_base_scale.y * pinch)
		_apex_flare.rotation = _flare_base_rot + phase * 0.12
		_apex_flare.modulate = Color(_flare_tint.r, _flare_tint.g, _flare_tint.b, flare_a)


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
		var phase := clampf(age / maxf(_arc_lifetime, 0.01), 0.0, 1.0)
		_shader_material.set_shader_parameter("progress", phase)
		_sync_accents(phase)


func cancel() -> void:
	live = false
	visible = false
	_sparks_fired = false
	if is_instance_valid(_backing_mesh):
		_backing_mesh.visible = false
	if is_instance_valid(_light_spill):
		_light_spill.visible = false
	if is_instance_valid(_apex_flare):
		_apex_flare.visible = false
	if is_instance_valid(_sparks):
		_sparks.emitting = false
		_sparks.visible = false

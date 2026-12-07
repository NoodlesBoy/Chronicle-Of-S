extends Node2D
## Purposeful, Prop-Anchored Environment VFX for Map 1 (R01..R06 & HTC Foundry):
## - ZERO random bubbles or floating shapes! Every emitter/shader is tied to a real room prop:
##   1. Shattered Cryo Chambers (R01): Billowy GPUParticles2D cold nitrogen vapor spilling from broken glass & floor vents.
##   2. Overhead Light Canopies & Ceiling Bays (R01..R04): Noise-driven volumetric_godrays.gdshader + Tyndall dust glints.
##   3. Polished Steel Lab Floors (R01, R02, R04, R05): Real Sprite2D planar mirror with brushed-metal shader.
##   4. Galaxy S1 Awakening (R01): Pre-pickup luminescent star motes + S1 Chromatic Shockwave on color restore.
##   5. Reactor Capacitor & HTC Foundry: Multi-octave heat_cryo_refraction.gdshader + warm furnace underglow + rising embers.
##   6. DataTerminals, Checkpoints, R03 Data Gate Hydraulics & R05 Portal_To_City Neon/Night-Breeze Leak.

const STYLE_TYPE := preload("res://scenes/vfx/map1_ultra/map1_ultra_style.gd")
const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const GODRAYS_SHADER := preload("res://scenes/vfx/map1_ultra/shaders/volumetric_godrays.gdshader")
const REFRACT_SHADER := preload("res://scenes/vfx/map1_ultra/shaders/heat_cryo_refraction.gdshader")
const HOLO_SHADER := preload("res://scenes/vfx/map1_ultra/shaders/hologram_projection.gdshader")
const REFLECT_SHADER := preload("res://scenes/vfx/map1_ultra/shaders/planar_floor_reflection.gdshader")

var style: STYLE_TYPE
var screen_fx: Node
var _room: Node2D
var _room_id := ""
var _actor: Node2D
var _gm: Node
var _clock := 0.0
var _web_redraw_accum := 0.0
var _ray := PhysicsRayQueryParameters2D.new()

var _reflection_sprite: Sprite2D
var _reflection_mat: ShaderMaterial
var _reflective_room := false

var _antenna: Node2D
var _s1_particles: GPUParticles2D
var _was_color_unlocked := true

var _holo_entries: Array[Dictionary] = []
var _checkpoints: Array[Dictionary] = []
var _bio_flares: Array[Dictionary] = []
var _data_gate: Node2D
var _gate_steam: GPUParticles2D
var _city_portal: Node2D
var _light_anchors: Array[Dictionary] = []
var _floor_pools: Array[Dictionary] = []


func _ready() -> void:
	# z_index = 0 on the room's last child draws ABOVE LabPanorama (-12), LabProps (-5), and R01_Floor (0),
	# while staying BEHIND $Actors/Sam (z_index = 0 in later sibling $Actors)!
	z_index = 0
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ray.collision_mask = 1
	_ray.collide_with_areas = false


func bind(room: Node2D, room_id: String, actor: Node2D, ultra_style: Resource, pulse_director: Node) -> void:
	_room = room
	_room_id = room_id
	_actor = actor
	style = ultra_style as STYLE_TYPE
	screen_fx = pulse_director
	_gm = get_node_or_null("/root/GameManager")
	_clock = 0.0
	_reflective_room = room_id in ["Hanoi_R01", "Hanoi_R02", "Hanoi_R04", "Hanoi_R05"]
	_was_color_unlocked = _gm != null and bool(_gm.get_meta("s1_color_unlocked", false))

	_setup_floor_reflection()
	_setup_room_purposeful_vfx(room, room_id)


func _setup_floor_reflection() -> void:
	if not _reflective_room or style == null or style.floor_reflection_gain <= 0.01:
		return
	_reflection_sprite = Sprite2D.new()
	_reflection_sprite.name = "PolishedFloorReflection"
	_reflection_sprite.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_reflection_sprite.z_index = 0
	_reflection_sprite.visible = false
	_reflection_mat = ShaderMaterial.new()
	_reflection_mat.shader = REFLECT_SHADER
	_reflection_mat.set_shader_parameter("noise_tex", ART.noise_multi())
	_reflection_mat.set_shader_parameter("opacity", 0.24 * style.floor_reflection_gain)
	_reflection_sprite.material = _reflection_mat
	add_child(_reflection_sprite)


func _add_godray_canopy(pos: Vector2, sz: Vector2, slant_val: float, tint: Color, gain_mult: float, add_floor_pool := true) -> void:
	if style == null or style.canopy_godrays_gain <= 0.01:
		return
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = pos - Vector2(sz.x * 0.5, 0.0)
	rect.size = sz
	var mat := ShaderMaterial.new()
	mat.shader = GODRAYS_SHADER
	mat.set_shader_parameter("noise_tex", ART.noise_multi())
	mat.set_shader_parameter("ray_tint", tint)
	mat.set_shader_parameter("slant", slant_val)
	mat.set_shader_parameter("gain", 0.34 * gain_mult * style.canopy_godrays_gain)
	rect.material = mat
	add_child(rect)

	if add_floor_pool:
		_floor_pools.append({
			"pos": Vector2(pos.x + slant_val * sz.y * 0.35, pos.y + sz.y - 4.0),
			"size": Vector2(sz.x * 1.25, 42.0),
			"col": tint,
			"gain": 0.34 * gain_mult * style.canopy_godrays_gain,
		})

	# Purposeful Tyndall dust motes confined strictly inside the light beam volume
	var motes := GPUParticles2D.new()
	motes.position = pos + Vector2(slant_val * sz.y * 0.25, sz.y * 0.45)
	motes.amount = 16
	motes.lifetime = 4.6
	motes.preprocess = 0.0
	motes.texture = ART.kenney_flare()
	motes.material = ART.additive_material()
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(sz.x * 0.34, sz.y * 0.38, 0.0)
	pm.direction = Vector3(0.2, -1.0, 0.0)
	pm.spread = 45.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 12.0
	pm.scale_min = 0.020
	pm.scale_max = 0.044
	pm.color_ramp = ART.build_color_ramp(
		PackedColorArray([Color(tint.r, tint.g, tint.b, 0.0), Color(1.0, 0.98, 0.92, 0.48 * style.canopy_godrays_gain), Color(tint.r, tint.g, tint.b, 0.0)]),
		PackedFloat32Array([0.0, 0.5, 1.0])
	)
	motes.process_material = pm
	motes.visibility_rect = Rect2(-sz.x, -sz.y, sz.x * 2.0, sz.y * 2.0)
	add_child(motes)
	_light_anchors.append({"pos": pos + Vector2(0.0, sz.y * 0.55), "col": tint, "r": maxf(sz.x, sz.y) * 0.95})


func _add_refraction_zone(rect_area: Rect2, strength_val: float, tint_add: Color) -> void:
	if OS.has_feature("web"):
		return
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = rect_area.position
	r.size = rect_area.size
	r.z_index = 1
	var mat := ShaderMaterial.new()
	mat.shader = REFRACT_SHADER
	mat.set_shader_parameter("noise_tex", ART.noise_multi())
	mat.set_shader_parameter("strength", strength_val)
	mat.set_shader_parameter("tint_add", tint_add)
	r.material = mat
	add_child(r)


func _setup_room_purposeful_vfx(room: Node2D, id: String) -> void:
	_holo_entries.clear()
	_checkpoints.clear()
	_bio_flares.clear()
	_light_anchors.clear()
	_floor_pools.clear()
	_antenna = null
	_data_gate = null
	_city_portal = null

	match id:
		"Hanoi_R01":
			# 3. West Reactor Capacitor magnetic shimmer
			if style.reactor_shimmer_gain > 0.01:
				var podium := room.find_child("R01_Reactor_CapacitorPodium", true, false) as Node2D
				var r_pos := podium.global_position if podium != null else Vector2(-2480.0, 1020.0)
				_add_refraction_zone(Rect2(r_pos - Vector2(140.0, 190.0), Vector2(280.0, 210.0)), 0.0055 * style.reactor_shimmer_gain, Color(0.42, 0.90, 1.0, 0.07))

			# 4. Galaxy S1 Awakening beacon motes while monochrome
			_antenna = room.find_child("AntennaPickup_S1", true, false) as Node2D
			if is_instance_valid(_antenna) and not _was_color_unlocked and style.s1_awakening_gain > 0.01:
				_s1_particles = GPUParticles2D.new()
				_s1_particles.position = _antenna.global_position
				_s1_particles.z_index = 4
				_s1_particles.amount = 18
				_s1_particles.lifetime = 1.6
				_s1_particles.texture = ART.kenney_star()
				_s1_particles.material = ART.additive_material()
				var spm := ParticleProcessMaterial.new()
				spm.particle_flag_disable_z = true
				spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
				spm.emission_sphere_radius = 28.0
				spm.direction = Vector3(0.0, -1.0, 0.0)
				spm.spread = 35.0
				spm.initial_velocity_min = 18.0
				spm.initial_velocity_max = 46.0
				spm.scale_min = 0.055
				spm.scale_max = 0.12
				spm.color_ramp = ART.build_color_ramp(
					PackedColorArray([Color(1.0, 0.88, 0.42, 0.0), Color(0.48, 0.95, 1.0, 0.92), Color(1.0, 0.86, 0.38, 0.0)]),
					PackedFloat32Array([0.0, 0.4, 1.0])
				)
				_s1_particles.process_material = spm
				add_child(_s1_particles)

		"Hanoi_R02":
			_add_godray_canopy(Vector2(2050.0, 740.0), Vector2(320.0, 400.0), 0.14, Color(0.46, 0.95, 0.88), 1.05)
			_add_godray_canopy(Vector2(2760.0, 680.0), Vector2(280.0, 460.0), -0.18, Color(0.64, 0.72, 1.0), 0.92)

		"Hanoi_R03":
			_add_godray_canopy(Vector2(640.0, -240.0), Vector2(310.0, 520.0), 0.18, Color(0.76, 0.62, 1.0), 0.92)
			_add_godray_canopy(Vector2(1860.0, -220.0), Vector2(340.0, 490.0), -0.15, Color(0.46, 0.92, 1.0), 1.05)

		"Hanoi_R03_HTC":
			if style.boss_cinema_gain > 0.01:
				_add_refraction_zone(Rect2(Vector2(1380.0, 430.0), Vector2(1320.0, 165.0)), 0.0018 * style.boss_cinema_gain, Color(1.0, 0.48, 0.16, 0.07))
				_add_godray_canopy(Vector2(1780.0, 120.0), Vector2(340.0, 470.0), 0.18, Color(1.0, 0.58, 0.24), 0.85)
				_add_godray_canopy(Vector2(2280.0, 120.0), Vector2(340.0, 470.0), -0.16, Color(1.0, 0.72, 0.32), 0.82)
				_floor_pools.append({
					"pos": Vector2(2040.0, 588.0),
					"size": Vector2(1240.0, 68.0),
					"col": Color(1.0, 0.46, 0.14),
					"gain": 0.38 * style.boss_cinema_gain,
				})
				var embers := GPUParticles2D.new()
				embers.position = Vector2(2040.0, 592.0)
				embers.z_index = 2
				embers.amount = 42
				embers.lifetime = 3.2
				embers.preprocess = 0.0
				embers.texture = ART.kenney_flare()
				embers.material = ART.additive_material()
				var epm := ParticleProcessMaterial.new()
				epm.particle_flag_disable_z = true
				epm.particle_flag_align_y = true
				epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
				epm.emission_box_extents = Vector3(640.0, 12.0, 0.0)
				epm.direction = Vector3(0.22, -1.0, 0.0)
				epm.spread = 28.0
				epm.initial_velocity_min = 46.0
				epm.initial_velocity_max = 118.0
				epm.scale_min = 0.026
				epm.scale_max = 0.062
				epm.color_ramp = ART.build_color_ramp(
					PackedColorArray([Color(1.0, 0.45, 0.12, 0.0), Color(1.0, 0.86, 0.40, 0.92 * style.boss_cinema_gain), Color(1.0, 0.34, 0.08, 0.0)]),
					PackedFloat32Array([0.0, 0.32, 1.0])
				)
				embers.process_material = epm
				embers.visibility_rect = Rect2(-720.0, -520.0, 1440.0, 560.0)
				add_child(embers)

		"Hanoi_R04":
			_add_godray_canopy(Vector2(520.0, -340.0), Vector2(300.0, 520.0), 0.16, Color(0.48, 0.95, 0.88), 0.95)

		"Hanoi_R06":
			# Volumetric skylight and light pools at the two transfer portals.
			_add_godray_canopy(Vector2(480.0, 20.0), Vector2(360.0, 420.0), 0.0, Color(0.42, 0.94, 1.0), 1.08)
			_floor_pools.append({
				"pos": Vector2(480.0, 1365.0),
				"size": Vector2(420.0, 88.0),
				"col": Color(0.32, 0.96, 0.88),
				"gain": 0.42,
			})
			_floor_pools.append({
				"pos": Vector2(480.0, 34.0),
				"size": Vector2(380.0, 64.0),
				"col": Color(0.46, 0.96, 1.0),
				"gain": 0.36,
			})

	# Bind purposeful prop VFX across terminals, checkpoints, R03 gate & R05 city portal
	for node in room.find_children("*", "Node2D", true, false):
		var nm := node.name
		var sc := str(node.get_script().resource_path) if node.get_script() != null else ""

		if (nm.begins_with("R03_DataTerminal") or nm.contains("SkillStation") or sc.ends_with("data_terminal.gd")) and style.hologram_terminal_gain > 0.01:
			var col := Color(0.38, 0.90, 1.0, 1.0)
			if nm.ends_with("_1"):
				col = Color(1.0, 0.38, 0.58, 1.0)
			elif nm.ends_with("_3"):
				col = Color(1.0, 0.84, 0.30, 1.0)
			elif nm.contains("SkillStation"):
				col = Color(0.38, 0.96, 0.82, 1.0)
			var hrect := ColorRect.new()
			hrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hrect.size = Vector2(84.0, 62.0)
			hrect.z_index = 2
			hrect.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			var hmat := ShaderMaterial.new()
			hmat.shader = HOLO_SHADER
			hmat.set_shader_parameter("noise_tex", ART.noise_multi())
			hmat.set_shader_parameter("base_color", col)
			hmat.set_shader_parameter("gain", 0.65 * style.hologram_terminal_gain)
			hrect.material = hmat
			add_child(hrect)
			_holo_entries.append({"anchor": node, "rect": hrect, "mat": hmat, "col": col})
			_light_anchors.append({"pos": node.global_position, "col": col, "r": 320.0})

		elif sc.ends_with("checkpoint.gd") or nm.contains("Checkpoint"):
			var stamp0 := float(node.get("_stamp_age")) if "_stamp_age" in node else 99.0
			_checkpoints.append({"node": node, "last_stamp": stamp0})
			_light_anchors.append({"pos": node.global_position, "col": Color(0.42, 0.96, 0.84), "r": 300.0})

		elif sc.ends_with("r03_data_gate.gd") or nm == "R03_LockedGate_ToR04":
			_data_gate = node
			_gate_steam = ART.create_mist_emitter(16, Vector2(32.0, 10.0), Vector2(0.0, -42.0), 0.85, Color(0.82, 0.95, 1.0, 0.36 * style.checkpoint_gate_gain), Vector2(0.18, 0.36), false)
			_gate_steam.position = node.global_position + Vector2(0.0, 105.0)
			_gate_steam.emitting = false
			_gate_steam.z_index = 3
			add_child(_gate_steam)

		elif nm == "Portal_To_City" and style.city_portal_leak_gain > 0.01:
			_city_portal = node
			var night_motes := GPUParticles2D.new()
			night_motes.position = node.global_position + Vector2(0.0, -36.0)
			night_motes.z_index = 2
			night_motes.amount = 18
			night_motes.lifetime = 2.4
			night_motes.texture = ART.kenney_star()
			night_motes.material = ART.additive_material()
			var npm := ParticleProcessMaterial.new()
			npm.particle_flag_disable_z = true
			npm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			npm.emission_box_extents = Vector3(24.0, 68.0, 0.0)
			npm.direction = Vector3(-1.0, -0.15, 0.0)
			npm.spread = 28.0
			npm.initial_velocity_min = 28.0
			npm.initial_velocity_max = 76.0
			npm.scale_min = 0.045
			npm.scale_max = 0.095
			npm.color_ramp = ART.build_color_ramp(
				PackedColorArray([Color(1.0, 0.52, 0.82, 0.0), Color(1.0, 0.82, 0.44, 0.82 * style.city_portal_leak_gain), Color(1.0, 0.48, 0.78, 0.0)]),
				PackedFloat32Array([0.0, 0.4, 1.0])
			)
			night_motes.process_material = npm
			add_child(night_motes)
			_light_anchors.append({"pos": node.global_position, "col": Color(1.0, 0.62, 0.78), "r": 420.0})


func _find_floor_y(from_pt: Vector2, max_drop: float) -> float:
	if not is_inside_tree():
		return NAN
	_ray.from = from_pt
	_ray.to = from_pt + Vector2(0.0, max_drop)
	var hit := get_world_2d().direct_space_state.intersect_ray(_ray)
	return (hit["position"] as Vector2).y if not hit.is_empty() else NAN


func _process(dt: float) -> void:
	if style == null or not style.enabled or not is_instance_valid(_room):
		return
	_clock += dt
	var apos := _actor.global_position if is_instance_valid(_actor) else Vector2(-99999.0, -99999.0)

	# Update Galaxy S1 color awakening shockwave
	var unlocked_now := _gm != null and bool(_gm.get_meta("s1_color_unlocked", false))
	if unlocked_now and not _was_color_unlocked:
		_was_color_unlocked = true
		if is_instance_valid(_s1_particles):
			_s1_particles.emitting = false
		var origin := _antenna.global_position if is_instance_valid(_antenna) else apos
		if is_instance_valid(screen_fx) and style.s1_awakening_gain > 0.01:
			screen_fx.trigger_wave(origin, 0.95, 1.45, 0.024 * style.s1_awakening_gain, 0.012 * style.s1_awakening_gain, 0.82 * style.s1_awakening_gain, Color(0.48, 0.95, 1.0, 1.0))
			ART.spawn_spark_burst(self, origin, Vector2.UP, 20, Color(0.55, 0.96, 1.0, 1.0), 1.25)

	# Update Planar Brushed-Steel Floor Reflection Sprite (only when legacy _rigs AnimatedSprite2D exists)
	if is_instance_valid(_reflection_sprite):
		var show_ref := false
		if is_instance_valid(_actor) and style.floor_reflection_gain > 0.01:
			var vis_root := _actor.get_node_or_null("Visuals")
			if vis_root != null and "_rigs" in vis_root:
				var fy := _find_floor_y(apos, 115.0)
				if not is_nan(fy):
					var air_gap := maxf(0.0, fy - (apos.y + 55.6))
					var prox := 1.0 - clampf(air_gap / 85.0, 0.0, 1.0)
					if prox > 0.05:
						var active_aspr: AnimatedSprite2D = null
						var rig_scale_abs := Vector2(0.148, 0.148)
						var rigs_dict: Variant = vis_root.get("_rigs")
						var act_st: Variant = vis_root.get("_active_state")
						if rigs_dict is Dictionary and act_st != null and (rigs_dict as Dictionary).has(act_st):
							var arig := (rigs_dict as Dictionary)[act_st] as Node2D
							if is_instance_valid(arig):
								rig_scale_abs = arig.scale.abs()
								active_aspr = arig.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
						if active_aspr != null and active_aspr.sprite_frames != null and active_aspr.sprite_frames.has_animation(active_aspr.animation):
							var tex := active_aspr.sprite_frames.get_frame_texture(active_aspr.animation, active_aspr.frame)
							if tex != null:
								show_ref = true
								var fsign := float(_actor.get("facing")) if "facing" in _actor else 1.0
								_reflection_sprite.texture = tex
								_reflection_sprite.flip_h = fsign < 0.0
								_reflection_sprite.flip_v = true
								_reflection_sprite.scale = Vector2(rig_scale_abs.x, rig_scale_abs.y * 0.58)
								_reflection_sprite.global_position = Vector2(apos.x, fy + 27.0 + air_gap * 0.35)
								_reflection_mat.set_shader_parameter("opacity", 0.28 * prox * style.floor_reflection_gain)
		_reflection_sprite.visible = show_ref

	# Update Hologram Terminal proximity
	for he in _holo_entries:
		var anc: Node2D = he["anchor"]
		var rect: ColorRect = he["rect"]
		var mat: ShaderMaterial = he["mat"]
		if is_instance_valid(anc) and is_instance_valid(rect):
			var prox := 1.0 - clampf(apos.distance_to(anc.global_position) / 185.0, 0.0, 1.0)
			rect.visible = style.hologram_terminal_gain > 0.01 and anc.is_visible_in_tree()
			rect.position = anc.global_position + Vector2(-42.0, -86.0 + sin(_clock * 2.2) * 2.0)
			mat.set_shader_parameter("proximity", prox)

	# Update Checkpoint biometric scan trigger
	if style.checkpoint_gate_gain > 0.01:
		for cp in _checkpoints:
			var cnode: Node2D = cp["node"]
			if not is_instance_valid(cnode):
				continue
			var cur_stamp := float(cnode.get("_stamp_age")) if "_stamp_age" in cnode else 99.0
			if cur_stamp < float(cp["last_stamp"]) and cur_stamp < 0.25:
				_bio_flares.append({"pos": apos if apos.distance_to(cnode.global_position) < 220.0 else cnode.global_position, "age": 0.0, "life": 0.78})
				ART.spawn_spark_burst(self, cnode.global_position + Vector2(0.0, -18.0), Vector2.UP, 12, Color(0.45, 1.0, 0.86, 1.0), 0.85)
			cp["last_stamp"] = cur_stamp

	for i in range(_bio_flares.size() - 1, -1, -1):
		var bf: Dictionary = _bio_flares[i]
		bf["age"] = float(bf["age"]) + dt
		if float(bf["age"]) >= float(bf["life"]):
			_bio_flares.remove_at(i)

	# Update R03 Data Gate hydraulic steam emitter
	if is_instance_valid(_data_gate) and is_instance_valid(_gate_steam):
		var gstate := int(_data_gate.get("_anim_state")) if "_anim_state" in _data_gate else 0
		_gate_steam.emitting = (gstate == 2 and style.checkpoint_gate_gain > 0.01)

	_web_redraw_accum += dt
	var redraw_step := 0.05 if OS.has_feature("web") else 0.033
	if _web_redraw_accum >= redraw_step or not _bio_flares.is_empty():
		_web_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	if style == null or not style.enabled:
		return
	var apos := _actor.global_position if is_instance_valid(_actor) else Vector2(-99999.0, -99999.0)

	# Soft floor light pools under overhead lab canopies & foundry forge
	for fp in _floor_pools:
		var fpos: Vector2 = fp["pos"]
		var fsz: Vector2 = fp["size"]
		var fcol: Color = fp["col"]
		var fgain := float(fp["gain"])
		var pulse_f := 0.90 + 0.10 * sin(_clock * 1.9 + fpos.x * 0.01)
		ART.draw_optical_flare(self, fpos, fsz, 0.0, fcol, fgain * pulse_f)

	# S1 Pre-pickup optical halo
	if not _was_color_unlocked and is_instance_valid(_antenna) and _antenna.is_visible_in_tree() and style.s1_awakening_gain > 0.01:
		var pulse := 0.78 + 0.22 * sin(_clock * 3.8)
		ART.draw_optical_flare(self, _antenna.global_position, Vector2(135.0, 62.0) * pulse, 0.0, Color(0.48, 0.94, 1.0), 0.62 * style.s1_awakening_gain)

	# Checkpoint Biometric Optical Scan Sweep (pure textured flare, zero vector lines)
	for bf in _bio_flares:
		var bpos: Vector2 = bf["pos"]
		var t := float(bf["age"]) / float(bf["life"])
		var fade := sin(t * PI) * style.checkpoint_gate_gain
		var scan_y := lerpf(bpos.y + 52.0, bpos.y - 42.0, clampf(t * 1.3, 0.0, 1.0))
		ART.draw_optical_flare(self, Vector2(bpos.x, scan_y), Vector2(115.0, 26.0), 0.0, Color(0.42, 1.0, 0.86), 0.85 * fade)
		ART.draw_emp_ring(self, bpos + Vector2(0.0, 44.0), lerpf(18.0, 48.0, t), t * 2.0, Color(0.42, 0.98, 0.84), (1.0 - t) * 0.55 * style.checkpoint_gate_gain)

	# Portal_To_City warm urban neon spill
	if is_instance_valid(_city_portal) and style.city_portal_leak_gain > 0.01:
		var pulse_c := 0.86 + 0.14 * sin(_clock * 2.1)
		ART.draw_soft_light(self, _city_portal.global_position + Vector2(-45.0, -30.0), Vector2(310.0, 240.0), Color(1.0, 0.52, 0.78), 0.22 * pulse_c * style.city_portal_leak_gain)
		ART.draw_optical_flare(self, _city_portal.global_position + Vector2(-20.0, -40.0), Vector2(210.0, 85.0), 0.0, Color(1.0, 0.82, 0.44), 0.28 * pulse_c * style.city_portal_leak_gain)

	# Soft directional rim spill on Sam when near real room light anchors
	if is_instance_valid(_actor) and style.rim_spill_gain > 0.01:
		var best_s := 0.0
		var best_c := Color.WHITE
		var best_d := Vector2.UP
		for la in _light_anchors:
			var lp: Vector2 = la["pos"]
			var lr := float(la["r"])
			var dist := apos.distance_to(lp)
			if dist < lr:
				var s := 1.0 - dist / lr
				if s > best_s:
					best_s = s
					best_c = la["col"]
					best_d = (lp - apos).normalized()
		if best_s > 0.05:
			ART.draw_optical_flare(self, apos + best_d * 10.0, Vector2(68.0, 44.0), best_d.angle() + PI * 0.5, best_c, best_s * 0.28 * style.rim_spill_gain)

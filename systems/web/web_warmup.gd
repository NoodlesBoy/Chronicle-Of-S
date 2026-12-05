extends RefCounted
## Progressive WebGL2 warmup: spreads shader compilation (file + inline + Skeleton2D),
## all ParticleProcessMaterial & dust pool permutations, GPU texture uploads (R01/R02 + Sam rig),
## HUD font glyph sizes, BGM/ambience/SFX preloading, and R01/R02 PackedScene loading
## across Main Menu idle frames so entering R01/R02 and finishing NPC dialogues never hitches.

const MAP_MATERIAL_ART := preload("res://scenes/world/map_material_art.gd")
const MAP1_VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const PARTICLE_FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")

const INLINE_SHADER_PROVIDERS := [
	{"path": "res://scenes/levels/hanoi_research/hanoi_room_controller.gd", "methods": ["get_bw_shader"]},
	{"path": "res://scenes/levels/hanoi_research/r01_opening_intro.gd", "methods": ["get_tunnel_shader", "get_lid_shader"]},
	{"path": "res://scenes/ui/hud/item_pickup_showcase.gd", "methods": ["get_vignette_shader", "_get_silhouette_shader"]},
]

const ALL_WEB_SHADERS := [
	"res://scenes/actors/sam/sam_sprite.gdshader",
	"res://scenes/combat/nail/clean_crescent.gdshader",
	"res://scenes/combat/nail/flow_impact.gdshader",
	"res://scenes/combat/nail/horizontal_slash.gdshader",
	"res://scenes/levels/city/city_led.gdshader",
	"res://scenes/levels/city/city_street.gdshader",
	"res://scenes/levels/city/city_walk.gdshader",
	"res://scenes/levels/hanoi_research/r01_parallax.gdshader",
	"res://scenes/levels/hanoi_research/r03_parallax.gdshader",
	"res://scenes/levels/htc_boss/foundry_grade.gdshader",
	"res://scenes/levels/htc_boss/scrap_tint.gdshader",
	"res://scenes/vfx/dash_ghost.gdshader",
	"res://scenes/vfx/hit_flash.gdshader",
	"res://scenes/vfx/environment/crowbar_locator.gdshader",
	"res://scenes/vfx/environment/crowbar_steel_glint.gdshader",
	"res://scenes/vfx/environment/flow_vfx_flipbook.gdshader",
	"res://scenes/vfx/environment/ground_wisp.gdshader",
	"res://scenes/vfx/environment/lab_mist.gdshader",
	"res://scenes/vfx/environment/lab_shafts.gdshader",
	"res://scenes/vfx/environment/lab_spill.gdshader",
	"res://scenes/vfx/environment/map_surface_activity.gdshader",
	"res://scenes/vfx/environment/pickup_showcase_halo.gdshader",
	"res://scenes/vfx/environment/pickup_showcase_scan.gdshader",
	"res://scenes/vfx/map1_ultra/shaders/chromatic_shockwave.gdshader",
	"res://scenes/vfx/map1_ultra/shaders/hologram_projection.gdshader",
	"res://scenes/vfx/map1_ultra/shaders/planar_floor_reflection.gdshader",
	"res://scenes/vfx/map1_ultra/shaders/plasma_barrier_shield.gdshader",
	"res://scenes/vfx/map1_ultra/shaders/plasma_beam.gdshader",
	"res://scenes/vfx/map1_ultra/shaders/volumetric_godrays.gdshader",
	"res://scenes/vfx/neo/neo_arena_relay.gdshader",
	"res://scenes/vfx/particles/dash_dust_palette.gdshader",
	"res://scenes/vfx/particles/soft_wisp.gdshader",
	"res://scenes/vfx/particles/thruster_palette.gdshader",
	"res://scenes/vfx/quiz/shaders/quiz_backdrop.gdshader",
	"res://scenes/vfx/quiz/shaders/quiz_card_glow.gdshader",
	"res://scenes/vfx/quiz/shaders/quiz_holo_frame.gdshader",
	"res://scenes/vfx/quiz/shaders/quiz_status_seal.gdshader",
]

const OPENING_TEXTURE_PATHS := [
	"res://assets/Background/R01/R01_Dark_Ruined_Lab_Backdrop.png",
	"res://assets/Background/R01/R01_Awakening_Chamber.png",
	"res://assets/ui/sam_eyes_splash.png",
	"res://assets/Background/R02/R02_Dark_Analysis_Lab_Backdrop.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/sam_idle_unarmed_v2.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/sam_idle_sword_v3.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/head.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/torso.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/arm_r.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/sword_hand.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/crowbar_hand.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/thigh_l.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/thigh_r.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/shin_l.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/foot_l.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/assets/sprites/run_v3_parts/foot_r.png",
	"res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/guard/assets/sam_guard_matched.png",
]

const OPENING_AUDIO_PATHS := [
	"res://assets/audio/gameplay/music_lab.mp3",
	"res://assets/audio/gameplay/ambient_lab.ogg",
]

const CORE_SFX_CUES := [
	"step_1", "step_2", "step_3",
	"jump", "double_jump", "land", "dash",
	"slash_1", "slash_2", "slash_3",
	"pickup_item", "heal", "door_break",
]

const HUD_FONT_SIZES := [10, 11, 12, 13, 16, 18]

static var _warmed_shaders: Dictionary = {}
static var _inline_shaders_warmed := false
static var _skeleton_and_hud_warmed := false
static var _gpu_particles_warmed := false
static var _cpu_textures_warmed := false
static var _vfx_textures_warmed := false
static var _opening_textures_warmed := false
static var _opening_audio_warmed := false
static var preloaded_scenes: Dictionary = {}
static var preloaded_assets: Dictionary = {}


static func is_complete() -> bool:
	return (
		_gpu_particles_warmed
		and _inline_shaders_warmed
		and _skeleton_and_hud_warmed
		and _cpu_textures_warmed
		and _vfx_textures_warmed
		and _opening_textures_warmed
		and _opening_audio_warmed
		and _warmed_shaders.size() >= ALL_WEB_SHADERS.size()
	)


static func _make_particle_variant(idx: int) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	match idx:
		0:
			# EnvironmentOverlay CeilingDust: Box + gravity + scale_3d + angle
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(16.0, 2.0, 0.0)
			pm.gravity = Vector3(2.0, 58.0, 0.0)
			pm.scale_3d_min = Vector3(1.0, 0.45, 1.0)
			pm.scale_3d_max = Vector3(1.5, 0.7, 1.0)
			pm.angle_min = -110.0
			pm.angle_max = 110.0
			pm.color_ramp = MAP1_VFX_ART.build_color_ramp(
				PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)]),
				PackedFloat32Array([0.0, 0.5, 1.0])
			)
		1:
			# EnvironmentOverlay AirDraft / Sparks: Box + align_y + color_ramp + scale_curve + damping
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(12.0, 8.0, 0.0)
			pm.particle_flag_align_y = true
			pm.damping_min = 4.0
			pm.damping_max = 10.0
			pm.scale_curve = MAP1_VFX_ART.build_scale_curve([Vector2(0.0, 0.5), Vector2(1.0, 1.0)])
			pm.color_ramp = MAP1_VFX_ART.build_color_ramp(
				PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)]),
				PackedFloat32Array([0.0, 0.4, 1.0])
			)
		2:
			# Map1VfxArt create_mist_emitter: Box + damping + angular_velocity + scale_curve + color_ramp
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(10.0, 6.0, 0.0)
			pm.gravity = Vector3(0.0, -6.0, 0.0)
			pm.damping_min = 4.0
			pm.damping_max = 10.0
			pm.angular_velocity_min = -18.0
			pm.angular_velocity_max = 18.0
			pm.scale_curve = MAP1_VFX_ART.build_scale_curve([Vector2(0.0, 0.45), Vector2(1.0, 1.45)])
			pm.color_ramp = MAP1_VFX_ART.build_color_ramp(
				PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)]),
				PackedFloat32Array([0.0, 0.3, 1.0])
			)
		3:
			# S1 beacon motes & PhantomMoth spores: Sphere + color_ramp
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = 16.0
			pm.color_ramp = MAP1_VFX_ART.build_color_ramp(
				PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)]),
				PackedFloat32Array([0.0, 0.4, 1.0])
			)
		_:
			# LabAtmosphere BeamDust & VentSteam (R02): Points + emission_point_texture + scale_3d + scale_curve
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
			var img := Image.create(4, 1, false, Image.FORMAT_RGBAF)
			for i in range(4):
				img.set_pixel(i, 0, Color(float(i), 0.0, 0.0, 1.0))
			pm.emission_point_texture = ImageTexture.create_from_image(img)
			pm.emission_point_count = 4
			pm.scale_3d_min = Vector3(0.65, 1.8, 1.0)
			pm.scale_3d_max = Vector3(0.9, 2.4, 1.0)
			pm.scale_curve = MAP1_VFX_ART.build_scale_curve([Vector2(0.0, 0.5), Vector2(1.0, 1.3)])
	return pm


static func _build_skeleton_warmup_node() -> Node2D:
	var holder := Node2D.new()
	holder.position = Vector2(4.0, 4.0)
	holder.modulate = Color(1.0, 1.0, 1.0, 0.005)
	var skel := Skeleton2D.new()
	skel.name = "WarmupSkeleton"
	var bone := Bone2D.new()
	bone.name = "RootBone"
	bone.set_autocalculate_length_and_angle(false)
	bone.set_length(2.0)
	bone.rest = Transform2D.IDENTITY
	skel.add_child(bone)
	holder.add_child(skel)
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)])
	poly.uv = PackedVector2Array([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)])
	poly.texture = PARTICLE_FACTORY.soft_texture()
	poly.skeleton = NodePath("../WarmupSkeleton")
	poly.add_bone(NodePath("RootBone"), PackedFloat32Array([1.0, 1.0, 1.0, 1.0]))
	holder.add_child(poly)
	return holder


static func run_progressive(host: Node, preload_opening := false) -> void:
	if not OS.has_feature("web") or not is_instance_valid(host):
		return
	var tree := host.get_tree()
	if tree == null:
		return

	# Let initial UI render cleanly for 2 frames before starting background warmup
	await tree.process_frame
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	await tree.process_frame
	if not is_instance_valid(host) or not host.is_inside_tree():
		return

	# 1. Pre-bake procedural MapMaterialArt & ParticleFactory CPU textures
	if not _cpu_textures_warmed:
		MAP_MATERIAL_ART.warm_steel()
		PARTICLE_FACTORY.soft_texture()
		PARTICLE_FACTORY.glint_texture()
		PARTICLE_FACTORY.wisp_texture()
		await tree.process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return
		MAP_MATERIAL_ART.bulkhead_texture()
		await tree.process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return
		MAP_MATERIAL_ART.rail_texture()
		_cpu_textures_warmed = true
		await tree.process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return

	# 2. Pre-cache Map1 studio-baked VFX textures & Kenney sprites
	if not _vfx_textures_warmed:
		MAP1_VFX_ART.noise_multi()
		MAP1_VFX_ART.cryo_puff()
		MAP1_VFX_ART.anamorphic_flare()
		MAP1_VFX_ART.energy_ribbon()
		await tree.process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return
		MAP1_VFX_ART.painted_lightning()
		MAP1_VFX_ART.painted_emp_ring()
		MAP1_VFX_ART.painted_muzzle_blast()
		MAP1_VFX_ART.painted_parry_flare()
		MAP1_VFX_ART.kenney_flare()
		MAP1_VFX_ART.kenney_spark()
		MAP1_VFX_ART.kenney_light_soft()
		MAP1_VFX_ART.kenney_light_cone()
		MAP1_VFX_ART.kenney_star()
		MAP1_VFX_ART.kenney_trace()
		MAP1_VFX_ART.kenney_magic()
		MAP1_VFX_ART.tex(MAP1_VFX_ART.PATH_KENNEY_SMOKE)
		_vfx_textures_warmed = true
		await tree.process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return

	# 3. Compile WebGL2 shaders (inline + Skeleton2D + HUD fonts + GPUParticles2D + textures + .gdshader)
	var pending: Array[String] = []
	for sp in ALL_WEB_SHADERS:
		if not _warmed_shaders.has(sp) and ResourceLoader.exists(sp):
			pending.append(sp)

	if not pending.is_empty() or not _gpu_particles_warmed or not _inline_shaders_warmed or not _skeleton_and_hud_warmed or not _opening_textures_warmed:
		var layer := CanvasLayer.new()
		layer.name = "WebShaderWarmupLayer"
		layer.layer = -100
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(layer)

		# 3a. Inline R01/S1 shaders FIRST (used immediately on frame 1 of R01!)
		if not _inline_shaders_warmed:
			var inline_shaders: Array[Shader] = []
			for provider in INLINE_SHADER_PROVIDERS:
				var p_path: String = str(provider["path"])
				if not ResourceLoader.exists(p_path):
					continue
				var scr: Script = ResourceLoader.load(p_path) as Script
				if scr == null:
					continue
				for m_name in provider["methods"]:
					if scr.has_method(m_name):
						var sh_res := scr.call(m_name) as Shader
						if sh_res != null:
							inline_shaders.append(sh_res)
			var in_nodes: Array[Node] = []
			for sh in inline_shaders:
				if sh == null:
					continue
				var rect := ColorRect.new()
				rect.position = Vector2(2.0, 2.0)
				rect.size = Vector2(2.0, 2.0)
				rect.modulate = Color(1.0, 1.0, 1.0, 0.005)
				rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var mat := ShaderMaterial.new()
				mat.shader = sh
				rect.material = mat
				layer.add_child(rect)
				in_nodes.append(rect)
			_inline_shaders_warmed = true
			await tree.process_frame
			if not is_instance_valid(host) or not host.is_inside_tree():
				if is_instance_valid(layer):
					layer.queue_free()
				return
			await tree.process_frame
			for n in in_nodes:
				if is_instance_valid(n):
					n.queue_free()
			if not is_instance_valid(host) or not host.is_inside_tree():
				if is_instance_valid(layer):
					layer.queue_free()
				return

		# 3b. Skeleton2D skinned Polygon2D shader + HUD font glyph sizes (eliminates post-KCC rig/HUD lag)
		if not _skeleton_and_hud_warmed:
			var skel_nodes: Array[Node] = []
			var skel_warmup := _build_skeleton_warmup_node()
			layer.add_child(skel_warmup)
			skel_nodes.append(skel_warmup)
			for fsz in HUD_FONT_SIZES:
				var lbl := Label.new()
				lbl.text = "0123456789/ MAX [CLICK / M] R&D Center MINIMAP"
				lbl.position = Vector2(2.0, 2.0)
				lbl.modulate = Color(1.0, 1.0, 1.0, 0.005)
				lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				lbl.add_theme_font_size_override("font_size", fsz)
				layer.add_child(lbl)
				skel_nodes.append(lbl)
			_skeleton_and_hud_warmed = true
			await tree.process_frame
			if not is_instance_valid(host) or not host.is_inside_tree():
				if is_instance_valid(layer):
					layer.queue_free()
				return
			await tree.process_frame
			for sn in skel_nodes:
				if is_instance_valid(sn):
					sn.queue_free()
			if not is_instance_valid(host) or not host.is_inside_tree():
				if is_instance_valid(layer):
					layer.queue_free()
				return

		# 3c. All 5 ParticleProcessMaterial permutations + Sam run_dust/dust_burst pipelines (1 per frame)
		if not _gpu_particles_warmed:
			for variant_idx in range(5):
				var gpu_p := GPUParticles2D.new()
				gpu_p.position = Vector2(4.0, 4.0)
				gpu_p.amount = 1
				gpu_p.lifetime = 0.08
				gpu_p.one_shot = true
				gpu_p.modulate = Color(1.0, 1.0, 1.0, 0.005)
				gpu_p.texture = MAP1_VFX_ART.kenney_flare()
				gpu_p.material = MAP1_VFX_ART.additive_material() if variant_idx % 2 == 0 else MAP1_VFX_ART.mix_material()
				gpu_p.process_material = _make_particle_variant(variant_idx)
				gpu_p.emitting = true
				layer.add_child(gpu_p)
				await tree.process_frame
				if not is_instance_valid(host) or not host.is_inside_tree():
					if is_instance_valid(layer):
						layer.queue_free()
					return
				await tree.process_frame
				if is_instance_valid(gpu_p):
					gpu_p.queue_free()
				if not is_instance_valid(host) or not host.is_inside_tree():
					if is_instance_valid(layer):
						layer.queue_free()
					return
			# Warm Sam's exact footstep run_dust & landing dust_burst GPUParticles2D pipelines
			for dust_fx in [PARTICLE_FACTORY.run_dust(), PARTICLE_FACTORY.dust_burst()]:
				dust_fx.position = Vector2(4.0, 4.0)
				dust_fx.modulate = Color(1.0, 1.0, 1.0, 0.005)
				layer.add_child(dust_fx)
				dust_fx.restart()
				dust_fx.emitting = true
				for ch in dust_fx.get_children():
					if ch is GPUParticles2D:
						ch.restart()
						ch.emitting = true
				await tree.process_frame
				if not is_instance_valid(host) or not host.is_inside_tree():
					if is_instance_valid(layer):
						layer.queue_free()
					return
				await tree.process_frame
				if is_instance_valid(dust_fx):
					dust_fx.queue_free()
				if not is_instance_valid(host) or not host.is_inside_tree():
					if is_instance_valid(layer):
						layer.queue_free()
					return
			_gpu_particles_warmed = true

		# 3d. Upload heavy R01/R02 backdrop, VFX atlases & SamMasterRig textures to WebGL2 GPU (3 per frame)
		if not _opening_textures_warmed:
			var gpu_textures: Array[Texture2D] = [
				MAP1_VFX_ART.APPROVED_ATLAS,
				MAP1_VFX_ART.MOTION_ATLAS,
				MAP1_VFX_ART.CYBER_ARC_ATLAS,
				MAP1_VFX_ART.USER_ARC_ATLAS,
				MAP1_VFX_ART.noise_multi(),
				MAP1_VFX_ART.cryo_puff(),
			]
			for tpath in OPENING_TEXTURE_PATHS:
				if ResourceLoader.exists(tpath):
					var t := ResourceLoader.load(tpath) as Texture2D
					if t != null:
						preloaded_assets[tpath] = t
						gpu_textures.append(t)
				await tree.process_frame
				if not is_instance_valid(host) or not host.is_inside_tree():
					if is_instance_valid(layer):
						layer.queue_free()
					return
			var tidx := 0
			while tidx < gpu_textures.size():
				var tend := mini(tidx + 3, gpu_textures.size())
				var tnodes: Array[Node] = []
				for j in range(tidx, tend):
					var tx := gpu_textures[j]
					if tx == null:
						continue
					var tr := TextureRect.new()
					tr.texture = tx
					tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tr.position = Vector2(2.0, 2.0)
					tr.size = Vector2(2.0, 2.0)
					tr.modulate = Color(1.0, 1.0, 1.0, 0.005)
					tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
					layer.add_child(tr)
					tnodes.append(tr)
				await tree.process_frame
				for tn in tnodes:
					if is_instance_valid(tn):
						tn.queue_free()
				if not is_instance_valid(host) or not host.is_inside_tree():
					if is_instance_valid(layer):
						layer.queue_free()
					return
				tidx = tend
			_opening_textures_warmed = true

		# 3e. Compile remaining .gdshader files in 3-shader batches
		var batch_size := 3
		var idx := 0
		while idx < pending.size():
			var end_idx := mini(idx + batch_size, pending.size())
			var batch_nodes: Array[Node] = []
			for i in range(idx, end_idx):
				var path := pending[i]
				var sh := ResourceLoader.load(path) as Shader
				_warmed_shaders[path] = true
				if sh == null:
					continue
				var rect := ColorRect.new()
				rect.position = Vector2(2.0, 2.0)
				rect.size = Vector2(2.0, 2.0)
				rect.modulate = Color(1.0, 1.0, 1.0, 0.005)
				rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var mat := ShaderMaterial.new()
				mat.shader = sh
				rect.material = mat
				layer.add_child(rect)
				batch_nodes.append(rect)
			await tree.process_frame
			if not is_instance_valid(host) or not host.is_inside_tree():
				if is_instance_valid(layer):
					layer.queue_free()
				return
			await tree.process_frame
			for n in batch_nodes:
				if is_instance_valid(n):
					n.queue_free()
			if not is_instance_valid(host) or not host.is_inside_tree():
				if is_instance_valid(layer):
					layer.queue_free()
				return
			idx = end_idx

		if is_instance_valid(layer):
			layer.queue_free()

	# 4. Preload Lab BGM, Ambience & core movement/combat SFX into GameAudio._cache
	if not _opening_audio_warmed:
		var gm := host.get_node_or_null("/root/GameManager")
		var ga: Node = gm.call("_ensure_game_audio") if (gm != null and gm.has_method("_ensure_game_audio")) else null
		for apath in OPENING_AUDIO_PATHS:
			if not is_instance_valid(host) or not host.is_inside_tree():
				return
			if ga != null and ga.has_method("preload_track"):
				ga.call("preload_track", apath.trim_prefix("res://assets/audio/"), true)
			elif ResourceLoader.exists(apath) and not preloaded_assets.has(apath):
				preloaded_assets[apath] = ResourceLoader.load(apath)
			await tree.process_frame
		if ga != null and ga.has_method("preload_cue"):
			for cue_key in CORE_SFX_CUES:
				if not is_instance_valid(host) or not host.is_inside_tree():
					return
				ga.call("preload_cue", cue_key)
				await tree.process_frame
		_opening_audio_warmed = true

	# 5. On Main Menu idle time, preload main.tscn, R01, and R02 so entering both rooms is snappy
	if preload_opening:
		for scene_path in [
			"res://scenes/main/main.tscn",
			"res://scenes/levels/hanoi_research/r01_hidden_sample.tscn",
			"res://scenes/levels/hanoi_research/r02_analysis_lab.tscn",
		]:
			if not is_instance_valid(host) or not host.is_inside_tree():
				return
			if not preloaded_scenes.has(scene_path) and ResourceLoader.exists(scene_path):
				preloaded_scenes[scene_path] = ResourceLoader.load(scene_path)
				await tree.process_frame

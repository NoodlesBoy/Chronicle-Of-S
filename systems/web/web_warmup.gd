extends RefCounted
## Progressive WebGL2 warmup: spreads shader compilation (file + inline + Skeleton2D),
## all ParticleProcessMaterial & dust pool permutations, GPU texture uploads (R01/R02 + Sam rig),
## HUD font glyph sizes, BGM/ambience/SFX preloading, and R01/R02 PackedScene loading
## across Main Menu idle frames so entering R01/R02 and finishing NPC dialogues never hitches.

const MAP_MATERIAL_ART := preload("res://scenes/world/map_material_art.gd")
const MAP1_VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const PARTICLE_FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")
const PICKUP_ART := preload("res://scenes/vfx/environment/pickup_showcase_art.gd")

const INLINE_SHADER_PROVIDERS := [
	{"path": "res://scenes/levels/hanoi_research/hanoi_room_controller.gd", "methods": ["get_bw_shader"]},
	{"path": "res://scenes/levels/hanoi_research/r01_opening_intro.gd", "methods": ["get_tunnel_shader", "get_lid_shader"]},
	{"path": "res://scenes/ui/hud/item_pickup_showcase.gd", "methods": ["get_vignette_shader", "_get_silhouette_shader"]},
]

const ALL_WEB_SHADERS := [
	"res://scenes/actors/sam/sam_sprite.gdshader",
	"res://scenes/combat/nail/clean_crescent.gdshader",
	"res://scenes/combat/nail/slash_backing.gdshader",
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
	"res://scenes/vfx/environment/pickup_silhouette.gdshader",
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

const MESH_WEB_SHADERS := [
	"res://scenes/combat/nail/clean_crescent.gdshader",
	"res://scenes/combat/nail/slash_backing.gdshader",
	"res://scenes/combat/nail/horizontal_slash.gdshader",
	"res://scenes/combat/nail/flow_impact.gdshader",
	"res://scenes/vfx/environment/ground_wisp.gdshader",
	"res://scenes/vfx/environment/lab_mist.gdshader",
]

const PICKUP_CROP_TEXTURE_PATHS := [
	"res://assets/items/crowbar.png",
	"res://assets/items/s1_antenna_pixel.png",
	"res://assets/items/galaxy_s1_memory_chip.png",
]

const OPENING_TEXTURE_PATHS := [
	"res://assets/Background/R01/R01_Dark_Ruined_Lab_Backdrop.png",
	"res://assets/Background/R01/R01_Awakening_Chamber.png",
	"res://assets/Background/R01/R01_Tool_Vault_Backdrop.png",
	"res://assets/Background/R01/R01_Tool_Vault_Sign.png",
	"res://assets/ui/sam_eyes_splash.png",
	"res://assets/items/crowbar.png",
	"res://assets/items/s1_antenna_pixel.png",
	"res://assets/items/galaxy_s1_memory_chip.png",
	"res://assets/characters/npc_kien/kien_portrait.png",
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
	"res://assets/vfx/sam/sam_crowbar_slash_512.png",
	"res://assets/vfx/sam/sam_crowbar_heavy_512.png",
	"res://assets/vfx/sam/sam_sword_slash_512.png",
	"res://assets/vfx/sam/sam_sword_finisher_512.png",
	"res://assets/vfx/sam/sam_sword_pierce_512x256.png",
	"res://assets/vfx/sam/sam_slash_brush_map_512.png",
	"res://assets/vfx/sam/sam_slash_spark_streak_128.png",
	"res://assets/vfx/sam/sam_katana_glint_256.png",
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

const HUD_FONT_SIZES := [10, 11, 12, 13, 14, 15, 16, 18, 21, 22, 24, 28, 29, 36, 40]
const HUD_FONT_WARMUP_TEXT := "0123456789/ MAX [CLICK / M] R&D Center MINIMAP LOADING TIẾP TỤC ĐÓNG ĐÃ NHẶT XÀ BENG Kiên Cún Con aàáảãạăằắẳẵặâầấẩẫậeèéẻẽẹêềếểễệiìíỉĩịoòóỏõọôồốổỗộơờớởỡợuùúủũụưừứửữựyỳýỷỹỵdđAÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬEÈÉẺẼẸÊỀẾỂỄỆIÌÍỈĨỊOÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢUÙÚỦŨỤƯỪỨỬỮỰYỲÝỶỸỴDĐ!?,.-:()[]"

static var _running := false
static var _fast_mode := false
static var _progress_ratio: float = 0.0
static var _warmed_shaders: Dictionary = {}
static var _warmed_tex_ids: Dictionary = {}
static var _warmed_shader_ids: Dictionary = {}
static var _warmed_pm_keys: Dictionary = {}
static var _inline_shaders_warmed := false
static var _skeleton_and_hud_warmed := false
static var _gpu_particles_warmed := false
static var _cpu_textures_warmed := false
static var _vfx_textures_warmed := false
static var _opening_textures_warmed := false
static var _opening_audio_warmed := false
static var preloaded_scenes: Dictionary = {}
static var preloaded_assets: Dictionary = {}
static var _current_room_pinned: Dictionary = {}
static var _warmed_room_paths: Dictionary = {}
static var _all_sfx_warmed := false


static func clear_room_cache() -> void:
	_current_room_pinned.clear()


static func is_room_warmed(room_node: Node) -> bool:
	if not is_instance_valid(room_node):
		return true
	var sp := str(room_node.scene_file_path)
	return (not sp.is_empty()) and _warmed_room_paths.has(sp)


static func get_progress() -> float:
	return 1.0 if is_complete() else _progress_ratio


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
		4:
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
		_:
			# HorizontalSlash SwingSparks (Crowbar & Sword): Box + align_y + gravity + damping + scale_curve + color_ramp (ADD + local_coords)
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.emission_box_extents = Vector3(24.0, 32.0, 0.0)
			pm.particle_flag_align_y = true
			pm.direction = Vector3(0.78, 0.52, 0.0).normalized()
			pm.spread = 38.0
			pm.initial_velocity_min = 135.0
			pm.initial_velocity_max = 290.0
			pm.gravity = Vector3(0.0, 520.0, 0.0)
			pm.damping_min = 95.0
			pm.damping_max = 180.0
			pm.scale_min = 0.055
			pm.scale_max = 0.14
			pm.scale_curve = MAP1_VFX_ART.build_scale_curve([Vector2(0.0, 1.25), Vector2(0.45, 0.85), Vector2(1.0, 0.08)])
			pm.color_ramp = MAP1_VFX_ART.build_color_ramp(
				PackedColorArray([Color(1.0, 0.98, 0.88, 1.0), Color(1.0, 0.62, 0.18, 0.95), Color(0.88, 0.16, 0.14, 0.0)]),
				PackedFloat32Array([0.0, 0.38, 1.0])
			)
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


static func _yield_frame(tree: SceneTree, host: Node, layer: CanvasLayer = null) -> bool:
	await tree.process_frame
	if is_instance_valid(host) and host.is_inside_tree():
		return true
	if is_instance_valid(layer):
		layer.queue_free()
	_running = false
	return false

static func _make_shader_quad(sh: Shader) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = Vector2(2.0, 2.0)
	rect.size = Vector2(2.0, 2.0)
	rect.modulate = Color(1.0, 1.0, 1.0, 0.005)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	return rect

static func _make_shader_mesh(sh: Shader) -> MeshInstance2D:
	var mi := MeshInstance2D.new()
	mi.position = Vector2(4.0, 4.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(4.0, 4.0)
	mi.mesh = quad
	mi.modulate = Color(1.0, 1.0, 1.0, 0.005)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mi.material = mat
	return mi

static func _warm_nodes(tree: SceneTree, host: Node, layer: CanvasLayer, nodes: Array[Node], frames: int = 2) -> bool:
	for n in nodes:
		layer.add_child(n)
	for _f in range(frames):
		if not await _yield_frame(tree, host, layer):
			return false
	for n in nodes:
		if is_instance_valid(n):
			n.queue_free()
	return is_instance_valid(host) and host.is_inside_tree()

static func _report_progress(ratio: float, on_progress: Callable) -> void:
	_progress_ratio = maxf(_progress_ratio, clampf(ratio, 0.0, 1.0))
	if on_progress.is_valid():
		on_progress.call(_progress_ratio)


static func ensure_global_ready(host: Node, preload_opening := false, on_progress: Callable = Callable()) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(host):
		return
	var tree := host.get_tree()
	if tree == null:
		return
	_fast_mode = true
	if _running:
		while _running and is_instance_valid(host) and host.is_inside_tree():
			if on_progress.is_valid():
				on_progress.call(_progress_ratio)
			await tree.process_frame
	if not is_instance_valid(host) or not host.is_inside_tree():
		_fast_mode = false
		return
	var needs_opening_scenes := preload_opening and (
		not preloaded_scenes.has("res://scenes/main/main.tscn")
		or not preloaded_scenes.has("res://scenes/levels/hanoi_research/r01_hidden_sample.tscn")
	)
	if not is_complete() or needs_opening_scenes:
		await run_progressive(host, preload_opening, true, on_progress)
	_fast_mode = false
	_report_progress(1.0, on_progress)


static func run_progressive(host: Node, preload_opening := false, fast_mode := false, on_progress: Callable = Callable()) -> void:
	if _running or DisplayServer.get_name() == "headless" or not is_instance_valid(host):
		return
	var tree := host.get_tree()
	if tree == null:
		return
	_running = true
	if fast_mode:
		_fast_mode = true
	if not _fast_mode:
		for _i in range(2):
			if not await _yield_frame(tree, host):
				return

	# 1. Pre-bake procedural MapMaterialArt & ParticleFactory CPU textures
	if not _cpu_textures_warmed:
		MAP_MATERIAL_ART.warm_steel()
		PARTICLE_FACTORY.soft_texture()
		PARTICLE_FACTORY.glint_texture()
		PARTICLE_FACTORY.wisp_texture()
		if not _fast_mode and not await _yield_frame(tree, host): return
		MAP_MATERIAL_ART.bulkhead_texture()
		if not _fast_mode and not await _yield_frame(tree, host): return
		MAP_MATERIAL_ART.rail_texture()
		_cpu_textures_warmed = true
		_report_progress(0.08, on_progress)
		if not await _yield_frame(tree, host): return

	# 2. Pre-cache Map1 studio-baked VFX textures & Kenney sprites
	if not _vfx_textures_warmed:
		MAP1_VFX_ART.noise_multi(); MAP1_VFX_ART.cryo_puff()
		MAP1_VFX_ART.anamorphic_flare(); MAP1_VFX_ART.energy_ribbon()
		if not _fast_mode and not await _yield_frame(tree, host): return
		MAP1_VFX_ART.painted_lightning(); MAP1_VFX_ART.painted_emp_ring()
		MAP1_VFX_ART.painted_muzzle_blast(); MAP1_VFX_ART.painted_parry_flare()
		MAP1_VFX_ART.kenney_flare(); MAP1_VFX_ART.kenney_spark()
		MAP1_VFX_ART.kenney_light_soft(); MAP1_VFX_ART.kenney_light_cone()
		MAP1_VFX_ART.kenney_star(); MAP1_VFX_ART.kenney_trace()
		MAP1_VFX_ART.kenney_magic(); MAP1_VFX_ART.tex(MAP1_VFX_ART.PATH_KENNEY_SMOKE)
		_vfx_textures_warmed = true
		_report_progress(0.16, on_progress)
		if not await _yield_frame(tree, host): return

	# 3. Compile WebGL2 / OpenGL3 shaders (inline + Skeleton2D + HUD fonts + GPUParticles2D + textures + .gdshader)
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

		if not _inline_shaders_warmed:
			var in_nodes: Array[Node] = []
			for provider in INLINE_SHADER_PROVIDERS:
				var p_path: String = str(provider["path"])
				var scr: Script = ResourceLoader.load(p_path) as Script if ResourceLoader.exists(p_path) else null
				if scr == null:
					continue
				for m_name in provider["methods"]:
					if scr.has_method(m_name):
						var sh_res := scr.call(m_name) as Shader
						if sh_res != null:
							_warmed_shader_ids[sh_res.get_instance_id()] = true
							in_nodes.append(_make_shader_quad(sh_res))
			_inline_shaders_warmed = true
			_report_progress(0.22, on_progress)
			if not await _warm_nodes(tree, host, layer, in_nodes, 2):
				return

		if not _skeleton_and_hud_warmed:
			var skel_nodes: Array[Node] = [_build_skeleton_warmup_node()]
			for fsz in HUD_FONT_SIZES:
				var lbl := Label.new()
				lbl.text = HUD_FONT_WARMUP_TEXT
				lbl.position = Vector2(2.0, 2.0)
				lbl.modulate = Color(1.0, 1.0, 1.0, 0.005)
				lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				lbl.add_theme_font_size_override("font_size", fsz)
				skel_nodes.append(lbl)
			_skeleton_and_hud_warmed = true
			_report_progress(0.28, on_progress)
			if not await _warm_nodes(tree, host, layer, skel_nodes, 2):
				return

		if not _gpu_particles_warmed:
			for variant_idx in range(6):
				var gpu_p := GPUParticles2D.new()
				gpu_p.position = Vector2(4.0, 4.0)
				gpu_p.amount = 1; gpu_p.lifetime = 0.08; gpu_p.one_shot = true
				gpu_p.local_coords = variant_idx == 5
				gpu_p.modulate = Color(1.0, 1.0, 1.0, 0.005)
				gpu_p.texture = MAP1_VFX_ART.kenney_flare()
				gpu_p.material = MAP1_VFX_ART.additive_material() if (variant_idx % 2 == 0 or variant_idx == 5) else MAP1_VFX_ART.mix_material()
				gpu_p.process_material = _make_particle_variant(variant_idx)
				gpu_p.emitting = true
				if not await _warm_nodes(tree, host, layer, [gpu_p], 2):
					return
				_report_progress(0.28 + 0.10 * float(variant_idx + 1) / 6.0, on_progress)
			for dust_fx in [PARTICLE_FACTORY.run_dust(), PARTICLE_FACTORY.dust_burst(), PARTICLE_FACTORY.landing_sparks()]:
				dust_fx.position = Vector2(4.0, 4.0)
				dust_fx.modulate = Color(1.0, 1.0, 1.0, 0.005)
				layer.add_child(dust_fx)
				dust_fx.restart(); dust_fx.emitting = true
				for ch in dust_fx.get_children():
					if ch is GPUParticles2D:
						ch.restart(); ch.emitting = true
				var alive := await _yield_frame(tree, host, layer) and await _yield_frame(tree, host, layer)
				if is_instance_valid(dust_fx):
					dust_fx.queue_free()
				if not alive:
					return
			_gpu_particles_warmed = true
			_report_progress(0.42, on_progress)

		if not _opening_textures_warmed:
			var gpu_textures: Array[Texture2D] = [
				MAP1_VFX_ART.APPROVED_ATLAS, MAP1_VFX_ART.MOTION_ATLAS,
				MAP1_VFX_ART.CYBER_ARC_ATLAS, MAP1_VFX_ART.USER_ARC_ATLAS,
				MAP1_VFX_ART.noise_multi(), MAP1_VFX_ART.cryo_puff(),
				MAP1_VFX_ART.anamorphic_flare(), MAP1_VFX_ART.energy_ribbon(),
				MAP1_VFX_ART.painted_lightning(), MAP1_VFX_ART.painted_emp_ring(),
				MAP1_VFX_ART.painted_muzzle_blast(), MAP1_VFX_ART.painted_parry_flare(),
				MAP1_VFX_ART.kenney_flare(), MAP1_VFX_ART.kenney_spark(),
				MAP1_VFX_ART.kenney_light_soft(), MAP1_VFX_ART.kenney_light_cone(),
				MAP1_VFX_ART.kenney_star(), MAP1_VFX_ART.kenney_trace(),
				MAP1_VFX_ART.kenney_magic(),
			]
			var load_step := 0
			for tpath in OPENING_TEXTURE_PATHS:
				if ResourceLoader.exists(tpath):
					var t := ResourceLoader.load(tpath) as Texture2D
					if t != null:
						preloaded_assets[tpath] = t
						gpu_textures.append(t)
						if tpath in PICKUP_CROP_TEXTURE_PATHS:
							PICKUP_ART.precompute_crop_rect(t)
				load_step += 1
				if not _fast_mode or (load_step % 4 == 0):
					if not await _yield_frame(tree, host, layer):
						return
			var tidx := 0
			while tidx < gpu_textures.size():
				var tex_batch := 6 if _fast_mode else (2 if preload_opening else 1)
				var tnodes: Array[Node] = []
				for j in range(tidx, mini(tidx + tex_batch, gpu_textures.size())):
					var tx := gpu_textures[j]
					if tx == null: continue
					_warmed_tex_ids[tx.get_instance_id()] = true
					var tr := TextureRect.new()
					tr.texture = tx; tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tr.position = Vector2(2.0, 2.0); tr.size = Vector2(4.0, 4.0)
					tr.modulate = Color(1.0, 1.0, 1.0, 0.005)
					tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
					tnodes.append(tr)
				tidx += tex_batch
				_report_progress(0.42 + 0.18 * (float(mini(tidx, gpu_textures.size())) / maxf(1.0, float(gpu_textures.size()))), on_progress)
				if not await _warm_nodes(tree, host, layer, tnodes, 1):
					return
			_opening_textures_warmed = true

		var sidx := 0
		while sidx < pending.size():
			var shader_batch := 4 if _fast_mode else (2 if preload_opening else 1)
			var batch_nodes: Array[Node] = []
			for i in range(sidx, mini(sidx + shader_batch, pending.size())):
				var path := pending[i]
				var sh := ResourceLoader.load(path) as Shader
				_warmed_shaders[path] = true
				if sh != null:
					_warmed_shader_ids[sh.get_instance_id()] = true
					batch_nodes.append(_make_shader_quad(sh))
					if path in MESH_WEB_SHADERS:
						batch_nodes.append(_make_shader_mesh(sh))
			sidx += shader_batch
			_report_progress(0.60 + 0.28 * (float(mini(sidx, pending.size())) / maxf(1.0, float(pending.size()))), on_progress)
			if not await _warm_nodes(tree, host, layer, batch_nodes, 2):
				return

		if is_instance_valid(layer):
			layer.queue_free()

	# 4. Preload Lab BGM, Ambience & core movement/combat SFX into GameAudio._cache
	if not _opening_audio_warmed:
		var gm := host.get_node_or_null("/root/GameManager")
		var ga: Node = gm.call("_ensure_game_audio") if (gm != null and gm.has_method("_ensure_game_audio")) else null
		for apath in OPENING_AUDIO_PATHS:
			if not is_instance_valid(host) or not host.is_inside_tree():
				_running = false
				return
			if ga != null and ga.has_method("preload_track"):
				ga.call("preload_track", apath.trim_prefix("res://assets/audio/"), true)
			elif ResourceLoader.exists(apath) and not preloaded_assets.has(apath):
				preloaded_assets[apath] = ResourceLoader.load(apath)
			if not _fast_mode:
				await tree.process_frame
		if ga != null and ga.has_method("preload_cue"):
			var c_idx := 0
			for cue_key in CORE_SFX_CUES:
				if not is_instance_valid(host) or not host.is_inside_tree():
					_running = false
					return
				ga.call("preload_cue", cue_key)
				c_idx += 1
				if not _fast_mode or (c_idx % 4 == 0):
					await tree.process_frame
		_opening_audio_warmed = true
		_report_progress(0.93, on_progress)

	# 5. On Main Menu idle time (or fast_mode before start), preload main.tscn, R01, and R02
	if preload_opening:
		var scene_list := [
			"res://scenes/main/main.tscn",
			"res://scenes/levels/hanoi_research/r01_hidden_sample.tscn",
			"res://scenes/levels/hanoi_research/r02_analysis_lab.tscn",
		]
		for sc_i in range(scene_list.size()):
			var scene_path: String = scene_list[sc_i]
			if not is_instance_valid(host) or not host.is_inside_tree():
				_running = false
				return
			if not preloaded_scenes.has(scene_path) and ResourceLoader.exists(scene_path):
				preloaded_scenes[scene_path] = ResourceLoader.load(scene_path)
				_report_progress(0.93 + 0.07 * float(sc_i + 1) / float(scene_list.size()), on_progress)
				await tree.process_frame
	_report_progress(1.0, on_progress)
	_running = false


static func _collect_texture(tex: Texture2D, out_tex: Array[Texture2D], local_seen: Dictionary) -> void:
	if tex == null:
		return
	var rpath := tex.resource_path
	if "/assets/items/" in rpath:
		PICKUP_ART.precompute_crop_rect(tex)
	var id := tex.get_instance_id()
	if _warmed_tex_ids.has(id) or local_seen.has(id):
		return
	local_seen[id] = true
	out_tex.append(tex)


static func _strip_dep_path(raw_dep: String) -> String:
	var idx := raw_dep.rfind("::")
	return raw_dep.substr(idx + 2) if idx >= 0 else raw_dep


static func _collect_scene_dependencies(
	root_scene_path: String,
	out_tex: Array[Texture2D],
	out_sh: Array[Shader],
	out_audio: Array[String],
	seen_tex: Dictionary,
	seen_sh: Dictionary,
	room_pinned: Dictionary
) -> void:
	if root_scene_path.is_empty() or not ResourceLoader.exists(root_scene_path):
		return
	var visited: Dictionary = {root_scene_path: true}
	var queue: Array[Dictionary] = [{"path": root_scene_path, "depth": 0}]
	while not queue.is_empty():
		var item: Dictionary = queue.pop_front()
		var cur_path: String = str(item["path"])
		var depth: int = int(item["depth"])
		if depth > 4:
			continue
		for raw_dep in ResourceLoader.get_dependencies(cur_path):
			var dep := _strip_dep_path(str(raw_dep))
			if dep.is_empty() or visited.has(dep) or not dep.begins_with("res://"):
				continue
			visited[dep] = true
			var low := dep.to_lower()
			if low.ends_with(".png") or low.ends_with(".webp") or low.ends_with(".svg") or low.ends_with(".jpg") or low.ends_with(".jpeg"):
				if ResourceLoader.exists(dep):
					var tx := ResourceLoader.load(dep) as Texture2D
					if tx != null:
						room_pinned[dep] = tx
						_collect_texture(tx, out_tex, seen_tex)
			elif low.ends_with(".gdshader"):
				if ResourceLoader.exists(dep):
					var sh := ResourceLoader.load(dep) as Shader
					if sh != null:
						room_pinned[dep] = sh
						_collect_shader(sh, out_sh, seen_sh)
			elif low.ends_with(".ogg") or low.ends_with(".mp3") or low.ends_with(".wav"):
				if ResourceLoader.exists(dep) and not out_audio.has(dep):
					out_audio.append(dep)
			elif low.ends_with(".tscn") or low.ends_with(".scn") or low.ends_with(".tres") or low.ends_with(".res") or low.ends_with(".gd"):
				if depth < 4:
					queue.append({"path": dep, "depth": depth + 1})
				if low.ends_with(".tscn") and ResourceLoader.exists(dep):
					var sub_ps := ResourceLoader.load(dep)
					if sub_ps != null:
						room_pinned[dep] = sub_ps


static func _collect_room_zone_audio(room_node: Node, out_audio: Array[String]) -> void:
	var rid := str(room_node.get("room_id")) if "room_id" in room_node else ""
	var sp := str(room_node.scene_file_path)
	var tracks: Array[String] = []
	if rid in ["BOSS", "Hanoi_MiniBoss1", "Mini_Boss_1", "MiniBoss1", "Hanoi_R03_HTC", "R03_HTC", "M7_Boss", "Hanoi_R05", "Danang_R09"] or "boss" in sp.to_lower():
		tracks.append("res://assets/audio/gameplay/music_boss.ogg")
		tracks.append("res://assets/audio/gameplay/ambient_lab.ogg")
	if rid == "Town" or "/city/" in sp or rid.begins_with("Danang_") or "/danang_coastal/" in sp:
		tracks.append("res://assets/audio/gameplay/music_city.ogg")
		tracks.append("res://assets/audio/gameplay/ambient_city.ogg")
	if rid.begins_with("Hanoi_") or "/hanoi_research/" in sp or rid.begins_with("Trial_") or "/skill_trials/" in sp:
		tracks.append("res://assets/audio/gameplay/music_lab.mp3")
		tracks.append("res://assets/audio/gameplay/ambient_lab.ogg")
	for t in tracks:
		if ResourceLoader.exists(t) and not out_audio.has(t):
			out_audio.append(t)


static func _collect_shader(sh: Shader, out_sh: Array[Shader], local_seen: Dictionary) -> void:
	if sh == null:
		return
	var id := sh.get_instance_id()
	if _warmed_shader_ids.has(id) or local_seen.has(id):
		return
	local_seen[id] = true
	out_sh.append(sh)


static func _collect_material(mat: Material, out_tex: Array[Texture2D], out_sh: Array[Shader], seen_tex: Dictionary, seen_sh: Dictionary) -> void:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if sm.shader != null:
			_collect_shader(sm.shader, out_sh, seen_sh)
			for u in sm.shader.get_shader_uniform_list():
				if int(u.get("type", 0)) == TYPE_OBJECT:
					var val: Variant = sm.get_shader_parameter(str(u.get("name", "")))
					if val is Texture2D:
						_collect_texture(val as Texture2D, out_tex, seen_tex)


static func _pm_signature(pm: ParticleProcessMaterial, mat: Material) -> String:
	var blend_tag := "add" if (mat is CanvasItemMaterial and (mat as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD) else "mix"
	return "%d_%d_%d_%d_%d_%d_%s" % [
		pm.emission_shape,
		1 if pm.particle_flag_align_y else 0,
		1 if pm.scale_curve != null else 0,
		1 if pm.color_ramp != null else 0,
		1 if (pm.damping_max > 0.0 or pm.damping_min > 0.0) else 0,
		1 if (pm.angular_velocity_min != 0.0 or pm.angular_velocity_max != 0.0) else 0,
		blend_tag,
	]


## Pre-uploads EVERY un-warmed Texture2D, compiles every un-warmed Shader, warms every unique
## GPUParticles2D process material, precomputes item crop rects, and preloads all room audio/BGM/SFX
## across BOTH the recursive scene dependency graph AND the live room tree behind the transition curtain
## so EVERY room (R01..R10, City, Bosses, Trials) enters with 100% of its assets resident.
static func warm_room_assets(host: Node, room_node: Node, extra_roots: Array[Node] = [], on_progress: Callable = Callable()) -> int:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(host) or not is_instance_valid(room_node):
		return 0
	var tree := host.get_tree()
	if tree == null:
		return 0

	var textures: Array[Texture2D] = []
	var shaders: Array[Shader] = []
	var audio_paths: Array[String] = []
	var particle_samples: Array[Dictionary] = []
	var seen_tex: Dictionary = {}
	var seen_sh: Dictionary = {}
	var seen_pm: Dictionary = {}
	var room_pinned: Dictionary = {}
	var room_scene_path := str(room_node.scene_file_path)

	# 1. Recursive scene dependency graph (catches preload/const textures, sub-scenes, shaders, audio)
	_collect_scene_dependencies(room_scene_path, textures, shaders, audio_paths, seen_tex, seen_sh, room_pinned)
	_collect_room_zone_audio(room_node, audio_paths)

	# 2. Live scene-tree scan (catches runtime VFX adapters, dynamic SpriteFrames, script exports & uniforms)
	var roots: Array[Node] = [room_node]
	for er in extra_roots:
		if is_instance_valid(er):
			roots.append(er)

	var stack: Array[Node] = []
	for r in roots:
		stack.append(r)

	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if not is_instance_valid(n):
			continue
		for ci in range(n.get_child_count()):
			stack.append(n.get_child(ci))

		if n is CanvasItem:
			var ci_node := n as CanvasItem
			if ci_node.material != null:
				_collect_material(ci_node.material, textures, shaders, seen_tex, seen_sh)
		if n is Sprite2D:
			_collect_texture((n as Sprite2D).texture, textures, seen_tex)
		elif n is TextureRect:
			_collect_texture((n as TextureRect).texture, textures, seen_tex)
		elif n is Polygon2D:
			_collect_texture((n as Polygon2D).texture, textures, seen_tex)
		elif n is Line2D:
			_collect_texture((n as Line2D).texture, textures, seen_tex)
		elif n is NinePatchRect:
			_collect_texture((n as NinePatchRect).texture, textures, seen_tex)
		elif n is PointLight2D:
			_collect_texture((n as PointLight2D).texture, textures, seen_tex)
		elif n is AnimatedSprite2D:
			var sf: SpriteFrames = (n as AnimatedSprite2D).sprite_frames
			if sf != null:
				for anim_name in sf.get_animation_names():
					for fi in range(sf.get_frame_count(anim_name)):
						_collect_texture(sf.get_frame_texture(anim_name, fi), textures, seen_tex)
		elif n is TileMapLayer:
			var ts: TileSet = (n as TileMapLayer).tile_set
			if ts != null:
				for si in range(ts.get_source_count()):
					var src := ts.get_source(ts.get_source_id(si))
					if src is TileSetAtlasSource:
						_collect_texture((src as TileSetAtlasSource).texture, textures, seen_tex)
		elif n is GPUParticles2D:
			var gp := n as GPUParticles2D
			_collect_texture(gp.texture, textures, seen_tex)
			if gp.process_material is ParticleProcessMaterial:
				var pm := gp.process_material as ParticleProcessMaterial
				var sig := _pm_signature(pm, gp.material)
				if not _warmed_pm_keys.has(sig) and not seen_pm.has(sig):
					seen_pm[sig] = true
					particle_samples.append({"sig": sig, "pm": pm, "tex": gp.texture, "mat": gp.material})
		elif n is CPUParticles2D:
			_collect_texture((n as CPUParticles2D).texture, textures, seen_tex)
		elif n is MeshInstance2D:
			_collect_texture((n as MeshInstance2D).texture, textures, seen_tex)

		# Catch ALL exported/script Texture2D properties + dynamic pickup texture paths (e.g. MemoryChipPickup evolved sprites)
		if n.get_script() != null:
			for prop_info in n.get_property_list():
				if int(prop_info.get("type", 0)) == TYPE_OBJECT and str(prop_info.get("class_name", "")) == "Texture2D":
					var pval: Variant = n.get(str(prop_info.get("name", "")))
					if pval is Texture2D:
						_collect_texture(pval as Texture2D, textures, seen_tex)
			for str_prop in ["item_texture_path", "evolved_texture_path"]:
				if str_prop in n:
					var dp := str(n.get(str_prop))
					if dp.begins_with("res://") and ResourceLoader.exists(dp):
						var dt := ResourceLoader.load(dp) as Texture2D
						if dt != null:
							room_pinned[dp] = dt
							_collect_texture(dt, textures, seen_tex)
			if "dialogue_title" in n and "use_showcase_and_kcc" in n:
				var dtitle := str(n.get("dialogue_title"))
				for extra_evo in [
					"res://assets/items/s2_chip_pixel.png" if dtitle.contains("S2") else "",
					"res://assets/items/s3_chip_pixel.png" if dtitle.contains("S3") else "",
				]:
					if not extra_evo.is_empty() and ResourceLoader.exists(extra_evo):
						var et := ResourceLoader.load(extra_evo) as Texture2D
						if et != null:
							room_pinned[extra_evo] = et
							_collect_texture(et, textures, seen_tex)

	# Keep current room's dependency resources pinned while in this room (frees previous room cleanly)
	if not room_pinned.is_empty():
		_current_room_pinned = room_pinned

	# 3. Preload room zone BGM/ambience & all GameAudio SFX cues into GameAudio._cache
	var gm := host.get_node_or_null("/root/GameManager")
	var ga: Node = gm.call("_ensure_game_audio") if (gm != null and gm.has_method("_ensure_game_audio")) else null
	var pending_cues: Array[String] = []
	if ga != null and not _all_sfx_warmed:
		var cues_dict: Variant = ga.get("CUES")
		if cues_dict is Dictionary:
			for ck in (cues_dict as Dictionary).keys():
				pending_cues.append(str(ck))

	var total_items := textures.size() + shaders.size() + particle_samples.size() + audio_paths.size() + pending_cues.size()
	if total_items == 0:
		if not room_scene_path.is_empty():
			_warmed_room_paths[room_scene_path] = true
		if on_progress.is_valid():
			on_progress.call(1.0)
		return 0

	var done_items := 0

	# Preload audio streams (BGM + Ambience + all gameplay/boss/monster SFX cues)
	for ap in audio_paths:
		if not is_instance_valid(host) or not host.is_inside_tree():
			return done_items
		if ga != null and ga.has_method("preload_track") and ap.begins_with("res://assets/audio/"):
			ga.call("preload_track", ap.trim_prefix("res://assets/audio/"), true)
		elif ResourceLoader.exists(ap):
			room_pinned[ap] = ResourceLoader.load(ap)
		done_items += 1
		if on_progress.is_valid():
			on_progress.call(float(done_items) / float(total_items))
	if not pending_cues.is_empty() and ga != null and ga.has_method("preload_cue"):
		for ci in range(pending_cues.size()):
			if not is_instance_valid(host) or not host.is_inside_tree():
				return done_items
			ga.call("preload_cue", pending_cues[ci])
			done_items += 1
			if ci % 6 == 5:
				if on_progress.is_valid():
					on_progress.call(float(done_items) / float(total_items))
				await tree.process_frame
		_all_sfx_warmed = true

	var needs_gpu := (not textures.is_empty()) or (not shaders.is_empty()) or (not particle_samples.is_empty())
	if needs_gpu:
		var layer := CanvasLayer.new()
		layer.name = "RoomAssetWarmupLayer"
		layer.layer = -100
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(layer)

		# Upload all room textures in fast batches of 6 per frame
		for tidx in range(0, textures.size(), 6):
			var tnodes: Array[Node] = []
			for j in range(tidx, mini(tidx + 6, textures.size())):
				var tx := textures[j]
				_warmed_tex_ids[tx.get_instance_id()] = true
				var tr := TextureRect.new()
				tr.texture = tx
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.position = Vector2(2.0, 2.0)
				tr.size = Vector2(4.0, 4.0)
				tr.modulate = Color(1.0, 1.0, 1.0, 0.005)
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tnodes.append(tr)
				done_items += 1
			if on_progress.is_valid():
				on_progress.call(float(done_items) / float(total_items))
			if not await _warm_nodes(tree, host, layer, tnodes, 1):
				return done_items

		# Compile any un-warmed room shaders in batches of 4 (including MeshInstance2D variants)
		for sidx in range(0, shaders.size(), 4):
			var snodes: Array[Node] = []
			for j in range(sidx, mini(sidx + 4, shaders.size())):
				var sh := shaders[j]
				_warmed_shader_ids[sh.get_instance_id()] = true
				snodes.append(_make_shader_quad(sh))
				if sh.resource_path in MESH_WEB_SHADERS:
					snodes.append(_make_shader_mesh(sh))
				done_items += 1
			if on_progress.is_valid():
				on_progress.call(float(done_items) / float(total_items))
			if not await _warm_nodes(tree, host, layer, snodes, 2):
				return done_items

		# Warm any unique room GPUParticles2D process materials
		for sample in particle_samples:
			_warmed_pm_keys[sample["sig"]] = true
			var p_clone := GPUParticles2D.new()
			p_clone.position = Vector2(4.0, 4.0)
			p_clone.amount = 1
			p_clone.lifetime = 0.06
			p_clone.one_shot = true
			p_clone.modulate = Color(1.0, 1.0, 1.0, 0.005)
			p_clone.texture = sample["tex"] if sample["tex"] != null else MAP1_VFX_ART.kenney_flare()
			p_clone.material = sample["mat"]
			p_clone.process_material = sample["pm"]
			p_clone.emitting = true
			done_items += 1
			if on_progress.is_valid():
				on_progress.call(float(done_items) / float(total_items))
			if not await _warm_nodes(tree, host, layer, [p_clone], 2):
				return done_items

		if is_instance_valid(layer):
			layer.queue_free()

	if not room_scene_path.is_empty():
		_warmed_room_paths[room_scene_path] = true
	if on_progress.is_valid():
		on_progress.call(1.0)
	return total_items

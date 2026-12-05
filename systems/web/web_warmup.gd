extends RefCounted
## Progressive WebGL2 warmup: spreads shader compilation, GPUParticles2D pipeline setup,
## procedural surface texture baking, and initial scene loading across Main Menu idle frames
## so entering any gameplay room on Web has minimal first-entry hitching.

const MAP_MATERIAL_ART := preload("res://scenes/world/map_material_art.gd")
const MAP1_VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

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

static var _warmed_shaders: Dictionary = {}
static var _gpu_particles_warmed := false
static var _cpu_textures_warmed := false
static var _vfx_textures_warmed := false
static var preloaded_scenes: Dictionary = {}


static func is_complete() -> bool:
	return _gpu_particles_warmed and _cpu_textures_warmed and _vfx_textures_warmed and _warmed_shaders.size() >= ALL_WEB_SHADERS.size()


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

	# 1. Pre-bake procedural MapMaterialArt textures (avoids 15k GDScript set_pixel stall on room 1)
	if not _cpu_textures_warmed:
		MAP_MATERIAL_ART.warm_steel()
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

	# 2. Pre-cache Map1 studio-baked VFX textures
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
		MAP1_VFX_ART.tex(MAP1_VFX_ART.PATH_KENNEY_SMOKE)
		_vfx_textures_warmed = true
		await tree.process_frame
		if not is_instance_valid(host) or not host.is_inside_tree():
			return

	# 3. Compile WebGL2 shaders progressively in tiny batches (3 per frame) so UI stays responsive
	var pending: Array[String] = []
	for sp in ALL_WEB_SHADERS:
		if not _warmed_shaders.has(sp) and ResourceLoader.exists(sp):
			pending.append(sp)

	if not pending.is_empty() or not _gpu_particles_warmed:
		var layer := CanvasLayer.new()
		layer.name = "WebShaderWarmupLayer"
		layer.layer = -100
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(layer)

		if not _gpu_particles_warmed:
			var gpu_p := GPUParticles2D.new()
			gpu_p.position = Vector2(4.0, 4.0)
			gpu_p.amount = 1
			gpu_p.lifetime = 0.08
			gpu_p.one_shot = true
			gpu_p.modulate = Color(1.0, 1.0, 1.0, 0.005)
			gpu_p.process_material = ParticleProcessMaterial.new()
			gpu_p.emitting = true
			layer.add_child(gpu_p)
			_gpu_particles_warmed = true
			await tree.process_frame
			if not is_instance_valid(host) or not host.is_inside_tree():
				if is_instance_valid(layer):
					layer.queue_free()
				return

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

	# 4. On Main Menu idle time, preload main.tscn and Hanoi_R01 so clicking START is snappy
	if preload_opening:
		for scene_path in [
			"res://scenes/main/main.tscn",
			"res://scenes/levels/hanoi_research/r01_hidden_sample.tscn",
		]:
			if not is_instance_valid(host) or not host.is_inside_tree():
				return
			if not preloaded_scenes.has(scene_path) and ResourceLoader.exists(scene_path):
				preloaded_scenes[scene_path] = ResourceLoader.load(scene_path)
				await tree.process_frame

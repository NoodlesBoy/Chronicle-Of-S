extends RefCounted
## Central Textured VFX Art & GPUParticles2D Factory for Map 1.
## Draws ONLY painted atlases, 48-frame lightning flipbooks, Kenney CC0 sprites,
## and studio-baked noise/flares — NEVER raw vector lines/circles.

const APPROVED_ATLAS: Texture2D = preload("res://assets/vfx/world/medusam_approved_vfx.png")
const MOTION_ATLAS: Texture2D = preload("res://assets/vfx/world/medusam_motion_frames.png")
const CYBER_ARC_ATLAS: Texture2D = preload("res://assets/vfx/environment/approved_flow/cyber_arc.png")
const USER_ARC_ATLAS: Texture2D = preload("res://assets/vfx/environment/user_lightning_preview/user_cyber_soft.png")

const PATH_NOISE_MULTI := "res://assets/vfx/studio_baked/vfx_multi_noise_512.png"
const PATH_CRYO_PUFF := "res://assets/vfx/studio_baked/cryo_mist_puff_256.png"
const PATH_ANAMORPHIC_FLARE := "res://assets/vfx/studio_baked/anamorphic_flare_256x128.png"
const PATH_ENERGY_RIBBON := "res://assets/vfx/studio_baked/tapered_energy_ribbon_256x64.png"
const PATH_PAINTED_LIGHTNING := "res://assets/vfx/studio_baked/taopunk_lightning_arc_512.png"
const PATH_PAINTED_EMP_RING := "res://assets/vfx/studio_baked/emp_shock_ring_512.png"
const PATH_PAINTED_MUZZLE_BLAST := "res://assets/vfx/studio_baked/plasma_muzzle_blast_512.png"
const PATH_PAINTED_PARRY_FLARE := "res://assets/vfx/studio_baked/parry_katana_flare_512.png"

const PATH_KENNEY_SPARK := "res://addons/kenney_particle_pack/spark_05.png"
const PATH_KENNEY_FLARE := "res://addons/kenney_particle_pack/flare_01.png"
const PATH_KENNEY_LIGHT_SOFT := "res://addons/kenney_particle_pack/light_01.png"
const PATH_KENNEY_LIGHT_CONE := "res://addons/kenney_particle_pack/light_02.png"
const PATH_KENNEY_SMOKE := "res://addons/kenney_particle_pack/smoke_07.png"
const PATH_KENNEY_STAR := "res://addons/kenney_particle_pack/star_07.png"
const PATH_KENNEY_TRACE := "res://addons/kenney_particle_pack/trace_06.png"
const PATH_KENNEY_MAGIC := "res://addons/kenney_particle_pack/magic_05.png"

const CELL_384 := Vector2(384.0, 192.0)
const ARC_GRID := Vector2i(8, 6)
const ARC_CELL := Vector2(260.0, 132.0) # 256x128 + 4px gutter

static var _tex_cache: Dictionary = {}
static var _add_mat: CanvasItemMaterial
static var _mix_mat: CanvasItemMaterial


## Resilient texture loader: uses ResourceLoader when imported, or direct ImageTexture fallback
## so newly baked/installed PNGs work 100% reliably even while another Editor instance is open.
static func tex(res_path: String, mipmaps := true) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path]
	var loaded: Texture2D = null
	if ResourceLoader.exists(res_path):
		loaded = ResourceLoader.load(res_path) as Texture2D
	if loaded == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				if mipmaps:
					img.generate_mipmaps()
				loaded = ImageTexture.create_from_image(img)
	if loaded != null:
		_tex_cache[res_path] = loaded
	return loaded


static func noise_multi() -> Texture2D:
	return tex(PATH_NOISE_MULTI, true)

static func cryo_puff() -> Texture2D:
	return tex(PATH_CRYO_PUFF, true)

static func anamorphic_flare() -> Texture2D:
	return tex(PATH_ANAMORPHIC_FLARE, true)

static func energy_ribbon() -> Texture2D:
	return tex(PATH_ENERGY_RIBBON, true)

static func painted_lightning() -> Texture2D:
	return tex(PATH_PAINTED_LIGHTNING, true)

static func painted_emp_ring() -> Texture2D:
	return tex(PATH_PAINTED_EMP_RING, true)

static func painted_muzzle_blast() -> Texture2D:
	return tex(PATH_PAINTED_MUZZLE_BLAST, true)

static func painted_parry_flare() -> Texture2D:
	return tex(PATH_PAINTED_PARRY_FLARE, true)

static func kenney_spark() -> Texture2D:
	return tex(PATH_KENNEY_SPARK, true)

static func kenney_flare() -> Texture2D:
	return tex(PATH_KENNEY_FLARE, true)

static func kenney_light_soft() -> Texture2D:
	return tex(PATH_KENNEY_LIGHT_SOFT, true)

static func kenney_light_cone() -> Texture2D:
	return tex(PATH_KENNEY_LIGHT_CONE, true)

static func kenney_star() -> Texture2D:
	return tex(PATH_KENNEY_STAR, true)

static func kenney_trace() -> Texture2D:
	return tex(PATH_KENNEY_TRACE, true)

static func kenney_magic() -> Texture2D:
	return tex(PATH_KENNEY_MAGIC, true)


static func additive_material() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _add_mat


static func mix_material() -> CanvasItemMaterial:
	if _mix_mat == null:
		_mix_mat = CanvasItemMaterial.new()
		_mix_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
		_mix_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _mix_mat


## Draw a frame from the 48-frame painted branching lightning flipbook (cyber_arc.png or user_cyber_soft.png)
static func draw_lightning_arc(canvas: CanvasItem, from_pt: Vector2, to_pt: Vector2, thickness: float, tint: Color, alpha: float, frame_idx: int, soft_variant := false) -> void:
	if alpha <= 0.004:
		return
	var span := to_pt - from_pt
	var len := span.length()
	if len < 2.0:
		return
	var atlas: Texture2D = USER_ARC_ATLAS if soft_variant else CYBER_ARC_ATLAS
	var idx := posmod(frame_idx, 44) + 2
	var gx := idx % ARC_GRID.x
	var gy := idx / ARC_GRID.x
	var src := Rect2(Vector2(float(gx) * ARC_CELL.x + 2.0, float(gy) * ARC_CELL.y + 2.0), Vector2(256.0, 128.0))
	var mid := (from_pt + to_pt) * 0.5
	canvas.draw_set_transform(mid, span.angle(), Vector2.ONE)
	var dst := Rect2(Vector2(-len * 0.56, -thickness * 0.5), Vector2(len * 1.12, thickness))
	canvas.draw_texture_rect_region(atlas, dst, src, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw a painted frame from medusam_motion_frames.png (track 0=dust wave, 1=violet plasma, 2=golden lightning)
static func draw_motion_frame(canvas: CanvasItem, anchor: Vector2, direction: Vector2, reach: float, height: float, track: int, frame: int, tint: Color, alpha: float) -> void:
	if alpha <= 0.004 or reach <= 1.0:
		return
	var f := clampi(frame, 0, 3)
	var t := clampi(track, 0, 2)
	var src := Rect2(Vector2(float(f) * CELL_384.x, float(t) * CELL_384.y), CELL_384)
	canvas.draw_set_transform(anchor, direction.angle(), Vector2.ONE)
	var dst := Rect2(Vector2(-reach, -height * 0.5), Vector2(reach, height))
	canvas.draw_texture_rect_region(MOTION_ATLAS, dst, src, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw a painted cell from medusam_approved_vfx.png (0,1=cyan blast, 2=dark smoke, 4=gold slash burst, 5=cyan spear, 6,7=blue-cyan thrust)
static func draw_approved_cell(canvas: CanvasItem, anchor: Vector2, direction: Vector2, reach: float, height: float, cell_idx: int, tint: Color, alpha: float, centered := false) -> void:
	if alpha <= 0.004 or reach <= 1.0:
		return
	var cx := posmod(cell_idx, 3)
	var cy := clampi(cell_idx / 3, 0, 2)
	var src := Rect2(Vector2(float(cx) * CELL_384.x, float(cy) * CELL_384.y), CELL_384)
	canvas.draw_set_transform(anchor, direction.angle(), Vector2.ONE)
	var dst := Rect2(Vector2(-reach * 0.5, -height * 0.5), Vector2(reach, height)) if centered else Rect2(Vector2(-reach, -height * 0.5), Vector2(reach, height))
	canvas.draw_texture_rect_region(APPROVED_ATLAS, dst, src, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw anamorphic optical flare / soft light spill
static func draw_optical_flare(canvas: CanvasItem, center: Vector2, size: Vector2, angle: float, tint: Color, alpha: float) -> void:
	if alpha <= 0.004:
		return
	var tx := anamorphic_flare()
	if tx == null:
		return
	canvas.draw_set_transform(center, angle, Vector2.ONE)
	canvas.draw_texture_rect(tx, Rect2(-size * 0.5, size), false, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw soft radial light pool using Kenney light cookie
static func draw_soft_light(canvas: CanvasItem, center: Vector2, size: Vector2, tint: Color, alpha: float) -> void:
	if alpha <= 0.004:
		return
	var tx := kenney_light_soft()
	if tx == null:
		return
	canvas.draw_texture_rect(tx, Rect2(center - size * 0.5, size), false, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))


## Draw hand-painted Taopunk branching lightning bolt between two points
static func draw_painted_bolt(canvas: CanvasItem, from_pt: Vector2, to_pt: Vector2, thickness: float, tint: Color, alpha: float, flip_v := false) -> void:
	if alpha <= 0.004:
		return
	var span := to_pt - from_pt
	var len := span.length()
	if len < 2.0:
		return
	var tx := painted_lightning()
	if tx == null:
		return
	var mid := (from_pt + to_pt) * 0.5
	canvas.draw_set_transform(mid, span.angle(), Vector2(1.0, -1.0 if flip_v else 1.0))
	canvas.draw_texture_rect(tx, Rect2(Vector2(-len * 0.55, -thickness * 0.5), Vector2(len * 1.10, thickness)), false, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw hand-painted EMP electric shock ring
static func draw_emp_ring(canvas: CanvasItem, center: Vector2, radius: float, rot: float, tint: Color, alpha: float) -> void:
	if alpha <= 0.004 or radius <= 1.0:
		return
	var tx := painted_emp_ring()
	if tx == null:
		return
	var d := radius * 2.55
	canvas.draw_set_transform(center, rot, Vector2.ONE)
	canvas.draw_texture_rect(tx, Rect2(Vector2(-d * 0.5, -d * 0.5), Vector2(d, d)), false, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw hand-painted directional plasma muzzle / impact burst (fires along +direction from origin)
static func draw_muzzle_blast(canvas: CanvasItem, origin: Vector2, direction: Vector2, length: float, width: float, tint: Color, alpha: float) -> void:
	if alpha <= 0.004 or length <= 1.0:
		return
	var tx := painted_muzzle_blast()
	if tx == null:
		return
	canvas.draw_set_transform(origin, direction.angle(), Vector2.ONE)
	canvas.draw_texture_rect(tx, Rect2(Vector2(-length * 0.18, -width * 0.5), Vector2(length, width)), false, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw hand-painted Nine Sols katana parry / deflection star-flare
static func draw_parry_star(canvas: CanvasItem, center: Vector2, size: float, rot: float, tint: Color, alpha: float) -> void:
	if alpha <= 0.004 or size <= 1.0:
		return
	var tx := painted_parry_flare()
	if tx == null:
		return
	canvas.draw_set_transform(center, rot, Vector2.ONE)
	canvas.draw_texture_rect(tx, Rect2(Vector2(-size * 0.5, -size * 0.5), Vector2(size, size)), false, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draw textured tapered energy beam / trail segment (zero flat draw_line)
static func draw_energy_beam(canvas: CanvasItem, from_pt: Vector2, to_pt: Vector2, width: float, tint: Color, alpha: float) -> void:
	if alpha <= 0.004:
		return
	var span := to_pt - from_pt
	var len := span.length()
	if len < 1.5:
		return
	var tx := energy_ribbon()
	if tx == null:
		return
	var mid := (from_pt + to_pt) * 0.5
	canvas.draw_set_transform(mid, span.angle(), Vector2.ONE)
	canvas.draw_texture_rect(tx, Rect2(Vector2(-len * 0.54, -width * 0.5), Vector2(len * 1.08, width)), false, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func build_scale_curve(pts: Array[Vector2]) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 2.5
	for p in pts:
		c.add_point(p)
	var ct := CurveTexture.new()
	ct.curve = c
	return ct


static func build_color_ramp(colors: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = offsets
	g.colors = colors
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt


## Build a real textured GPUParticles2D emitter for billowy cryogenic mist / hydraulic steam
static func create_mist_emitter(amount: int, box_extents: Vector2, drift_vel: Vector2, lifetime_sec: float, tint: Color, scale_range: Vector2, additive := false) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.amount = clampi(amount, 2, 48)
	p.lifetime = lifetime_sec
	p.preprocess = 0.0 if OS.has_feature("web") else (lifetime_sec * 0.5)
	p.texture = cryo_puff()
	p.material = additive_material() if additive else mix_material()
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(box_extents.x, box_extents.y, 0.0)
	pm.direction = Vector3(drift_vel.x, drift_vel.y, 0.0).normalized() if drift_vel.length() > 0.01 else Vector3(0, -1, 0)
	pm.spread = 32.0
	pm.initial_velocity_min = drift_vel.length() * 0.65
	pm.initial_velocity_max = drift_vel.length() * 1.35
	pm.gravity = Vector3(0.0, -6.0, 0.0)
	pm.damping_min = 4.0
	pm.damping_max = 10.0
	pm.angular_velocity_min = -18.0
	pm.angular_velocity_max = 18.0
	pm.scale_min = scale_range.x
	pm.scale_max = scale_range.y
	pm.scale_curve = build_scale_curve([Vector2(0.0, 0.45), Vector2(0.45, 1.0), Vector2(1.0, 1.45)])
	pm.color_ramp = build_color_ramp(
		PackedColorArray([Color(tint.r, tint.g, tint.b, 0.0), tint, Color(tint.r, tint.g, tint.b, tint.a * 0.55), Color(tint.r, tint.g, tint.b, 0.0)]),
		PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	)
	p.process_material = pm
	p.visibility_rect = Rect2(-box_extents.x - 180.0, -box_extents.y - 180.0, (box_extents.x + 180.0) * 2.0, (box_extents.y + 180.0) * 2.0)
	return p


## Build a real one-shot directional spark burst GPUParticles2D using Kenney spark/trace textures
static func spawn_spark_burst(parent: Node, world_pos: Vector2, dir: Vector2, count: int, tint: Color, scale_mult := 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := GPUParticles2D.new()
	p.global_position = world_pos
	p.z_index = 12
	p.amount = clampi(count, 4, 24)
	p.lifetime = 0.42
	p.one_shot = true
	p.explosiveness = 0.92
	p.texture = kenney_trace()
	p.material = additive_material()
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	pm.particle_flag_align_y = true
	pm.direction = Vector3(dir.x, dir.y, 0.0)
	pm.spread = 48.0
	pm.initial_velocity_min = 160.0 * scale_mult
	pm.initial_velocity_max = 360.0 * scale_mult
	pm.gravity = Vector3(0.0, 620.0, 0.0)
	pm.damping_min = 120.0
	pm.damping_max = 220.0
	pm.scale_min = 0.06 * scale_mult
	pm.scale_max = 0.13 * scale_mult
	pm.scale_curve = build_scale_curve([Vector2(0.0, 1.15), Vector2(0.6, 0.75), Vector2(1.0, 0.05)])
	pm.color_ramp = build_color_ramp(
		PackedColorArray([Color(1.0, 0.98, 0.92, 1.0), tint, Color(tint.r, tint.g, tint.b, 0.0)]),
		PackedFloat32Array([0.0, 0.35, 1.0])
	)
	p.process_material = pm
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

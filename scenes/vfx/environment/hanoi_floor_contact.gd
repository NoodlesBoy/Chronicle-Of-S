extends Node2D
## Camera-space presentation grounded in Sam's real supporting colliders.

const DECK := "res://scenes/world/platform/platform.gd"
const TERRAIN := "res://scenes/world/prefabs/terrain_polygon.gd"
const SHADOW_DEPTH := 92.0
const SPIKE_GROUP := &"hanoi_spike_edges"
const IMPACT_MIN_SPEED := 55.0

var _shadow: Sprite2D
var _soft_texture := GradientTexture2D.new()
var _ray := PhysicsRayQueryParameters2D.new()
var _snap_hit := KinematicCollision2D.new()
var _body_shape: CollisionShape2D


func _ready() -> void:
	_shadow = Sprite2D.new()
	var stops := Gradient.new()
	stops.offsets = PackedFloat32Array([0.0, 0.28, 0.66, 1.0])
	stops.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.86),
		Color(1.0, 1.0, 1.0, 0.3), Color(1.0, 1.0, 1.0, 0.0)
	])
	_soft_texture.gradient = stops
	_soft_texture.fill = GradientTexture2D.FILL_RADIAL
	_soft_texture.fill_from = Vector2(0.5, 0.5)
	_soft_texture.fill_to = Vector2(1.0, 0.5)
	_soft_texture.width = 64
	_soft_texture.height = 64
	_shadow.name = "FeetShadow"
	_shadow.top_level = true
	_shadow.texture = _soft_texture
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shadow.z_index = 4
	_shadow.visible = false
	add_child(_shadow)


func bind_actor(actor: CharacterBody2D) -> void:
	_body_shape = actor.get_node("CollisionShape2D") as CollisionShape2D


func observe(actor: CharacterBody2D, landed: bool, landing_gain: float) -> void:
	if not is_instance_valid(_body_shape) or _body_shape.disabled or _body_shape.shape == null:
		reset_shadow()
		return
	var bounds: Rect2 = _body_shape.global_transform * _body_shape.shape.get_rect()
	var foot := Vector2(bounds.get_center().x, bounds.end.y)
	var floor_dot := cos(actor.floor_max_angle)
	_ray.from = foot + Vector2.UP * 3.0
	_ray.to = foot + Vector2.DOWN * SHADOW_DEPTH
	_ray.collision_mask = actor.collision_mask
	var excluded: Array[RID] = [actor.get_rid()]
	for body in actor.get_collision_exceptions():
		if is_instance_valid(body):
			excluded.append(body.get_rid())
	_ray.exclude = excluded
	var hit := actor.get_world_2d().direct_space_state.intersect_ray(_ray)
	_update_shadow(foot, hit, floor_dot)
	if landed and landing_gain > 0.0:
		_emit_landing(actor, foot, hit, floor_dot, landing_gain)


func reset_shadow() -> void:
	if _shadow != null:
		_shadow.hide()


func _update_shadow(foot: Vector2, hit: Dictionary, floor_dot: float) -> void:
	if _shadow == null:
		return
	if hit.is_empty() or hit.normal.dot(Vector2.UP) < floor_dot:
		reset_shadow()
		return
	var surface: Vector2 = hit.position
	if _crosses_spikes(foot, surface):
		reset_shadow()
		return
	var depth := maxf(0.0, surface.y - foot.y)
	var tightness := 1.0 - smoothstep(0.0, SHADOW_DEPTH, depth)
	var visible_before := _shadow.visible
	_shadow.global_position = surface - hit.normal * 1.7
	_shadow.global_rotation = (hit.normal as Vector2).rotated(PI * 0.5).angle()
	_shadow.scale = Vector2(lerpf(56.0, 31.0, tightness), lerpf(11.0, 7.0, tightness)) / 64.0
	_shadow.self_modulate = Color(0.015, 0.026, 0.047, 0.47 * tightness * tightness)
	_shadow.visible = tightness > 0.015
	if not visible_before and _shadow.visible:
		_shadow.reset_physics_interpolation()


func _emit_landing(actor: CharacterBody2D, foot: Vector2, ray_hit: Dictionary,
		floor_dot: float, gain: float) -> void:
	var contact: KinematicCollision2D
	var contact_dot := floor_dot
	for index in actor.get_slide_collision_count():
		var hit := actor.get_slide_collision(index)
		var normal_dot := hit.get_normal().dot(Vector2.UP)
		if normal_dot >= contact_dot:
			contact = hit
			contact_dot = normal_dot
	# A floor snap can ground the actor without a retained slide contact.
	if contact == null and actor.test_move(actor.global_transform, Vector2.DOWN * (actor.floor_snap_length + 1.0), _snap_hit):
		if _snap_hit.get_normal().dot(Vector2.UP) >= floor_dot:
			contact = _snap_hit
	if contact == null:
		return
	var floor_body := contact.get_collider() as StaticBody2D
	if not is_instance_valid(floor_body):
		return
	var normal := contact.get_normal()
	var surface := contact.get_position()
	if ray_hit.get("collider") == floor_body and ray_hit.normal.dot(Vector2.UP) >= floor_dot:
		surface = ray_hit.position
	if _crosses_spikes(foot, surface):
		return
	var approach: Vector2 = actor.floor_approach_velocity
	var speed := -(approach - contact.get_collider_velocity()).dot(normal)
	if speed < IMPACT_MIN_SPEED:
		return
	var material := _surface_material(floor_body)
	if material.is_empty():
		return
	var detail := LandingDetail.new()
	detail.name = "MetalLandingGlint" if material == &"metal" else "ConcreteLandingDust"
	floor_body.add_child(detail, true)
	detail.begin(surface, normal, material, speed, gain, _soft_texture)


func _surface_material(floor_body: StaticBody2D) -> StringName:
	var override := StringName(floor_body.get_meta(&"landing_surface", &""))
	if not override.is_empty():
		return override
	var script := floor_body.get_script() as Script
	while script != null:
		if script.resource_path == DECK:
			return &"" if floor_body.get("is_wood_plank") else &"metal"
		if script.resource_path == TERRAIN:
			return &"concrete"
		script = script.get_base_script()
	return &""


func _crosses_spikes(from: Vector2, to: Vector2) -> bool:
	for spike in get_tree().get_nodes_in_group(SPIKE_GROUP):
		if spike.blocks_contact_shadow(from, to):
			return true
	return false


class LandingDetail extends Node2D:
	var _age := 0.0
	var _life := 0.0
	var _impact := 0.0
	var _gain := 0.0
	var _metal := false
	var _texture: Texture2D

	func begin(at: Vector2, normal: Vector2, material: StringName, speed: float,
			gain: float, soft_texture: Texture2D) -> void:
		add_to_group(&"world_vfx_transients")
		process_mode = Node.PROCESS_MODE_PAUSABLE
		z_as_relative = false
		z_index = 4
		_metal = material == &"metal"
		_impact = smoothstep(IMPACT_MIN_SPEED, 780.0, speed)
		_life = lerpf(0.13, 0.23, _impact) if _metal else lerpf(0.19, 0.36, _impact)
		_gain = clampf(gain, 0.0, 1.25) * lerpf(0.27, 1.0, _impact)
		_texture = soft_texture
		global_position = at
		global_rotation = normal.rotated(PI * 0.5).angle()
		reset_physics_interpolation()
		queue_redraw()

	func _process(dt: float) -> void:
		_age += dt
		if _age >= _life:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _life <= 0.0:
			return
		var t := clampf(_age / _life, 0.0, 1.0)
		var fade := (1.0 - t) * (1.0 - t) * _gain
		if _metal:
			_draw_metal(t, fade)
		else:
			_draw_dust(t, fade)

	func _draw_metal(t: float, fade: float) -> void:
		var extent := lerpf(16.0, 43.0, _impact) * (0.78 + 0.22 * sin(t * PI))
		var lift := 1.0 + sin(t * TAU * 1.7) * (1.0 - t) * _impact * 1.4
		var glow := Color(0.37, 0.83, 0.98, 0.42 * fade)
		draw_texture_rect(_texture, Rect2(-extent, -2.5, extent * 2.0, 8.0), false, glow)
		for side in [-1.0, 1.0]:
			var tip := Vector2(extent * side, lift)
			var tip_color := Color(0.58, 0.86, 1.0, 0.0)
			var core_color := Color(0.75, 0.94, 1.0, 0.78 * fade)
			draw_polygon(PackedVector2Array([tip, Vector2(4.0 * side, lift - 1.4),
				Vector2(4.0 * side, lift + 1.4)]), PackedColorArray([tip_color, core_color, core_color]))
		draw_line(Vector2(-4.0, lift - 0.3), Vector2(4.0, lift - 0.3),
			Color(0.9, 0.98, 1.0, 0.74 * fade), 1.2, true)

	func _draw_dust(t: float, fade: float) -> void:
		var spread := lerpf(10.0, 35.0, _impact) * (1.0 - (1.0 - t) * (1.0 - t))
		for index in range(5):
			var side := float(index) - 2.2
			var height := 2.5 + float(index % 3) + t * 4.0 * _impact
			var size := Vector2(12.0 + t * 15.0 + float(index % 2) * 7.0, height * 2.0)
			var center := Vector2(side * (4.0 + spread * 0.5), -height + 1.2)
			var tint := Color(0.69, 0.68, 0.64, (0.46 + float(index % 2) * 0.06) * fade)
			draw_texture_rect(_texture, Rect2(center - size * 0.5, size), false, tint)

extends Node
## Prototype adapter: observes movement; never writes Sam's physics state.

const WORLD_STYLE := preload("res://assets/vfx/world/polished_world.tres")
@export var style: Resource = WORLD_STYLE
const FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")
const DUST_POOL_SIZE := 4
@export var actor_path := NodePath("../Actors/Sam")
@export var ambient_enabled := true
@export var dust_enabled := true
var actor: CharacterBody2D
var dash: GPUParticles2D
var ambient: GPUParticles2D
var ambient_far: GPUParticles2D
var _ghost_pool: Array[Sprite2D] = []
var _ghost_ages: Array[float] = []
var _ghost_cursor := 0
var _ghost_clock := 0.0
var _mote_clock := 1.0
var _point_query := PhysicsPointQueryParameters2D.new()
var dust_events := 0
var _grounded := false
var _fall_speed := 0.0
var _last_position := Vector2.ZERO
var _dust_pool: Array[GPUParticles2D] = []
var _dust_cursor := 0
var _progression: Node
var _room_id := ""
var _was_dead := false
var ground: Node2D
var _dash_wake_clock := 1.0
var motion_audio: Node
var jump_feedback: Node2D
var _run_dust_pool: Array[GPUParticles2D] = []
var _run_distance := 0.0
var _run_cursor := 0
var run_dust_events := 0
var last_run_position := Vector2.ZERO
var last_dust_position := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	actor = get_node(actor_path) as CharacterBody2D
	motion_audio = preload("res://systems/audio/actor_motion_audio.gd").new()
	motion_audio.name = "MotionAudio"
	actor.add_child(motion_audio)
	jump_feedback = preload("res://scenes/vfx/jump_feedback.gd").new()
	jump_feedback.name = "JumpFeedback"
	jump_feedback.style = style
	actor.add_child(jump_feedback)
	actor.jump_started.connect(jump_feedback.play_jump)
	_progression = get_node_or_null("/root/GameManager")
	_room_id = str(_progression.get("current_room_id")) if _progression != null else ""
	process_physics_priority = 1
	dash = FACTORY.dash_trail()
	actor.add_child(dash)
	dash.modulate.a = style.dash_gain
	if ambient_enabled:
		ambient = FACTORY.spawn(actor, FACTORY.ambient_motes(), actor.global_position)
		ambient.z_index = -1
	if ambient != null:
		ambient.amount = maxi(1, style.near_motes)
		ambient.modulate.a = style.ambient_opacity
		ambient.process_material = ambient.process_material.duplicate()
		ambient.process_material.scale_min = minf(style.mote_scale.x, style.mote_scale.y)
		ambient.process_material.scale_max = maxf(style.mote_scale.x, style.mote_scale.y)
		ambient.process_material.initial_velocity_min = minf(style.mote_drift.x, style.mote_drift.y)
		ambient.process_material.initial_velocity_max = maxf(style.mote_drift.x, style.mote_drift.y)
		ambient.emitting = style.near_motes > 0
		ambient_far = FACTORY.spawn(actor, FACTORY.ambient_motes(style.ambient_area), actor.global_position)
		ambient_far.name = "AmbientMotesFar"
		ambient_far.amount = maxi(1, style.far_motes)
		ambient_far.modulate = Color(0.65, 0.78, 0.95, style.ambient_opacity * 0.4)
		ambient_far.z_index = -2
		ambient_far.process_material = ambient_far.process_material.duplicate()
		ambient_far.process_material.scale_min = 0.08
		ambient_far.process_material.scale_max = 0.15
		ambient_far.emitting = style.far_motes > 0
	for i in clampi(style.ghost_count,3,10):
		var ghost := Sprite2D.new()
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://scenes/vfx/dash_ghost.gdshader")
		ghost.material = ink
		ghost.name = "DashGhost%d" % i
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.visible = false
		add_child(ghost)
		_ghost_pool.append(ghost)
		_ghost_ages.append(style.ghost_lifetime)
	_init_dust_pool()
	_grounded = actor.is_on_floor()
	_last_position = actor.global_position
	ground = preload("res://scenes/vfx/environment/ground_response.gd").new()
	ground.name = "GroundResponse"
	ground.style = style
	add_child(ground)
	actor.respawned.connect(_reset_ground_response)
	if get_parent().has_method("load_room"):
		var room_effects := Node.new()
		room_effects.name = "EnvironmentOverlays"
		room_effects.set_script(preload("res://scenes/vfx/environment/environment_overlay_adapter.gd"))
		add_child(room_effects)

func _init_dust_pool() -> void:
	if _run_dust_pool.is_empty():
		for i in 3: _run_dust_pool.append(FACTORY.run_dust())
	for i in range(DUST_POOL_SIZE):
		_dust_pool.append(_new_dust())

func _new_dust() -> GPUParticles2D:
	var dust := FACTORY.dust_burst()
	dust.process_material = dust.process_material.duplicate()
	dust.get_child(0).process_material = dust.get_child(0).process_material.duplicate()
	return dust

func _exit_tree() -> void:
	for fx in _dust_pool+_run_dust_pool:
		if is_instance_valid(fx):
			if fx.get_parent() == null:
				fx.free()
			else:
				fx.queue_free()
	_dust_pool.clear()
	for fx in [dash, ambient, ambient_far, motion_audio, jump_feedback]:
		if is_instance_valid(fx):
			fx.queue_free()

func _spawn_pooled_dust(world_position: Vector2, strength: float = 1.0) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if _dust_pool.is_empty():
		_init_dust_pool()
	var idx := _dust_cursor % _dust_pool.size()
	_dust_cursor += 1
	var fx := _dust_pool[idx]
	if not is_instance_valid(fx):
		fx = _new_dust()
		_dust_pool[idx] = fx
	if fx.get_parent() != scene:
		if fx.get_parent() != null:
			fx.get_parent().remove_child(fx)
		scene.add_child(fx)
	fx.global_position = world_position
	last_dust_position = world_position
	for layer in [fx, fx.get_child(0)]:
		# self_modulate updates each side without multiplying the child's tint twice.
		layer.self_modulate = Color(style.dust_tint,style.dust_tint.a*clampf(strength,0.0,1.0))
		layer.amount = clampi(roundi(4.0 * strength), 3, 8)
		layer.process_material.scale_min = 0.40 * strength * clampf(style.dust_size,0.5,1.6)
		layer.process_material.scale_max = 0.70 * strength * clampf(style.dust_size,0.5,1.6)
	fx.restart()
	for child in fx.get_children():
		if child is GPUParticles2D:
			child.restart()

func _physics_process(dt: float) -> void:
	ground.style = style
	jump_feedback.style = style
	var grounded := actor.is_on_floor()
	var teleported := actor.global_position.distance_squared_to(_last_position) > 250.0 * 250.0
	var room_now := str(_progression.get("current_room_id")) if _progression != null else ""
	var room_changed: bool = room_now != _room_id
	var dead_started: bool = actor.is_dead and not _was_dead
	var discontinuity: bool = teleported or room_changed or actor.is_dead
	_was_dead = actor.is_dead
	_room_id = room_now
	var active: bool = actor.dash_left > 0.00001 and not actor.is_dead
	dash.position = Vector2(-actor.facing * 14.0, 25.0)
	dash.emitting = active and not discontinuity
	_update_ghosts(dt, active and not discontinuity)
	_mote_clock += dt
	if ambient != null and _mote_clock >= 0.5:
		_mote_clock = 0.0
		_update_open_space_motes()
	if discontinuity:
		if teleported or room_changed or dead_started: _reset_transient_feedback()
		ground.reset_response()
		_dash_wake_clock = 1.0
		for i in _ghost_pool.size():
			_ghost_pool[i].visible = false
			_ghost_ages[i] = style.ghost_lifetime
		_ghost_clock = 0.0
		if teleported or room_changed or dead_started: dash.restart()
		dash.emitting = false
	_dash_wake_clock += dt
	if active and grounded and not discontinuity and _dash_wake_clock >= 0.10:
		ground.emit_wake(actor.global_position+Vector2(0,55.625),0.65)
		_dash_wake_clock = 0.0
	if dust_enabled and not discontinuity:
		if (_grounded and not grounded and actor.velocity.y < -40.0) or (not _grounded and grounded and _fall_speed > 80.0):
			var foot := (actor.global_position if grounded else _last_position)+Vector2(0,55.625)
			_spawn_pooled_dust(foot, style.dust_gain * (0.65 if not grounded else clampf(_fall_speed / 500.0, 0.55, 1.4)))
			if grounded:
				ground.emit_wake(actor.global_position+Vector2(0,55.625),style.landing_gain*clampf(_fall_speed/500.0,0.45,1.4))
			dust_events += 1
	if dust_enabled and style.run_dust_enabled and style.run_dust_gain > 0.0 and grounded and not active and not discontinuity and absf(actor.velocity.x)>60.0:
		_run_distance += absf(actor.global_position.x-_last_position.x)
		var stride: float = maxf(style.run_dust_distance,40.0)
		if _run_distance >= stride:
			_run_distance = fmod(_run_distance,stride)
			_spawn_run_dust(actor.global_position+Vector2(-actor.facing*6.0,55.625))
	else: _run_distance = 0.0
	_grounded = grounded
	_fall_speed = actor.velocity.y
	_last_position = actor.global_position

func _reset_ground_response() -> void:
	_reset_transient_feedback()
	if is_instance_valid(ground): ground.reset_response()
	for i in _ghost_pool.size():
		_ghost_pool[i].visible = false
		_ghost_ages[i] = style.ghost_lifetime
	_ghost_clock = 0.0
	if is_instance_valid(dash):
		dash.restart()
		dash.emitting = false
	_dash_wake_clock = 1.0
	_grounded = actor.is_on_floor()
	_fall_speed = 0.0
	_last_position = actor.global_position

func _reset_transient_feedback() -> void:
	_run_distance = 0.0
	if is_instance_valid(jump_feedback): jump_feedback.reset_feedback()
	var feedback := actor.get_node_or_null("Combat/HitFeedback")
	if feedback != null: feedback.reset_feedback()
	var slash := actor.get_node_or_null("Combat/SlashVisual")
	if slash != null: slash.stop()
	# Only finite world feedback joins this group; persistent map ambience and UI stay owned elsewhere.
	for fx in get_tree().get_nodes_in_group("world_vfx_transients"):
		if not fx.is_queued_for_deletion(): fx.queue_free()
	for dust in _dust_pool+_run_dust_pool:
		if not is_instance_valid(dust) or not dust.is_inside_tree(): continue
		var layers: Array = [dust]
		for child in dust.get_children():
			if child is GPUParticles2D: layers.append(child)
		for layer in layers:
			layer.restart(); layer.emitting = false
	if _progression != null and _progression.has_node("GameAudio"):
		_progression.get_node("GameAudio").stop_cues()

func _spawn_run_dust(at: Vector2) -> void:
	var scene := get_tree().current_scene
	if scene == null: return
	var fx := _run_dust_pool[_run_cursor%_run_dust_pool.size()]
	_run_cursor += 1
	if fx.get_parent() != scene:
		if fx.get_parent() != null: fx.get_parent().remove_child(fx)
		scene.add_child(fx)
	fx.global_position = at
	fx.self_modulate = Color(style.dust_tint,style.dust_tint.a*style.run_dust_gain)
	fx.process_material.scale_min = 0.28*clampf(style.dust_size,0.5,1.6)
	fx.process_material.scale_max = 0.38*clampf(style.dust_size,0.5,1.6)
	fx.process_material.direction = Vector3(-signf(actor.velocity.x),-0.15,0)
	fx.restart(); fx.emitting = true
	last_run_position = at; run_dust_events += 1

func _update_ghosts(dt: float, dashing: bool) -> void:
	for i in _ghost_pool.size():
		_ghost_ages[i] += dt
		var t: float = _ghost_ages[i] / maxf(0.02, style.ghost_lifetime)
		_ghost_pool[i].visible = t < 1.0 and style.dash_ghosts
		_ghost_pool[i].modulate = Color(0.48, 0.78, 0.90, pow(maxf(0.0, 1.0 - t), 1.6) * style.ghost_opacity)
	var interval: float = maxf(style.ghost_interval,0.01)
	if not dashing or not style.dash_ghosts:
		_ghost_clock = interval
		return
	_ghost_clock += dt
	if _ghost_clock < interval: return
	_ghost_clock = fmod(_ghost_clock,interval)
	var source: AnimatedSprite2D = actor.visuals.sprite
	var ghost := _ghost_pool[_ghost_cursor]
	ghost.texture = source.sprite_frames.get_frame_texture(source.animation, source.frame)
	ghost.flip_h = source.flip_h
	ghost.global_transform = source.global_transform
	ghost.z_index = -1
	ghost.modulate = Color(0.48,0.78,0.90,style.ghost_opacity)
	ghost.visible = true
	_ghost_ages[_ghost_cursor] = 0.0
	_ghost_cursor = (_ghost_cursor + 1) % _ghost_pool.size()

func _update_open_space_motes() -> void:
	# 48 spawn candidates, sampled twice a second. Reject solid geometry before
	# uploading the point cloud; existing particles remain in world coordinates.
	_point_query.collision_mask = 1
	_point_query.collide_with_areas = false
	var points := PackedColorArray()
	for i in 48:
		var local := Vector2((fmod(float(i) * 0.618034, 1.0) - 0.5) * style.ambient_area.x, (fmod(float(i) * 0.414214, 1.0) - 0.65) * style.ambient_area.y)
		_point_query.position = actor.global_position + local
		if actor.get_world_2d().direct_space_state.intersect_point(_point_query, 1).is_empty():
			points.append(Color(local.x, local.y, 0.0, 1.0))
	if points.is_empty():
		ambient.emitting = false
		ambient_far.emitting = false
		return
	var image := Image.create(points.size(), 1, false, Image.FORMAT_RGBAF)
	for i in points.size(): image.set_pixel(i, 0, points[i])
	var texture := ImageTexture.create_from_image(image)
	for layer in [ambient, ambient_far]:
		var pm := layer.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
		pm.emission_point_texture = texture
		pm.emission_point_count = points.size()
	ambient.emitting = style.near_motes > 0
	ambient_far.emitting = style.far_motes > 0

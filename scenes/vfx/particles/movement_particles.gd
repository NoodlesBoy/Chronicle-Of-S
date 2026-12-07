extends Node
## Prototype adapter: observes movement; never writes Sam's physics state.

const WORLD_STYLE := preload("res://assets/vfx/world/polished_world.tres")
const FALLBACK_SAM_GHOST := preload("res://assets/characters/sam/idle/Sam_sprite_transparent.png")
@export var style: Resource = WORLD_STYLE
const FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")
const HanoiFloorContact := preload("res://scenes/vfx/environment/hanoi_floor_contact.gd")
const HANOI_ROOM_ALIASES := ["Mini_Boss_1", "MiniBoss1", "R03_HTC", "M7_Boss"]
const DUST_POOL_SIZE := 4
const HIGH_DROP_DISTANCE := 110.0
const BrushDust := preload("res://scenes/vfx/particles/brush_dust.gd")
const Thrusters := preload("res://scenes/vfx/particles/dash_thrusters.gd")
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
var _last_mote_pos := Vector2(INF, INF)
var _mote_image: Image
var _mote_texture: ImageTexture
var _mote_last_count := 0
var _point_query := PhysicsPointQueryParameters2D.new()
var dust_events := 0
var _grounded := false
var _fall_speed := 0.0
var _air_apex_y := 0.0
var _last_position := Vector2.ZERO
var _dust_pool: Array[GPUParticles2D] = []
var _dust_cursor := 0
var _progression: Node
var _room_id := ""
var _was_dead := false
var ground: Node2D
var _floor_contact: HanoiFloorContact
var _was_dashing := false
var _dash_age := 0.0
var _thrusters: Node2D
var _rig_parts: Array[Node] = []
var _ghost_parts: Dictionary = {}
var motion_audio: Node
var jump_feedback: Node2D
var _run_dust_pool: Array[GPUParticles2D] = []
var _landing_spark_pool: Array[GPUParticles2D] = []
var _landing_spark_cursor := 0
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
	dash.amount = 6
	dash.lifetime = 0.13
	dash.texture = FACTORY.soft_texture()
	dash.process_material = dash.process_material.duplicate()
	dash.process_material.emission_box_extents = Vector3(5.0, 7.0, 0.0)
	dash.process_material.scale_min = 0.07
	dash.process_material.scale_max = 0.135
	_thrusters = Thrusters.new()
	actor.add_child(_thrusters)
	var run_rig := actor.get_node_or_null("Visuals/SamRun")
	if run_rig != null:
		_rig_parts = run_rig.find_children("*", "Sprite2D", true, false)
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
		var parts: Array[Sprite2D] = []
		for source in _rig_parts:
			var part := Sprite2D.new()
			part.use_parent_material = true
			part.texture_filter = source.texture_filter
			ghost.add_child(part)
			parts.append(part)
		_ghost_parts[ghost] = parts
		_ghost_ages.append(style.ghost_lifetime)
	_init_dust_pool()
	_grounded = actor.is_on_floor()
	_last_position = actor.global_position
	_air_apex_y = _last_position.y
	ground = preload("res://scenes/vfx/environment/ground_response.gd").new()
	ground.name = "GroundResponse"
	ground.style = style
	add_child(ground)
	_floor_contact = HanoiFloorContact.new()
	_floor_contact.name = "FloorContact"
	add_child(_floor_contact)
	_floor_contact.bind_actor(actor)
	actor.respawned.connect(_reset_ground_response)
	if get_parent().has_method("load_room"):
		var room_effects := Node.new()
		room_effects.name = "EnvironmentOverlays"
		room_effects.set_script(preload("res://scenes/vfx/environment/environment_overlay_adapter.gd"))
		add_child(room_effects)

func _init_dust_pool() -> void:
	if _run_dust_pool.is_empty():
		for i in 3:
			var rd := FACTORY.run_dust()
			rd.emitting = false
			rd.visible = false
			add_child(rd)
			_run_dust_pool.append(rd)
	FACTORY.warmup_movement_resources()
	BrushDust.warmup_shader()
	if _landing_spark_pool.is_empty():
		for i in 4:
			var sp := FACTORY.landing_sparks()
			sp.top_level = true
			sp.z_index = 2
			sp.emitting = false
			sp.visible = false
			add_child(sp)
			_landing_spark_pool.append(sp)
	for i in range(DUST_POOL_SIZE):
		var db := _new_dust()
		db.emitting = false
		db.visible = false
		add_child(db)
		_dust_pool.append(db)

func _new_dust() -> GPUParticles2D:
	var dust := FACTORY.dust_burst()
	dust.process_material = dust.process_material.duplicate()
	dust.get_child(0).process_material = dust.get_child(0).process_material.duplicate()
	return dust

func _exit_tree() -> void:
	for fx in _dust_pool+_run_dust_pool+_landing_spark_pool:
		if is_instance_valid(fx):
			if fx.get_parent() == null:
				fx.free()
			else:
				fx.queue_free()
	_dust_pool.clear()
	_run_dust_pool.clear()
	_landing_spark_pool.clear()
	for fx in [dash, ambient, ambient_far, motion_audio, jump_feedback, _thrusters]:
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
	fx.visible = true
	fx.global_position = world_position
	last_dust_position = world_position
	fx.modulate.a = 0.25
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
	dash.position = Vector2(-actor.facing * 20.0, 43.0)
	dash.modulate.a = style.dash_gain * 0.22
	_dash_age = (_dash_age + dt) if active and _was_dashing else 0.0
	_thrusters.facing = actor.facing
	_thrusters.age = _dash_age
	var next_gain: float = style.dash_gain * 1.55 * (1.0 - smoothstep(0.13, 0.25, _dash_age)) if active and not discontinuity else 0.0
	if next_gain > 0.0 or _thrusters.gain > 0.0:
		_thrusters.gain = next_gain
		_thrusters.queue_redraw()
	dash.position = Vector2(-actor.facing * 17.0, 43.0)
	dash.emitting = active and not discontinuity
	_update_ghosts(dt, active and not discontinuity)
	if room_changed or teleported:
		_last_mote_pos = Vector2(INF, INF)
	_mote_clock += dt
	var mote_step := 1.2 if OS.has_feature("web") else 0.5
	if ambient != null and _mote_clock >= mote_step:
		_mote_clock = 0.0
		_update_open_space_motes()
	if discontinuity:
		if teleported or room_changed or dead_started: _reset_transient_feedback()
		ground.reset_response()
		for i in _ghost_pool.size():
			_ghost_pool[i].visible = false
			_ghost_ages[i] = style.ghost_lifetime
		_ghost_clock = 0.0
		if teleported or room_changed or dead_started: dash.restart()
		dash.emitting = false
	if not discontinuity and (room_now.begins_with("Hanoi_") or room_now in HANOI_ROOM_ALIASES):
		var contact_gain: float = style.landing_gain if dust_enabled and style.response_enabled else 0.0
		_floor_contact.observe(actor, grounded and not _grounded, contact_gain)
	else:
		_floor_contact.reset_shadow()
	if active and not _was_dashing and grounded and not discontinuity and dust_enabled:
		_spawn_brush_dust(_last_position + Vector2(-actor.facing * 12.0, 55.625), 1.01, actor.facing)
	_was_dashing = active and not discontinuity
	if dust_enabled and not discontinuity:
		var high_drop := actor.global_position.y - _air_apex_y >= HIGH_DROP_DISTANCE
		var landed := grounded and not _grounded and (_fall_speed > 40.0 or high_drop)
		var took_off := _grounded and not grounded and actor.velocity.y < -40.0
		if landed:
			var foot := actor.global_position + Vector2(0.0, 55.625)
			var impact := clampf(_fall_speed / 500.0, 0.85 if high_drop else 0.55, 1.4)
			_spawn_pooled_dust(foot, style.dust_gain * impact)
			_spawn_brush_dust(foot, impact, 0.0, false, high_drop)
			ground.emit_wake(foot, style.landing_gain * impact)
			if _progression != null and _progression.has_method("play_sfx"):
				_progression.play_sfx("land", 0.03, foot)
			dust_events += 1
		elif took_off:
			var foot := _last_position + Vector2(0.0, 55.625)
			_spawn_pooled_dust(foot, style.dust_gain * 0.65)
			_spawn_brush_dust(foot, 0.74, actor.facing, true)
			dust_events += 1
	if dust_enabled and style.run_dust_enabled and style.run_dust_gain > 0.0 and grounded and not active and not discontinuity and absf(actor.velocity.x)>60.0:
		_run_distance += absf(actor.global_position.x-_last_position.x)
		var stride: float = maxf(style.run_dust_distance,40.0)
		if _run_distance >= stride:
			_run_distance = fmod(_run_distance,stride)
			_spawn_run_dust(actor.global_position+Vector2(-actor.facing*6.0,55.625))
	else: _run_distance = 0.0
	var actor_y := actor.global_position.y
	_air_apex_y = actor_y if grounded or discontinuity else minf(actor_y, _air_apex_y)
	_grounded = grounded
	_fall_speed = actor.velocity.y
	_last_position = actor.global_position

func _reset_ground_response() -> void:
	_reset_transient_feedback()
	if is_instance_valid(ground): ground.reset_response()
	if is_instance_valid(_floor_contact):
		_floor_contact.reset_shadow()
	for i in _ghost_pool.size():
		_ghost_pool[i].visible = false
		_ghost_ages[i] = style.ghost_lifetime
	_ghost_clock = 0.0
	if is_instance_valid(dash):
		dash.restart()
		dash.emitting = false
	_was_dashing = false
	_dash_age = 0.0
	if is_instance_valid(_thrusters):
		_thrusters.gain = 0.0
		_thrusters.queue_redraw()
	_grounded = actor.is_on_floor()
	_fall_speed = 0.0
	_last_position = actor.global_position
	_air_apex_y = _last_position.y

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
	for dust in _dust_pool+_run_dust_pool+_landing_spark_pool:
		if not is_instance_valid(dust) or not dust.is_inside_tree(): continue
		var layers: Array = [dust]
		for child in dust.get_children():
			if child is GPUParticles2D: layers.append(child)
		for layer in layers:
			layer.restart(); layer.emitting = false
	if _progression != null and _progression.has_node("GameAudio"):
		_progression.get_node("GameAudio").stop_cues()

func emit_landing_sparks(at: Vector2, count: int, alpha: float) -> void:
	if _landing_spark_pool.is_empty():
		return
	for side in [-1.0, 1.0]:
		var sparks := _landing_spark_pool[_landing_spark_cursor % _landing_spark_pool.size()]
		_landing_spark_cursor += 1
		if not is_instance_valid(sparks):
			continue
		sparks.amount = maxi(1, count)
		sparks.rotation = -0.20 if side > 0.0 else PI + 0.33
		sparks.self_modulate.a = alpha
		sparks.global_position = at + Vector2(side * 9.0, -6.0)
		sparks.visible = true
		sparks.restart()
		sparks.emitting = true


func _spawn_brush_dust(at: Vector2, strength: float, facing: float = 0.0,
		takeoff: bool = false, high_drop: bool = false) -> void:
	var gain: float = strength * style.dust_gain
	if gain <= 0.0:
		return
	var fx := BrushDust.new()
	add_child(fx)
	fx.launch(at, clampf(strength * style.dust_size, 0.52, 1.55), style.dust_tint,
		gain * minf(1.20, style.dust_tint.a * 3.45), actor, facing, takeoff, high_drop)

func _spawn_run_dust(at: Vector2) -> void:
	var scene := get_tree().current_scene
	if scene == null: return
	var fx := _run_dust_pool[_run_cursor%_run_dust_pool.size()]
	_run_cursor += 1
	if fx.get_parent() != scene:
		if fx.get_parent() != null: fx.get_parent().remove_child(fx)
		scene.add_child(fx)
	fx.visible = true
	fx.global_position = at
	fx.self_modulate = Color(style.dust_tint,minf(1.0, style.dust_tint.a*style.run_dust_gain*1.28))
	fx.process_material.scale_min = 0.34*clampf(style.dust_size,0.5,1.6)
	fx.process_material.scale_max = 0.46*clampf(style.dust_size,0.5,1.6)
	fx.process_material.direction = Vector3(-signf(actor.velocity.x),-0.15,0)
	fx.restart(); fx.emitting = true
	last_run_position = at; run_dust_events += 1

func _update_ghosts(dt: float, dashing: bool) -> void:
	for i in _ghost_pool.size():
		_ghost_ages[i] += dt
		var t: float = _ghost_ages[i] / maxf(0.02, style.ghost_lifetime)
		var ghost := _ghost_pool[i]
		ghost.visible = t < 1.0 and style.dash_ghosts
		if ghost.visible:
			var age := smoothstep(0.02, 1.0, t)
			var alpha: float = (1.0 - age) * style.ghost_opacity
			ghost.modulate = Color(0.54, 0.79, 0.91, alpha)
			(ghost.material as ShaderMaterial).set_shader_parameter("dissolve", smoothstep(0.20, 1.0, t))
	var interval: float = maxf(style.ghost_interval,0.01)
	if not dashing or not style.dash_ghosts:
		_ghost_clock = interval
		return
	_ghost_clock += dt
	if _ghost_clock < interval: return
	_ghost_clock = fmod(_ghost_clock,interval)
	var ghost := _ghost_pool[_ghost_cursor]
	if not _rig_parts.is_empty():
		ghost.texture = null
		ghost.global_transform = Transform2D(0.0, actor.global_position)
		var parts: Array = _ghost_parts[ghost]
		for i in _rig_parts.size():
			var source: Sprite2D = _rig_parts[i]
			var part: Sprite2D = parts[i]
			part.visible = source.visible
			part.texture = source.texture
			part.centered = source.centered
			part.offset = source.offset
			part.flip_h = source.flip_h
			part.flip_v = source.flip_v
			part.z_index = clampi(source.z_index, -1, 11)
			part.global_transform = source.global_transform
	else:
		ghost.texture = FALLBACK_SAM_GHOST
		ghost.flip_h = float(actor.get("facing")) < 0.0
		ghost.global_position = actor.global_position + Vector2(0.0, 6.0)
		ghost.rotation = 0.0
		ghost.scale = Vector2(0.089, 0.089)
	ghost.z_index = -12
	ghost.modulate = Color(0.54, 0.79, 0.91, style.ghost_opacity)
	(ghost.material as ShaderMaterial).set_shader_parameter("dissolve", 0.0)
	ghost.visible = true
	_ghost_ages[_ghost_cursor] = 0.0
	_ghost_cursor = (_ghost_cursor + 1) % _ghost_pool.size()

func _update_open_space_motes() -> void:
	# 48 spawn candidates, sampled twice a second when Sam moves. Reuse ImageTexture in-place to avoid GPU churn.
	if _mote_texture != null and actor.global_position.distance_squared_to(_last_mote_pos) < 256.0:
		return
	_last_mote_pos = actor.global_position
	_point_query.collision_mask = 1
	_point_query.collide_with_areas = false
	var points := PackedColorArray()
	var space := actor.get_world_2d().direct_space_state
	for i in 48:
		var local := Vector2((fmod(float(i) * 0.618034, 1.0) - 0.5) * style.ambient_area.x, (fmod(float(i) * 0.414214, 1.0) - 0.65) * style.ambient_area.y)
		_point_query.position = actor.global_position + local
		if space.intersect_point(_point_query, 1).is_empty():
			points.append(Color(local.x, local.y, 0.0, 1.0))
	if points.is_empty():
		ambient.emitting = false
		ambient_far.emitting = false
		return
	var count := points.size()
	if _mote_image == null:
		_mote_image = Image.create(48, 1, false, Image.FORMAT_RGBAF)
		for i in range(48):
			_mote_image.set_pixel(i, 0, points[i % count])
		_mote_texture = ImageTexture.create_from_image(_mote_image)
		for layer in [ambient, ambient_far]:
			var pm := layer.process_material as ParticleProcessMaterial
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
			pm.emission_point_texture = _mote_texture
			pm.emission_point_count = count
	else:
		for i in range(count):
			_mote_image.set_pixel(i, 0, points[i])
		_mote_texture.update(_mote_image)
		if _mote_last_count != count:
			for layer in [ambient, ambient_far]:
				var pm := layer.process_material as ParticleProcessMaterial
				pm.emission_point_count = count
	_mote_last_count = count
	ambient.emitting = style.near_motes > 0
	ambient_far.emitting = style.far_motes > 0

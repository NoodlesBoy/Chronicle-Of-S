extends Node2D
## Sparse foreground flakes. Pure drawing, no physical nodes or fullscreen layer.
const DEFAULT_STYLE := preload("res://assets/vfx/world/polished_world.tres")
@export var style: Resource = DEFAULT_STYLE
@export var enabled := true
var flakes: Array[Dictionary] = []
var clock := 0.0
var _actor: Node2D
var _last_actor := Vector2.ZERO
var _camera := Vector2.ZERO
var _camera_ready := false
var _rng := RandomNumberGenerator.new()
var _query := PhysicsPointQueryParameters2D.new()
var _cached_xform := Transform2D.IDENTITY
var _cached_vp_size := Vector2(1280.0, 720.0)
var _xform_cached := false
const OPEN_OFFSETS: Array[Vector2] = [Vector2.ZERO, Vector2(0, 16), Vector2(0, -16), Vector2(12, 0), Vector2(-12, 0)]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 5
	z_index = 1
	_query.collision_mask = 1
	_query.collide_with_areas = false
	_rng.seed = 20261120

func bind_actor(actor: Node2D) -> void:
	_actor = actor
	_last_actor = actor.global_position
	if actor.has_signal("respawned") and not actor.is_connected("respawned",reset_depth):
		actor.connect("respawned",reset_depth)

func reset_depth() -> void:
	flakes.clear()
	_camera_ready = false
	if is_instance_valid(_actor): _last_actor = _actor.global_position
	queue_redraw()

func shift_camera(delta: Vector2) -> void:
	for flake in flakes: flake.pos += delta*clampf(style.foreground_parallax,0.0,0.4)

func _process(_dt: float) -> void:
	if not enabled or not style.foreground_enabled or style.foreground_opacity <= 0.0:
		if not flakes.is_empty():
			reset_depth()
		return

func _physics_process(dt: float) -> void:
	if not enabled or not style.foreground_enabled or style.foreground_opacity <= 0.0:
		if not flakes.is_empty():
			reset_depth()
		return
	var vp := get_viewport()
	_cached_xform = vp.get_canvas_transform()
	_cached_vp_size = get_viewport_rect().size
	_xform_cached = true
	var inv := _cached_xform.affine_inverse()
	var view := Rect2(inv * Vector2.ZERO, _cached_vp_size * inv.get_scale().abs())
	var center := view.get_center()
	if _camera_ready:
		var delta := center-_camera
		if delta.length() > view.size.x*0.6: reset_depth()
		else: shift_camera(delta)
	_camera = center; _camera_ready = true

	# Validate shifted anchors in the physics tick even when the animation is paused.
	if get_tree().paused:
		for i in range(flakes.size()-1,-1,-1):
			if not view.has_point(flakes[i].pos) or not is_open(flakes[i].pos): flakes.remove_at(i)
		if not flakes.is_empty():
			queue_redraw()
		return
	if not is_instance_valid(_actor): reset_depth(); return
	if ("is_dead" in _actor and _actor.get("is_dead") == true) or _actor.global_position.distance_squared_to(_last_actor) > 250.0*250.0:
		reset_depth(); return
	_last_actor = _actor.global_position
	clock += dt
	for i in range(flakes.size()-1,-1,-1):
		var flake: Dictionary = flakes[i]
		flake.age += dt
		flake.pos += flake.velocity*dt*maxf(style.foreground_speed,0.0)
		if flake.age >= flake.life or not view.has_point(flake.pos) or not is_open(flake.pos): flakes.remove_at(i)
	var limit: int = clampi(style.foreground_count,0,12)
	while flakes.size() > limit: flakes.pop_back()
	for attempt in 24:
		if flakes.size() >= limit: break
		var p := view.position+Vector2(_rng.randf(),_rng.randf())*view.size
		if not is_open(p): continue
		flakes.append({"pos":p,"age":0.0,"life":_rng.randf_range(5.0,9.0),"velocity":Vector2(_rng.randf_range(-5.0,-1.5),_rng.randf_range(2.0,5.5)),"length":_rng.randf_range(5.0,13.0),"phase":_rng.randf()*TAU})
	if not flakes.is_empty():
		queue_redraw()

func _view_rect() -> Rect2:
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var rect := get_viewport_rect()
	return Rect2(inv*rect.position,rect.size*inv.get_scale().abs())

func _clear_screen(p: Vector2) -> bool:
	if is_instance_valid(_actor) and p.distance_squared_to(_actor.global_position+Vector2(0,-25)) < 110.0*110.0: return false
	var xform := _cached_xform if _xform_cached else get_viewport().get_canvas_transform()
	var viewport_size := _cached_vp_size if _xform_cached else get_viewport_rect().size
	var screen := xform * p
	return not (screen.x >= 0.0 and screen.x <= 360.0 and screen.y >= 0.0 and screen.y <= 135.0) and not (screen.x >= viewport_size.x - 300.0 and screen.x <= viewport_size.x and screen.y >= 0.0 and screen.y <= 200.0)

func is_open(p: Vector2) -> bool:
	if not _clear_screen(p): return false
	var space := get_world_2d().direct_space_state
	for offset in OPEN_OFFSETS:
		_query.position = p + offset
		if not space.intersect_point(_query, 1).is_empty(): return false
	return true

func _draw() -> void:
	if not enabled or not style.foreground_enabled or style.foreground_opacity <= 0.0 or flakes.is_empty(): return
	_cached_xform = get_viewport().get_canvas_transform()
	_cached_vp_size = get_viewport_rect().size
	_xform_cached = true
	var size_gain: float = clampf(style.foreground_size,0.5,1.8)
	for flake in flakes:
		if not _clear_screen(flake.pos): continue
		var envelope := minf(float(flake.age)/0.8,(float(flake.life)-float(flake.age))/1.2)
		var alpha: float = clampf(envelope,0.0,1.0)*clampf(style.foreground_opacity,0.0,0.3)
		var p: Vector2 = to_local(flake.pos)
		var direction := Vector2(0.28+sin(clock*0.4+float(flake.phase))*0.18,-1.0).normalized()
		var tip: Vector2 = direction*float(flake.length)*size_gain
		draw_line(p-tip*0.45,p+tip*0.55,Color(0.54,0.72,0.80,alpha*0.16),3.0*size_gain,true)
		draw_line(p-tip*0.25,p+tip*0.40,Color(0.67,0.79,0.85,alpha),0.85*size_gain,true)

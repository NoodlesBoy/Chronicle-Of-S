@tool
extends Node2D
## Decorative water only: no collision, damage, movement or save-data changes.
const MAX_RIPPLES := 4
const RIPPLE_LIFE := 0.85
@export var enabled := true
@export var drips_enabled := true
@export var drip_source := Vector2(0, -153)
@export_range(30.0, 180.0, 1.0) var puddle_width := 100.0
@export_range(0.8, 6.0, 0.1) var drip_period := 1.7
@export_range(0.0, 1.0, 0.05) var water_gain := 0.5
@export_range(0.0, 1.0, 0.05) var ripple_gain := 0.5
@export_range(0.5, 2.5, 0.05) var detail_size := 1.0
var impact_count := 0
var _drip_time := 0.0
var _landed := false
var _rings: Array[Vector2] = [] # x offset, age; fixed-capacity ring buffer
var _next_ring := 0
var _actor: Node2D
var _observed_actor: Node2D
var _was_dead := false
var _last_actor_id := 0
var _last_feet := Vector2.ZERO
var _in_water := false
var _step_clock := 0.0
var _room := ""

func _ready() -> void:
	var ink := CanvasItemMaterial.new()
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = ink
	reset_water()

func reset_water() -> void:
	_rings.clear()
	for i in MAX_RIPPLES: _rings.append(Vector2(0, RIPPLE_LIFE))
	_next_ring = 0
	_drip_time = 0.0
	_landed = false
	impact_count = 0
	_last_actor_id = 0
	_in_water = false
	_step_clock = 0.0
	_was_dead = false
	queue_redraw()

func add_ripple(x: float) -> void:
	if not enabled or ripple_gain <= 0.0: return
	if _rings.size() != MAX_RIPPLES: reset_water()
	_rings[_next_ring] = Vector2(clampf(x,-puddle_width*0.4,puddle_width*0.4),0)
	_next_ring = (_next_ring + 1) % MAX_RIPPLES

func active_ripple_count() -> int:
	var count := 0
	for ring in _rings:
		if ring.y < RIPPLE_LIFE: count += 1
	return count

func _process(dt: float) -> void:
	if not enabled: return
	for i in _rings.size(): _rings[i].y += dt
	if drips_enabled:
		_drip_time += dt
		var period := maxf(drip_period, 0.8)
		if _drip_time >= period:
			_drip_time = fmod(_drip_time,period)
			_landed = false
		var flight := sqrt(maxf(-drip_source.y,1.0)*2.0/1000.0)
		if _drip_time >= flight and not _landed:
			_landed = true
			impact_count += 1
			add_ripple(drip_source.x)
	queue_redraw()

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint() or not enabled: return
	if not is_instance_valid(_actor):
		var scene := get_tree().current_scene
		if scene != null: _actor = scene.get_node_or_null("Actors/Sam") as Node2D
	if is_instance_valid(_actor): observe_actor(_actor,dt)

func observe_actor(actor: Node2D, dt: float) -> void:
	if not is_instance_valid(_observed_actor) or _observed_actor != actor:
		if is_instance_valid(_observed_actor) and _observed_actor.has_signal("respawned"):
			if _observed_actor.is_connected("respawned",_on_actor_respawned):
				_observed_actor.disconnect("respawned",_on_actor_respawned)
		_observed_actor = actor
		if actor.has_signal("respawned"):
			actor.connect("respawned",_on_actor_respawned)
		_last_actor_id = 0
	var shape := actor.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape == null or shape.shape == null: return
	var bounds := shape.shape.get_rect()
	var feet := shape.to_global(Vector2(bounds.get_center().x,bounds.end.y))
	var local_feet := to_local(feet)
	var inside := absf(local_feet.x) < puddle_width*0.5 and absf(local_feet.y) < 9.0
	var gm := get_node_or_null("/root/GameManager")
	var room_id: String = str(gm.get("current_room_id")) if gm != null else ""
	var discontinuity := _last_actor_id != actor.get_instance_id() or _room != room_id or feet.distance_to(_last_feet) > 250.0 or _was_dead
	var dead: bool = actor.get("is_dead") == true
	_was_dead = dead
	if discontinuity or dead:
		_last_actor_id = actor.get_instance_id()
		_last_feet = feet
		_room = room_id
		_in_water = inside
		_step_clock = 0.0
		return
	_step_clock += dt
	var travelled := feet.distance_to(_last_feet)
	if enabled and inside and (not _in_water or (travelled > 0.25 and _step_clock > 0.22)):
		add_ripple(local_feet.x)
		_step_clock = 0.0
	_last_feet = feet
	_in_water = inside

func _on_actor_respawned() -> void:
	# Hazard resets can relocate Sam only a few pixels without a dead frame.
	_last_actor_id = 0
	_step_clock = 0.0

func _ellipse(center: Vector2, rx: float, ry: float, color: Color, line_width: float) -> void:
	var points := PackedVector2Array()
	for i in 33:
		var angle := float(i)/32.0*TAU
		points.append(center+Vector2(cos(angle)*rx,sin(angle)*ry))
	draw_polyline(points,color,line_width,true)

func _draw() -> void:
	if not enabled: return
	# Pipe is attached to the right wall; the water never covers the walking edge.
	var pipe := PackedVector2Array([Vector2(100,-180),Vector2(0,-180),drip_source])
	draw_polyline(pipe,Color(0.045,0.075,0.09),6.0,true)
	draw_polyline(pipe,Color(0.22,0.34,0.37,0.7),1.2,true)
	draw_line(drip_source+Vector2(-4,0),drip_source+Vector2(4,0),Color(0.35,0.48,0.5),1.4,true)
	var pool := PackedVector2Array()
	for i in 32:
		var a := float(i)/32.0*TAU
		pool.append(Vector2(cos(a)*puddle_width*0.5,sin(a)*3.2*detail_size+1.0))
	draw_colored_polygon(pool,Color(0.025,0.07,0.085,water_gain*0.7))
	draw_line(Vector2(-puddle_width*0.4,0),Vector2(puddle_width*0.35,0),Color(0.35,0.65,0.71,water_gain*0.48),0.7*detail_size,true)
	draw_line(Vector2(-19,2.0)*detail_size,Vector2(8,2.0)*detail_size,Color(0.52,0.8,0.83,water_gain*0.45),0.6*detail_size,true)
	for ring in _rings:
		if ring.y >= RIPPLE_LIFE: continue
		var t := ring.y/RIPPLE_LIFE
		var radius := minf((3.0+t*20.0)*detail_size,maxf(2.0,puddle_width*0.5-absf(ring.x)-1.0))
		_ellipse(Vector2(ring.x,0),radius,(0.65+t*3.0)*detail_size,Color(0.63,0.87,0.92,(1.0-t)*ripple_gain*0.8),0.65*detail_size)
	if drips_enabled and not _landed:
		var drop_y := drip_source.y+500.0*_drip_time*_drip_time
		if drop_y < 0.0:
			var tail := clampf(_drip_time*9.0,1.0,4.0)*detail_size
			draw_line(Vector2(drip_source.x,drop_y-tail),Vector2(drip_source.x,drop_y),Color(0.75,0.93,0.98,water_gain),0.85*detail_size,true)

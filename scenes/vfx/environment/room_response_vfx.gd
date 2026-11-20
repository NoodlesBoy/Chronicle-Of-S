extends Node2D
## Read-only observation of existing room machinery and accepted keycards.
@export var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
var events: Array[Dictionary] = []
var platform_events := 0
var data_events := 0
var _platforms: Array[Dictionary] = []
var _cards: Array[Dictionary] = []
var _gate: WeakRef

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 10
	# Same room layer as metal art, drawn after it; short packets stay visible
	# along platform edges while the Actors branch still draws Sam in front.
	z_index = 0
	var ink := CanvasItemMaterial.new()
	ink.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = ink

func bind_room(room: Node2D) -> void:
	events.clear(); _platforms.clear(); _cards.clear(); _gate = null
	for node in room.find_children("*","Node2D",true,false):
		var script: Script = node.get_script()
		if script == null: continue
		if script.resource_path.ends_with("/moving_platform.gd"):
			_platforms.append({"node":weakref(node),"at":node.global_position,"sign":0.0})
		elif script.resource_path.ends_with("/data_terminal.gd"):
			_cards.append({"node":weakref(node),"active":bool(node._activated)})
	var gate := room.find_child("R03_LockedGate_ToR04",true,false)
	if gate != null: _gate = weakref(gate)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		for item in _platforms:
			var body = item.node.get_ref()
			if is_instance_valid(body): item.at = body.global_position; item.sign = 0.0

func _physics_process(_dt: float) -> void: observe_platforms()

func observe_platforms() -> void:
	for item in _platforms:
		var body = item.node.get_ref()
		if not is_instance_valid(body): continue
		var jumped: bool = body.global_position.distance_squared_to(item.at) > 250.0*250.0
		item.at = body.global_position
		if jumped or not style.map_response_enabled:
			item.sign = 0.0; continue
		var speed: float = body.constant_linear_velocity.dot(body.move_offset.normalized())
		if absf(speed) < 8.0: continue
		var direction := signf(speed)
		if item.sign != 0.0 and direction != item.sign and style.platform_gain > 0.0:
			platform_events += 1
			_push({"kind":"platform","node":item.node,"at":body.global_position,"age":0.0,"life":0.42})
		item.sign = direction

func _push(event: Dictionary) -> void:
	if events.size() == 6: events.pop_front()
	events.append(event)
	queue_redraw()

func _process(dt: float) -> void:
	for i in range(events.size()-1,-1,-1):
		events[i].age += dt
		if events[i].age >= events[i].life: events.remove_at(i)
	for item in _cards:
		var card = item.node.get_ref()
		if not is_instance_valid(card): continue
		var active: bool = card._activated
		if active and not item.active and style.map_response_enabled and style.data_gain > 0.0:
			var gate = _gate.get_ref() if _gate != null else null
			if is_instance_valid(gate) and not gate.is_queued_for_deletion():
				data_events += 1
				var travel := clampf(card.global_position.distance_to(gate.global_position)/1100.0,0.8,2.2)
				_push({"kind":"data","at":card.global_position,"slot":card.terminal_index,"color":card.get_keycard_color(card.terminal_index),"age":0.0,"duration":travel,"life":travel+0.28})
		item.active = active
	if not style.map_response_enabled: events.clear()
	queue_redraw()

func _path(event: Dictionary, gate: Node2D) -> PackedVector2Array:
	var start: Vector2 = event.at
	var index: int = event.slot-1
	var slide: float = gate._slide_offset
	var end: Vector2 = gate.to_global(Vector2(0,-gate.size.y*0.5+gate.size.y*(0.22+float(index)*0.28)-slide))
	return PackedVector2Array([start,start+Vector2(0,32),Vector2(end.x-40,start.y+32),Vector2(end.x-40,end.y),end])

func _point_at(path: PackedVector2Array, distance: float) -> Vector2:
	for i in range(1,path.size()):
		var length := path[i-1].distance_to(path[i])
		if distance <= length: return path[i-1].lerp(path[i],clampf(distance/maxf(length,0.001),0.0,1.0))
		distance -= length
	return path[-1]

func _draw() -> void:
	if not style.map_response_enabled: return
	for event in events:
		if event.kind == "platform":
			var body = event.node.get_ref()
			if not is_instance_valid(body): continue
			var t: float = event.age/event.life
			var power: float = pow(1.0-t,1.8)*style.platform_gain
			var center: Vector2 = to_local(body.to_global(Vector2(0,body.size.y*0.5+2)))
			var width: float = minf(body.size.x*0.35,72.0)*(0.5+t*0.5)
			var color := Color(0.40,0.87,1.0)
			draw_line(center-Vector2(width,0),center+Vector2(width,0),Color(color,power*0.08),5.0,true)
			draw_line(center-Vector2(width,0),center+Vector2(width,0),Color(color,power),0.85,true)
			for side in [-1.0,1.0]:
				var at: Vector2 = to_local(event.at)+Vector2(side*(12.0+t*35.0),body.size.y*0.5+4+t*13)
				var trail := PackedVector2Array([at-Vector2(9,0),at+Vector2(0,-2),at+Vector2(12,1)])
				draw_polyline(trail,Color(0.55,0.69,0.73,power*0.18),1.1,true)
		else:
			var gate = _gate.get_ref() if _gate != null else null
			if not is_instance_valid(gate): continue
			var path := _path(event,gate)
			var total := 0.0
			for i in range(1,path.size()): total += path[i-1].distance_to(path[i])
			var tint: Color = event.color
			for i in 3:
				var t: float = (event.age-float(i)*0.055)/event.duration
				if t < 0.0 or t > 1.0: continue
				var distance := total*(t*t*(3.0-2.0*t))
				var head := to_local(_point_at(path,distance))
				var tail := to_local(_point_at(path,maxf(0.0,distance-26.0)))
				var power: float = style.data_gain*(1.0-float(i)*0.24)
				draw_line(tail,head,Color(tint,power*0.08),5.0,true)
				draw_line(tail,head,Color(tint,power),1.1,true)
			if event.age >= event.duration:
				var fade: float = 1.0-(event.age-event.duration)/0.28
				var at := to_local(path[-1])
				draw_rect(Rect2(at-Vector2(24,15),Vector2(48,30)),Color(tint,fade*style.data_gain),false,1.1,true)

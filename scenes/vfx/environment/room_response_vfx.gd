extends Node2D
## Read-only observation of existing room machinery and accepted keycards.
const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const DATA_CUE_LIFETIME := 0.68

@export var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
var events: Array[Dictionary] = []
var platform_events := 0
var data_events := 0
var _platforms: Array[Dictionary] = []
var _cards: Array[Dictionary] = []
var _gate: WeakRef
var _glow: Texture2D
var _had_events := false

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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow = PARTICLES.soft_texture()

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
				_push({
					"kind": "data",
					"at": card.to_global(Vector2(0.0, 22.0)),
					"slot": card.terminal_index,
					"color": card.get_keycard_color(card.terminal_index),
					"age": 0.0,
					"life": DATA_CUE_LIFETIME,
				})
		item.active = active
	if not style.map_response_enabled: events.clear()
	var has_events := not events.is_empty()
	if has_events or _had_events:
		_had_events = has_events
		queue_redraw()

func _draw_data_cue(event: Dictionary) -> void:
	var power: float = style.data_gain
	var age: float = event.age
	var tint: Color = event.color
	var at := to_local(event.at)
	var core := tint.lerp(Color.WHITE, 0.65)
	var snap := smoothstep(0.0, 0.035, age) * (1.0 - smoothstep(0.05, 0.27, age))
	draw_texture_rect(_glow, Rect2(at - Vector2(50, 18), Vector2(100, 36)), false, Color(tint, power * 0.9 * snap))
	draw_line(at - Vector2(23, 0), at + Vector2(23, 0), Color(core, power * snap), 2.0, true)

	# A single pass collapses the empty hologram into its base.
	var scan := clampf((age - 0.045) / 0.32, 0.0, 1.0)
	var sweep := smoothstep(0.0, 0.16, scan) * (1.0 - smoothstep(0.66, 1.0, scan))
	var cursor := at + Vector2(0, lerpf(-43.0, -3.0, scan))
	var width := lerpf(26.0, 20.0, scan)
	draw_texture_rect(_glow, Rect2(cursor - Vector2(width + 10.0, 6.0), Vector2(2.0 * width + 20.0, 12.0)), false, Color(tint, power * 0.75 * sweep))
	draw_line(cursor - Vector2(width, 0), cursor + Vector2(width, 0), Color(core, power * sweep), 1.4, true)
	var settle := smoothstep(0.29, 0.36, age) * (1.0 - smoothstep(0.40, DATA_CUE_LIFETIME, age))
	draw_texture_rect(_glow, Rect2(at - Vector2(32, 9), Vector2(64, 18)), false, Color(tint, power * settle))

	var gate = _gate.get_ref() if _gate != null else null
	if not is_instance_valid(gate) or gate.opened:
		return
	var index: int = event.slot - 1
	if not gate._socket_docked[index]:
		return
	# Reinforce the actual socket state at the start of the cue, never before it.
	var arrival := smoothstep(0.10, 0.19, age) * (1.0 - smoothstep(0.24, 0.52, age))
	var socket_y: float = gate.size.y * (-0.28 + float(index) * 0.28) - gate._slide_offset
	var socket := to_local(gate.to_global(Vector2(0, socket_y)))
	for side in [-1.0, 1.0]:
		var led := socket + Vector2(side * 25.0, 0.0)
		draw_texture_rect(_glow, Rect2(led - Vector2(15, 15), Vector2(30, 30)), false, Color(tint, power * arrival))
		draw_line(led + Vector2(0, -7), led + Vector2(0, 7), Color(core, power * arrival * 0.85), 1.6, true)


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
			_draw_data_cue(event)

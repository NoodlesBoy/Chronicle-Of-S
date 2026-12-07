extends Node2D
## Local finite ground wisps and displacement of existing floor mist only.
const WISP := preload("res://scenes/vfx/environment/ground_wisp.gdshader")
@export var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
var impulses: Array[Dictionary] = []
var _wisps: Array[Dictionary] = []
var _cursor := 0
var _mist: Array[Dictionary] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = -1
	for i in 8:
		var node := MeshInstance2D.new()
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var quad := QuadMesh.new(); quad.size = Vector2.ONE; node.mesh = quad
		var ink := ShaderMaterial.new(); ink.shader = WISP; node.material = ink
		node.visible = false
		add_child(node)
		_wisps.append({"node":node,"age":2.0,"life":0.7,"at":Vector2.ZERO,"side":1.0,"strength":0.0})
	set_process(false)

func bind_room(room: Node) -> void:
	reset_response()
	_mist.clear()
	if not is_instance_valid(room): return
	for mesh in room.find_children("FloorMist","MeshInstance2D",true,false):
		_mist.append({"node":weakref(mesh),"ink":null})

func emit_wake(at: Vector2, strength: float = 1.0) -> void:
	if not style.response_enabled or style.wake_gain <= 0.0: return
	strength = clampf(strength,0.0,1.5)
	if strength <= 0.0: return
	if impulses.size() == 3: impulses.pop_front()
	impulses.append({"at":at,"age":0.0,"strength":strength})
	for side in [-1.0,1.0]:
		var w: Dictionary = _wisps[_cursor]
		w.at = at; w.age = 0.0; w.life = 0.62+strength*0.12
		w.side = side; w.strength = strength
		_cursor = (_cursor+1)%_wisps.size()
	_update_wisps()
	_update_mist()
	set_process(true)

func active_wisps() -> int:
	var count := 0
	for w in _wisps:
		if w.node.visible: count += 1
	return count

func _process(dt: float) -> void:
	if not style.response_enabled or style.wake_gain <= 0.0:
		reset_response(); return
	var any_wisp := false
	for w in _wisps:
		if float(w.age) < float(w.life):
			w.age += dt
			if float(w.age) < float(w.life):
				any_wisp = true
	for stamp in impulses: stamp.age += dt
	for i in range(impulses.size()-1,-1,-1):
		if impulses[i].age >= 0.8: impulses.remove_at(i)
	_update_wisps()
	_update_mist()
	if not any_wisp and impulses.is_empty():
		set_process(false)

func _update_wisps() -> void:
	for i in _wisps.size():
		var w: Dictionary = _wisps[i]
		var node: MeshInstance2D = w.node
		var t: float = clampf(w.age/w.life,0.0,1.0)
		node.visible = t < 1.0 and style.response_enabled
		if not node.visible: continue
		var ease := 1.0-pow(1.0-t,2.0)
		var force: float = w.strength
		node.global_position = w.at+Vector2(w.side*(10.0+ease*(36.0+force*27.0)),-7.0-ease*(3.0+force*4.0))
		node.scale = Vector2((68.0+force*35.0)*(0.55+ease*0.7),(20.0+force*11.0)*(0.65+ease*0.6))
		node.modulate = Color(style.dust_tint,style.dust_tint.a*style.wake_gain*force)
		node.material.set_shader_parameter("phase",t)
		node.material.set_shader_parameter("seed",float(i)*2.71)
		node.material.set_shader_parameter("side",w.side)

func _clear_ink(ink: ShaderMaterial) -> void:
	if ink == null: return
	for key in ["wake_a","wake_b","wake_c"]: ink.set_shader_parameter(key,Vector4.ZERO)

func _update_mist() -> void:
	for item in _mist:
		var mesh = item.node.get_ref()
		var ink: ShaderMaterial = mesh.material if is_instance_valid(mesh) and mesh.material is ShaderMaterial else null
		if item.ink != ink:
			_clear_ink(item.ink)
			# Inspector assignments may reuse a material also used by another floor
			# or clip. Own our parameters without changing that shared source.
			if ink != null:
				ink = ink.duplicate()
				ink.resource_local_to_scene = true
				mesh.material = ink
			item.ink = ink
		if ink == null or not mesh.mesh is QuadMesh: continue
		var size: Vector2 = mesh.mesh.size
		if size.x <= 0.0 or size.y <= 0.0: continue
		ink.set_shader_parameter("wake_extent",size*mesh.global_transform.get_scale().abs())
		var keys := ["wake_a","wake_b","wake_c"]
		for i in 3:
			var value := Vector4.ZERO
			if i < impulses.size():
				var stamp: Dictionary = impulses[i]
				var uv: Vector2 = mesh.to_local(stamp.at)/size+Vector2(0.5,0.5)
				var t: float = stamp.age/0.8
				value = Vector4(uv.x,uv.y,lerpf(24.0,style.wake_radius,t),pow(1.0-t,1.5)*stamp.strength*style.wake_gain)
			ink.set_shader_parameter(keys[i],value)

func reset_response() -> void:
	impulses.clear()
	for w in _wisps:
		w.age = 2.0
		w.node.visible = false
	for item in _mist:
		_clear_ink(item.ink)
	set_process(false)

func _exit_tree() -> void: reset_response()

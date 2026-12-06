extends Node
## Runtime-only VFX owner. Room scenes, terrain and actors are never changed on disk.
const LAYOUTS := preload("res://scenes/vfx/environment/environment_overlay_layouts.gd")
const OVERLAY := preload("res://scenes/vfx/environment/environment_overlay.tscn")
const ELECTRICAL := preload("res://scenes/vfx/environment/room_electrical_field.gd")
const LAB := preload("res://scenes/vfx/environment/lab_atmosphere.tscn")
const RESPONSE := preload("res://scenes/vfx/environment/room_response_vfx.gd")
const ATMOSPHERE := preload("res://scenes/vfx/environment/map_atmosphere.gd")
@export var enabled := true
@export var electrical_accents_enabled := false
const CYBER_DETAILS := preload("res://scenes/vfx/environment/cyberpunk_details.gd")
const MAP1_ULTRA := preload("res://scenes/vfx/map1_ultra/map1_ultra_director.gd")
const ROOM_OVERLAY_PATHS := {
	"Hanoi_R01": "res://assets/vfx/world/r01_environment_overlay.tres",
	"Hanoi_R02": "res://assets/vfx/world/r02_environment_overlay.tres",
	"Hanoi_R03": "res://assets/vfx/world/r03_environment_overlay.tres",
}
var _room_overlay_profiles: Dictionary = {}
const ARC_LAYER := 2
var _cyber_room: Node
var _cyber_details: Node2D
var _ultra_room: Node
var _map1_ultra: Node2D
var _room: Node
var _effects: Node2D
var _electrical: Node2D
var _lab: Node2D
var _response: Node2D
var _atmosphere: Node2D
var _depth: Node2D
var _poll := 0.0

func _ready() -> void:
	# Room structure can change during a paused intro; the attached visual roots
	# remain PAUSABLE so this only maintains ownership, never their animation.
	process_mode = Node.PROCESS_MODE_ALWAYS
	sync_room.call_deferred()

func _process(dt: float) -> void:
	_poll += dt
	if _poll >= 0.1:
		_poll = 0.0
		sync_room()

func sync_room() -> void:
	var game := get_parent().get_parent()
	if game == null or not game.has_method("load_room"): return
	var room: Node = game.get("current_room")
	var id: String = str(game.get("current_room_id"))
	var player_actor := game.get("player") as Node2D
	_sync_cyber(room, id, player_actor)
	_sync_map1_ultra(room, id, player_actor)
	if not enabled or not is_instance_valid(room) or not LAYOUTS.ROOMS.has(id):
		_clear()
		_room = null
		return
	if _room == room and is_instance_valid(_effects) and _effects.is_inside_tree() \
			and is_instance_valid(_electrical) == electrical_accents_enabled: return
	_clear()
	_room = room
	_effects = Node2D.new()
	_effects.name = "EnvironmentOverlays"
	room.add_child(_effects)
	var profile: Resource = _room_overlay_profiles.get(id)
	if profile == null:
		var prof_path: String = str(ROOM_OVERLAY_PATHS.get(id, "res://assets/vfx/world/" + id.trim_prefix("Hanoi_").to_lower() + "_environment_overlay.tres"))
		if ResourceLoader.exists(prof_path):
			profile = load(prof_path)
			if profile != null:
				_room_overlay_profiles[id] = profile
	var index := 0
	for item in LAYOUTS.ROOMS[id]:
		var zone = OVERLAY.instantiate()
		zone.name = item["name"]
		zone.position = item["origin"]
		zone.style = profile
		zone.layers = item["layers"] if electrical_accents_enabled else (int(item["layers"]) & ~ARC_LAYER)
		zone.phase_offset = float(index)*0.73
		zone.area = Rect2(-10,-500,float(item["span"]),500)
		zone.floor_mist_enabled = item["floor"]
		zone.light_origin = Vector2(60,8)
		zone.arc_origin = Vector2(minf(float(item["span"])*0.65,600.0),8)
		zone.dust_source = Vector2(minf(float(item["span"])*0.5,400.0),float(item["ceiling"])+2)
		_effects.add_child(zone)
		index += 1
	if electrical_accents_enabled:
		_electrical = Node2D.new()
		_electrical.set_script(ELECTRICAL)
		_electrical.name = "ElectricalAccents"
		room.add_child(_electrical)
		_electrical.bind_room(room,LAYOUTS.ROOMS[id])
	if id == "Hanoi_R02" and not room.has_node("LabAtmosphere"):
		_lab = LAB.instantiate()
		_lab.name = "LabAtmosphere"
		_lab.position = Vector2(3120,1140)
		room.add_child(_lab)
	_response = RESPONSE.new()
	_response.name = "RoomResponse"
	room.add_child(_response)
	_response.bind_room(room)
	_atmosphere = ATMOSPHERE.new()
	_atmosphere.name = "MapAtmosphere"
	room.add_child(_atmosphere)
	_atmosphere.bind_room(room,id)
	_depth = preload("res://scenes/vfx/environment/foreground_depth.gd").new()
	_depth.name = "ForegroundDepth"
	room.add_child(_depth)
	_depth.bind_actor(game.get("player"))
	var ground = get_parent().get_node_or_null("GroundResponse")
	if ground != null: ground.bind_room(room)

func _clear() -> void:
	var ground = get_parent().get_node_or_null("GroundResponse") if get_parent() != null else null
	if ground != null: ground.bind_room(null)
	# Detach now so a same-frame re-enable can reuse the stable node names.
	# Only roots created by this adapter are owned here; scene-authored Lab packs stay intact.
	for owned in [_depth, _atmosphere, _response, _lab, _electrical, _effects]:
		if is_instance_valid(owned):
			if owned.get_parent() != null:
				owned.get_parent().remove_child(owned)
			if not owned.is_queued_for_deletion():
				owned.queue_free()
	_depth = null
	_lab = null
	_response = null
	_atmosphere = null
	_electrical = null
	_effects = null

func _sync_cyber(room: Node, id: String, actor: Node2D) -> void:
	var key := CYBER_DETAILS.room_key(id)
	if not enabled or not is_instance_valid(room) or not CYBER_DETAILS.ROOMS.has(key):
		_clear_cyber()
		return
	if _cyber_room == room and is_instance_valid(_cyber_details):
		return
	_clear_cyber()
	_cyber_room = room
	_cyber_details = CYBER_DETAILS.new()
	_cyber_details.name = "CyberpunkDetails"
	room.add_child(_cyber_details)
	_cyber_details.bind_room(room, key, actor)


func _clear_cyber() -> void:
	if is_instance_valid(_cyber_details):
		if _cyber_details.get_parent() != null:
			_cyber_details.get_parent().remove_child(_cyber_details)
		_cyber_details.queue_free()
	_cyber_details = null
	_cyber_room = null


func _sync_map1_ultra(room: Node, id: String, actor: Node2D) -> void:
	if not enabled or not is_instance_valid(room) or not (room is Node2D) or not MAP1_ULTRA.supports_room(id):
		_clear_map1_ultra()
		return
	if _ultra_room == room and is_instance_valid(_map1_ultra):
		return
	_clear_map1_ultra()
	_ultra_room = room
	_map1_ultra = MAP1_ULTRA.new()
	_map1_ultra.name = "Map1UltraVFX"
	room.add_child(_map1_ultra)
	_map1_ultra.bind_room(room as Node2D, id, actor)


func _clear_map1_ultra() -> void:
	if is_instance_valid(_map1_ultra):
		if _map1_ultra.get_parent() != null:
			_map1_ultra.get_parent().remove_child(_map1_ultra)
		_map1_ultra.queue_free()
	_map1_ultra = null
	_ultra_room = null


func _exit_tree() -> void:
	_clear()
	_clear_cyber()
	_clear_map1_ultra()

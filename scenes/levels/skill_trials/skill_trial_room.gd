@tool
extends "res://scenes/world/room_base.gd"

@export var required_skill := "dash"
var _player_ref: CharacterBody2D
var _waypoints: Array[Node] = []

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	if has_node("Waypoints"):
		_waypoints = $Waypoints.get_children()
	elif has_node("MocLoTrinh"):
		_waypoints = $MocLoTrinh.get_children()
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and not required_skill.is_empty():
		gm.unlocked_skills.clear()
		match required_skill:
			"dash":
				gm.unlocked_skills["dash"] = true
			"double_jump":
				gm.unlocked_skills["dash"] = true
				gm.unlocked_skills["double_jump"] = true
			"air_dash":
				gm.unlocked_skills["dash"] = true
				gm.unlocked_skills["double_jump"] = true
				gm.unlocked_skills["air_dash"] = true
			_:
				gm.unlocked_skills[required_skill] = true
		gm.skills_changed.emit()

func _physics_process(_dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as CharacterBody2D
	var player := _player_ref
	if not is_instance_valid(player) or not player.is_on_floor():
		return
	if not _waypoints.is_empty():
		for marker in _waypoints:
			if marker is Marker2D and player.global_position.x >= marker.global_position.x - 40.0:
				if marker.global_position.x > player.respawn_position.x:
					player.respawn_position = marker.global_position

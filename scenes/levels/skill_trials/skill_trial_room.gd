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
		var temp_skills: Dictionary = {}
		match required_skill:
			"dash":
				temp_skills["dash"] = true
			"double_jump":
				temp_skills["dash"] = true
				temp_skills["double_jump"] = true
			"air_dash":
				temp_skills["dash"] = true
				temp_skills["double_jump"] = true
				temp_skills["air_dash"] = true
			_:
				temp_skills[required_skill] = true
		if gm.has_method("set_trial_temp_skills"):
			gm.set_trial_temp_skills(temp_skills)

func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if gm.has_method("clear_trial_temp_skills"):
			gm.clear_trial_temp_skills()
		gm.in_skill_trial = false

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

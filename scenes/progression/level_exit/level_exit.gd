@tool
extends Area2D

var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref

@export var target_room: String = ""
@export var entry_marker: String = "default"
@export var transition_delay: float = 0.15

var activated: bool = false

func _ready() -> void:
	if has_node("AnimatedSprite2D"):
		$AnimatedSprite2D.play("Idle")
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if activated or not body.is_in_group("player"):
		return
	activated = true
	if progression != null and progression.has_method("isolate_menu_input"):
		progression.isolate_menu_input(body)
	if transition_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(transition_delay).timeout
	if not is_inside_tree():
		return
	if progression != null and bool(progression.get("in_skill_trial")):
		progression.call_deferred("complete_skill_trial")
		return
	if not target_room.is_empty():
		var world := get_tree().get_first_node_in_group("world_controller")
		if world != null:
			world.call_deferred("enter_room", target_room, entry_marker)
			return
	if progression != null:
		progression.call_deferred("complete_skill_trial")

extends Area2D

signal struck(damage: int, direction: Vector2, point: Vector2)
@export var receiver: Node
@export var pogo_enabled := true

func _ready() -> void:
	if receiver == null:
		receiver = get_parent()

func get_combat_id() -> int:
	var target := receiver if is_instance_valid(receiver) else get_parent()
	return target.get_instance_id() if is_instance_valid(target) else get_instance_id()

func receive_hit(damage: int, direction: Vector2, point: Vector2) -> bool:
	var target := receiver if is_instance_valid(receiver) else get_parent()
	if is_instance_valid(target) and target.has_method("receive_hit"):
		if not target.receive_hit(damage, direction, point):
			return false
	struck.emit(damage, direction, point)
	return true

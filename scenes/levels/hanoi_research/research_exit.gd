@tool
extends "res://scenes/progression/level_exit/level_exit.gd"

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or progression == null:
		return
	if not progression.get_meta("collected_hanoi_data_2", false):
		progression.notice.emit("Cần thu dữ liệu nghiên cứu trong R05 để mở lối ra.")
		return
	super._on_body_entered(body)

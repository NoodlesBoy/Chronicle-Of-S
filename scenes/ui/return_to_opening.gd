extends Button

@export var target_room := "Hanoi_R01"
@export var target_scene := "res://scenes/main/main.tscn"

func _ready() -> void:
	pressed.connect(func():
		if not target_room.is_empty():
			get_tree().set_meta("opening_start_room", target_room)
		get_tree().change_scene_to_file(target_scene)
	)

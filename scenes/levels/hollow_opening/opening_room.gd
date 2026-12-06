@tool
extends "res://scenes/world/room_base.gd"

func _ready() -> void:
	super._ready()
	if not Engine.is_editor_hint():
		var spawn_preview := get_node_or_null("DiemXuatPhat/MacDinh/HinhCanhSam")
		if spawn_preview != null:
			spawn_preview.visible = false

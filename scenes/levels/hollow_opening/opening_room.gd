@tool
extends Node2D
@export var room_id := "Opening"
@export var room_title := "KING'S PASS"
@export var camera_bounds := Rect2(0, 0, 8400, 3840):
	set(value):
		camera_bounds = value
		if is_node_ready():
			_sync_room_bounds()

func _ready() -> void:
	_sync_room_bounds()
	if Engine.is_editor_hint():
		return
	var spawn_preview := get_node_or_null("DiemXuatPhat/MacDinh/HinhCanhSam")
	if spawn_preview != null:
		spawn_preview.visible = false
	if get_parent() == get_tree().root:
		call_deferred("launch_standalone_preview")
		return
	if has_meta("auto_unlock_traversal_skills") and bool(get_meta("auto_unlock_traversal_skills")):
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("unlock_all_skills"):
			gm.call_deferred("unlock_all_skills")

func _sync_room_bounds() -> void:
	if not has_meta("sync_template_bounds"):
		return
	var backdrop := get_node_or_null("Backdrop")
	if backdrop == null:
		backdrop = get_node_or_null("PhongNen")
	if backdrop != null:
		backdrop.bounds = camera_bounds
		backdrop.queue_redraw()
	var mid_y := camera_bounds.position.y + camera_bounds.size.y * 0.5
	if has_node("RoomBoundary/Left") and has_node("RoomBoundary/Right"):
		$RoomBoundary/Left.position = Vector2(camera_bounds.position.x - 40.0, mid_y)
		$RoomBoundary/Right.position = Vector2(camera_bounds.end.x + 40.0, mid_y)
	elif has_node("GioiHanPhong/TuongTrai") and has_node("GioiHanPhong/TuongPhai"):
		$GioiHanPhong/TuongTrai.position = Vector2(camera_bounds.position.x - 40.0, mid_y)
		$GioiHanPhong/TuongPhai.position = Vector2(camera_bounds.end.x + 40.0, mid_y)

func launch_standalone_preview() -> void:
	if not is_inside_tree() or get_parent() != get_tree().root:
		return
	get_tree().set_meta("opening_start_room", room_id)
	if not scene_file_path.is_empty():
		get_tree().set_meta("opening_start_scene", scene_file_path)
	get_tree().change_scene_to_file("res://scenes/main/main.tscn")

extends Node

const DialogueBox = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const INTRO_SHOWN := &"s1_intro_shown"

@export_group("💬 Lời thoại KCC Mở Đầu (R01 Intro)")
@export var speaker: Area2D
## Nếu điền lời thoại vào đây trên Inspector, cảnh mở đầu R01 sẽ dùng lời thoại này; nếu để trống sẽ tự lấy lời thoại từ node KienCunCon.
@export_multiline var override_intro_lines: PackedStringArray = []
## Nhập nhanh nhiều dòng (mỗi dòng Enter là 1 hộp thoại). Nếu để trống sẽ dùng override_intro_lines hoặc lời thoại của KienCunCon.
@export_multiline var override_intro_text: String = ""

var _camera: Camera2D
var _start_position: Vector2
var _start_zoom: Vector2
var _interpolation_mode: int

func _ready() -> void:
	if _should_skip_intro_and_hide_kcc():
		GameManager.set_meta(INTRO_SHOWN, true)
		if is_instance_valid(speaker):
			speaker.visible = false
			speaker.queue_free()
		return
	_play.call_deferred()

func _should_skip_intro_and_hide_kcc() -> bool:
	if GameManager.get_meta(INTRO_SHOWN, false):
		return true
	if GameManager.get_meta("s1_color_unlocked", false) or GameManager.get_meta("r01_has_crowbar", false):
		return true
	if GameManager.has_skill("dash") or GameManager.has_skill("double_jump") or GameManager.has_skill("air_dash"):
		GameManager.set_meta("s1_color_unlocked", true)
		return true
	return false

func _play() -> void:
	var world := get_tree().get_first_node_in_group("world_controller")
	if world == null or world.current_room != get_parent() or not is_instance_valid(speaker):
		return
	var player := world.get("player") as Node2D
	if is_instance_valid(player) and (player.global_position.y < 950.0 or player.global_position.x < -3000.0):
		GameManager.set_meta(INTRO_SHOWN, true)
		GameManager.set_meta("s1_color_unlocked", true)
		speaker.visible = false
		speaker.queue_free()
		return
	if get_tree().paused or _should_skip_intro_and_hide_kcc():
		if is_instance_valid(speaker):
			speaker.visible = false
			speaker.queue_free()
		return
	GameManager.set_meta(INTRO_SHOWN, true)
	_camera = world.camera
	_start_position = _camera.global_position
	_start_zoom = _camera.zoom
	_interpolation_mode = _camera.physics_interpolation_mode
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().paused = true

	var closeup_zoom := _start_zoom * 1.8
	var half_view := _camera.get_viewport_rect().size / closeup_zoom * 0.5
	var room_bounds: Rect2 = world.current_room.camera_bounds
	var focus := (speaker.global_position - Vector2(0, 34)).clamp(
		room_bounds.position + half_view, room_bounds.end - half_view)
	await _pan_to(focus, closeup_zoom, 0.9)

	var box := DialogueBox.new()
	add_child(box)
	var lines_to_show := _resolve_intro_lines()
	var style_cfg: Dictionary = speaker.call("get_textbox_style_config") if speaker.has_method("get_textbox_style_config") else {}
	var center_txt: bool = bool(speaker.get("textbox_center_text")) if "textbox_center_text" in speaker else false
	box.open_dialogue(speaker.npc_name, lines_to_show, speaker.dialogue_portrait, world.player, center_txt, style_cfg)
	await box.closed
	await _pan_to(_start_position, _start_zoom, 0.65)
	_restore_camera()
	GameManager.isolate_menu_input(world.player)

func _resolve_intro_lines() -> PackedStringArray:
	var result := PackedStringArray()
	if not override_intro_text.strip_edges().is_empty():
		for raw_line in override_intro_text.split("\n"):
			var trimmed := raw_line.strip_edges()
			if not trimmed.is_empty():
				result.append(trimmed)
		if not result.is_empty():
			return result
	for line in override_intro_lines:
		if not line.strip_edges().is_empty():
			result.append(line)
	if not result.is_empty():
		return result
	if is_instance_valid(speaker) and speaker.has_method("get_configured_dialogue_lines"):
		return speaker.call("get_configured_dialogue_lines")
	if is_instance_valid(speaker) and "dialogue_lines" in speaker:
		return speaker.dialogue_lines
	return result

func _pan_to(position: Vector2, zoom: Vector2, duration: float) -> void:
	var from_position := _camera.global_position
	var from_zoom := _camera.zoom
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(weight: float) -> void:
		_camera.global_position = from_position.lerp(position, weight)
		_camera.zoom = from_zoom.lerp(zoom, weight)
		_camera.force_update_scroll()
	, 0.0, 1.0, duration)
	await tween.finished

func _restore_camera() -> void:
	if not is_instance_valid(_camera):
		return
	_camera.global_position = _start_position
	_camera.zoom = _start_zoom
	_camera.physics_interpolation_mode = _interpolation_mode
	_camera.reset_physics_interpolation()
	_camera.force_update_scroll()
	_camera = null
	get_tree().paused = false

func _exit_tree() -> void:
	_restore_camera()

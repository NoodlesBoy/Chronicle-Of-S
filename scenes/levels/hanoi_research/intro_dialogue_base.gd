extends Node
class_name IntroDialogueBase

## Shared camera-pan + KCC dialogue intro controller for Hanoi R02/R03 cutscenes.
const DialogueBox = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const DEFAULT_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")

@export_group("💬 Lời thoại KCC (Chỉnh trong Inspector)")
@export var speaker_name: String = "Kiên Cún Con"
@export var speaker_portrait: Texture2D = DEFAULT_PORTRAIT
@export_multiline var dialogue_lines: PackedStringArray = PackedStringArray()
@export_multiline var quick_dialogue_text: String = ""

@export_group("🎨 Giao diện Textbox (Chỉnh trong Inspector)")
@export var textbox_size: Vector2 = Vector2(920.0, 218.0)
@export var textbox_bottom_margin: float = 32.0
@export var textbox_bg_color: Color = Color(0.03, 0.07, 0.13, 0.97)
@export var textbox_border_color: Color = Color(0.28, 0.86, 0.96, 1.0)
@export_range(0, 12, 1) var textbox_border_width: int = 2
@export_range(0, 32, 1) var textbox_corner_radius: int = 10
@export var textbox_backdrop_color: Color = Color(0.01, 0.03, 0.06, 0.55)
@export_range(10, 40, 1) var textbox_speaker_font_size: int = 18
@export var textbox_speaker_color: Color = Color(0.45, 0.95, 1.0, 1.0)
@export_range(12, 42, 1) var textbox_body_font_size: int = 19
@export var textbox_body_color: Color = Color(0.95, 0.98, 1.0, 1.0)
@export var textbox_center_text: bool = false
@export_range(5.0, 200.0, 1.0) var textbox_typing_speed: float = 34.0
@export var textbox_show_portrait: bool = true
@export_range(48.0, 240.0, 2.0) var textbox_portrait_size: float = 124.0
@export var textbox_next_button_text: String = "TIẾP TỤC"
@export var textbox_close_button_text: String = "TIẾP TỤC"

var _camera: Camera2D
var _start_position: Vector2
var _start_zoom: Vector2
var _interpolation_mode: int
var _room_bounds: Rect2
var _cam_tween: Tween

func _wait_for_cutscene_ready(skip_fn: Callable) -> Node:
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if tree == null:
		return null
	var world := tree.get_first_node_in_group("world_controller")
	if world == null or world.get("current_room") != get_parent():
		return null
	while is_inside_tree() and is_instance_valid(world) and bool(world.get("transitioning")):
		var step_tree := get_tree()
		if step_tree == null:
			return null
		await step_tree.process_frame
	if not is_inside_tree():
		return null
	tree = get_tree()
	if tree == null or tree.paused or skip_fn.call():
		return null
	if not is_instance_valid(world) or world.get("current_room") != get_parent():
		return null
	return world

func _begin_camera_cutscene(world: Node) -> bool:
	_camera = world.get("camera") as Camera2D
	if not is_instance_valid(_camera):
		return false
	_start_position = _camera.global_position
	_start_zoom = _camera.zoom
	_interpolation_mode = _camera.physics_interpolation_mode
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var current_room_node := world.get("current_room") as Node2D
	_room_bounds = current_room_node.get("camera_bounds") as Rect2
	get_tree().paused = true
	return true

func _clamp_focus(raw_pos: Vector2, zoom_val: Vector2) -> Vector2:
	if not is_instance_valid(_camera):
		return raw_pos
	var half_view: Vector2 = _camera.get_viewport_rect().size / zoom_val * 0.5
	var min_b: Vector2 = _room_bounds.position + half_view
	var max_b: Vector2 = _room_bounds.end - half_view
	if min_b.x > max_b.x:
		var mx := _room_bounds.get_center().x
		min_b.x = mx; max_b.x = mx
	if min_b.y > max_b.y:
		var my := _room_bounds.get_center().y
		min_b.y = my; max_b.y = my
	return raw_pos.clamp(min_b, max_b)

func get_configured_dialogue_lines() -> PackedStringArray:
	var result := PackedStringArray()
	if not quick_dialogue_text.strip_edges().is_empty():
		for raw_line in quick_dialogue_text.split("\n"):
			var trimmed := raw_line.strip_edges()
			if not trimmed.is_empty():
				result.append(trimmed)
		if not result.is_empty():
			return result
	for line in dialogue_lines:
		if not line.strip_edges().is_empty():
			result.append(line)
	return result

func get_textbox_style_config() -> Dictionary:
	return {
		"box_size": textbox_size, "box_width": textbox_size.x, "box_height": textbox_size.y,
		"bottom_margin": textbox_bottom_margin, "box_bottom_margin": textbox_bottom_margin,
		"bg_color": textbox_bg_color, "border_color": textbox_border_color,
		"border_width": textbox_border_width, "corner_radius": textbox_corner_radius,
		"backdrop_color": textbox_backdrop_color, "speaker_font_size": textbox_speaker_font_size,
		"speaker_color": textbox_speaker_color, "body_font_size": textbox_body_font_size,
		"body_color": textbox_body_color, "center_text": textbox_center_text,
		"typing_speed": textbox_typing_speed, "show_portrait": textbox_show_portrait,
		"portrait_size": textbox_portrait_size, "next_button_text": textbox_next_button_text,
		"close_button_text": textbox_close_button_text,
	}

func _pan_to(position: Vector2, zoom: Vector2, duration: float) -> void:
	if not is_instance_valid(_camera):
		return
	if _cam_tween != null and _cam_tween.is_running():
		_cam_tween.kill()
	var from_pos: Vector2 = _camera.global_position
	var from_zoom: Vector2 = _camera.zoom
	_cam_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_cam_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_method(func(w: float) -> void:
		if is_instance_valid(_camera):
			_camera.global_position = from_pos.lerp(position, w)
			_camera.zoom = from_zoom.lerp(zoom, w)
			_camera.force_update_scroll()
	, 0.0, 1.0, duration)
	await _cam_tween.finished

func _restore_camera() -> void:
	if _cam_tween != null and _cam_tween.is_running():
		_cam_tween.kill()
	if not is_instance_valid(_camera):
		return
	_camera.global_position = _start_position
	_camera.zoom = _start_zoom
	_camera.physics_interpolation_mode = _interpolation_mode
	_camera.reset_physics_interpolation()
	_camera.force_update_scroll()
	_camera = null
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false

func _exit_tree() -> void:
	_restore_camera()

extends Node

const DialogueBox = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const DEFAULT_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const INTRO_SHOWN := &"r03_entry_intro_shown"

@export_group("🎥 Camera & Mục tiêu Zoom (R03 Entry Intro)")
## Hệ số phóng đại Camera khi lia lên khu vực Thang máy / Cổng khóa góc trên bên phải (Câu 1).
@export_range(1.0, 3.0, 0.05) var elevator_zoom_multiplier: float = 1.45
## Hệ số phóng đại Camera khi zoom vào các Keycard (Câu 2).
@export_range(1.0, 3.0, 0.05) var keycard_zoom_multiplier: float = 1.75
## Hệ số phóng đại Camera khi zoom về lối sang phòng Boss M7 (Câu 3).
@export_range(1.0, 3.0, 0.05) var m7_door_zoom_multiplier: float = 1.60

@export_group("💬 Lời thoại KCC Hướng Dẫn R03 (Chỉnh trong Inspector)")
## Tên nhân vật hiển thị trên khung Textbox.
@export var speaker_name: String = "Kiên Cún Con"
## Ảnh chân dung hiển thị trong khung Textbox.
@export var speaker_portrait: Texture2D = DEFAULT_PORTRAIT
## Danh sách từng câu thoại hướng dẫn đường đi R03 (Mỗi phần tử là 1 trang hộp thoại).
@export_multiline var dialogue_lines: PackedStringArray = PackedStringArray([
	"Tốt lắm Sam, tôi có 1 món quà muốn dành cho bạn, hãy gặp tôi ở tầng trên nhé! Thang máy ở ngay phía trên bên phải phòng này thôi.",
	"Ối chết! Tôi để rơi mất 3 chiếc thẻ từ để mở khoá thang máy mất rồi",
	"Chắc chắn là tôi chỉ để rơi ở phòng này thôi. Bạn tìm giúp tôi nhé. Tôi chắc chắn 1 trong 3 chiếc đang nằm tại căn phòng phía tay trái, bạn lấy chìa khoá nó ở cuối hàng lang này nhé."
])
## Nhập nhanh lời thoại nhiều dòng (Mỗi dòng xuống hàng bằng Enter sẽ tự động tách thành 1 trang hộp thoại). Nếu để trống sẽ dùng danh sách dialogue_lines ở trên.
@export_multiline var quick_dialogue_text: String = ""

@export_group("🎨 Giao diện Textbox (Chỉnh trong Inspector)")
## Chiều rộng và chiều cao khung Textbox (px).
@export var textbox_size: Vector2 = Vector2(920.0, 218.0)
## Khoảng cách từ đáy màn hình lên đáy Textbox (px).
@export var textbox_bottom_margin: float = 32.0
## Màu nền của khung Textbox.
@export var textbox_bg_color: Color = Color(0.03, 0.07, 0.13, 0.97)
## Màu viền của khung Textbox.
@export var textbox_border_color: Color = Color(0.28, 0.86, 0.96, 1.0)
## Độ dày viền khung Textbox (px).
@export_range(0, 12, 1) var textbox_border_width: int = 2
## Độ bo góc khung Textbox (px).
@export_range(0, 32, 1) var textbox_corner_radius: int = 10
## Màu lớp phủ mờ toàn màn hình phía sau Textbox.
@export var textbox_backdrop_color: Color = Color(0.01, 0.03, 0.06, 0.55)
## Cỡ chữ tên nhân vật trong Textbox.
@export_range(10, 40, 1) var textbox_speaker_font_size: int = 18
## Màu chữ tên nhân vật trong Textbox.
@export var textbox_speaker_color: Color = Color(0.45, 0.95, 1.0, 1.0)
## Cỡ chữ nội dung lời thoại.
@export_range(12, 42, 1) var textbox_body_font_size: int = 19
## Màu chữ nội dung lời thoại.
@export var textbox_body_color: Color = Color(0.95, 0.98, 1.0, 1.0)
## Căn giữa chữ nội dung lời thoại trong Textbox (tắt để căn lề trái).
@export var textbox_center_text: bool = false
## Tốc độ chạy chữ (số ký tự mỗi giây).
@export_range(5.0, 200.0, 1.0) var textbox_typing_speed: float = 34.0
## Hiển thị ảnh chân dung (Portrait) trong Textbox.
@export var textbox_show_portrait: bool = true
## Kích thước khung ảnh chân dung (px).
@export_range(48.0, 240.0, 2.0) var textbox_portrait_size: float = 124.0
## Chữ trên nút qua câu tiếp theo.
@export var textbox_next_button_text: String = "TIẾP TỤC"
## Chữ trên nút ở câu cuối cùng.
@export var textbox_close_button_text: String = "TIẾP TỤC"

var _camera: Camera2D
var _start_position: Vector2
var _start_zoom: Vector2
var _interpolation_mode: int
var _room_bounds: Rect2
var _cam_tween: Tween
var _stage_seq_id: int = 0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if _should_skip_intro():
		GameManager.set_meta(INTRO_SHOWN, true)
		return
	_play.call_deferred()

func _should_skip_intro() -> bool:
	if bool(GameManager.get_meta(INTRO_SHOWN, false)):
		return true
	if bool(GameManager.get_meta("r03_data_gate_opened", false)):
		return true
	return false

func _play() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	var world := tree.get_first_node_in_group("world_controller")
	if world == null or world.get("current_room") != get_parent():
		return

	# Chờ hiệu ứng chuyển phòng (fade-in) hoàn tất trước khi hiện hộp thoại hướng dẫn R03
	while is_inside_tree() and is_instance_valid(world) and bool(world.get("transitioning")):
		var step_tree := get_tree()
		if step_tree == null:
			return
		await step_tree.process_frame

	if not is_inside_tree():
		return
	tree = get_tree()
	if tree == null or tree.paused or _should_skip_intro():
		return
	if not is_instance_valid(world) or world.get("current_room") != get_parent():
		return

	_camera = world.get("camera") as Camera2D
	if not is_instance_valid(_camera):
		return

	GameManager.set_meta(INTRO_SHOWN, true)
	_start_position = _camera.global_position
	_start_zoom = _camera.zoom
	_interpolation_mode = _camera.physics_interpolation_mode
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var current_room_node := world.get("current_room") as Node2D
	_room_bounds = current_room_node.get("camera_bounds") as Rect2
	tree.paused = true

	var box := DialogueBox.new()
	add_child(box)
	box.line_changed.connect(_on_dialogue_line_changed)
	var lines_to_show: PackedStringArray = get_configured_dialogue_lines()
	var style_cfg: Dictionary = get_textbox_style_config()
	var player_node := world.get("player") as Node
	box.open_dialogue(speaker_name, lines_to_show, speaker_portrait, player_node, textbox_center_text, style_cfg)

	await box.closed
	_stage_seq_id += 1
	await _pan_to(_start_position, _start_zoom, 0.70)
	_restore_camera()
	GameManager.isolate_menu_input(player_node)

func _on_dialogue_line_changed(line_idx: int) -> void:
	_stage_seq_id += 1
	var my_seq: int = _stage_seq_id
	if line_idx == 0:
		# Câu 1: Lia camera lên khu vực Thang máy / Cổng khóa lên R04 ở phía trên bên phải
		var elev_target: Vector2 = _get_upper_right_elevator_focus()
		var z0: Vector2 = _start_zoom * elevator_zoom_multiplier
		_pan_to(_clamp_focus(elev_target, z0), z0, 0.90)
	elif line_idx == 1:
		# Câu 2: Zoom vào các Keycard (Keycard Vàng bên phải -> lia sang Keycard Đỏ bên trái)
		_run_keycards_showcase(my_seq)
	elif line_idx >= 2:
		# Câu 3: Zoom về phía lối đi sang phòng của M7 ở cuối hành lang bên phải
		var m7_target: Vector2 = _get_m7_corridor_focus()
		var z2: Vector2 = _start_zoom * m7_door_zoom_multiplier
		_pan_to(_clamp_focus(m7_target, z2), z2, 0.85)

func _run_keycards_showcase(seq_id: int) -> void:
	var z_kc: Vector2 = _start_zoom * keycard_zoom_multiplier
	var kc_right: Vector2 = _get_keycard_pos(3, Vector2(2580.0, -156.0))
	var kc_left: Vector2 = _get_keycard_pos(1, Vector2(1140.0, -156.0))
	await _pan_to(_clamp_focus(kc_right + Vector2(0.0, 24.0), z_kc), z_kc, 0.65)
	if seq_id != _stage_seq_id or not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(0.30, true).timeout
	if seq_id != _stage_seq_id or not is_inside_tree():
		return
	await _pan_to(_clamp_focus(kc_left + Vector2(0.0, 24.0), z_kc), z_kc, 0.85)

func _get_upper_right_elevator_focus() -> Vector2:
	var parent_room := get_parent()
	if parent_room != null:
		var gate := parent_room.find_child("R03_LockedGate_ToR04", true, false) as Node2D
		var ladder := parent_room.find_child("R03_Ladder_ToR04", true, false) as Node2D
		if is_instance_valid(gate) and is_instance_valid(ladder):
			return Vector2((gate.global_position.x + ladder.global_position.x) * 0.5, gate.global_position.y + 20.0)
		if is_instance_valid(gate):
			return gate.global_position + Vector2(140.0, 20.0)
		if is_instance_valid(ladder):
			return ladder.global_position + Vector2(-120.0, 180.0)
	return Vector2(3240.0, -230.0)

func _get_keycard_pos(term_idx: int, fallback: Vector2) -> Vector2:
	var parent_room := get_parent()
	if parent_room != null:
		var term := parent_room.find_child("R03_DataTerminal_%d" % term_idx, true, false) as Node2D
		if is_instance_valid(term):
			return term.global_position
	return fallback

func _get_m7_corridor_focus() -> Vector2:
	var parent_room := get_parent()
	if parent_room != null:
		var portal := parent_room.find_child("Portal_To_HTC_Boss", true, false) as Node2D
		if is_instance_valid(portal):
			return portal.global_position + Vector2(-220.0, 10.0)
		var door_lbl := parent_room.find_child("R03_HTC_DoorLabel", true, false) as Control
		if is_instance_valid(door_lbl):
			return door_lbl.global_position + Vector2(120.0, 80.0)
	return Vector2(3380.0, 135.0)

func _clamp_focus(raw_pos: Vector2, zoom_val: Vector2) -> Vector2:
	if not is_instance_valid(_camera):
		return raw_pos
	var half_view: Vector2 = _camera.get_viewport_rect().size / zoom_val * 0.5
	var min_bound: Vector2 = _room_bounds.position + half_view
	var max_bound: Vector2 = _room_bounds.end - half_view
	if min_bound.x > max_bound.x:
		var mid_x: float = _room_bounds.get_center().x
		min_bound.x = mid_x
		max_bound.x = mid_x
	if min_bound.y > max_bound.y:
		var mid_y: float = _room_bounds.get_center().y
		min_bound.y = mid_y
		max_bound.y = mid_y
	return raw_pos.clamp(min_bound, max_bound)

func get_configured_dialogue_lines() -> PackedStringArray:
	var result := PackedStringArray()
	if not quick_dialogue_text.strip_edges().is_empty():
		for raw_line in quick_dialogue_text.split("\n"):
			var trimmed: String = raw_line.strip_edges()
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
		"box_width": textbox_size.x,
		"box_height": textbox_size.y,
		"box_bottom_margin": textbox_bottom_margin,
		"bg_color": textbox_bg_color,
		"border_color": textbox_border_color,
		"border_width": textbox_border_width,
		"corner_radius": textbox_corner_radius,
		"backdrop_color": textbox_backdrop_color,
		"speaker_font_size": textbox_speaker_font_size,
		"speaker_color": textbox_speaker_color,
		"body_font_size": textbox_body_font_size,
		"body_color": textbox_body_color,
		"center_text": textbox_center_text,
		"typing_speed": textbox_typing_speed,
		"show_portrait": textbox_show_portrait,
		"portrait_size": textbox_portrait_size,
		"next_button_text": textbox_next_button_text,
		"close_button_text": textbox_close_button_text,
	}

func _pan_to(position: Vector2, zoom: Vector2, duration: float) -> void:
	if not is_instance_valid(_camera):
		return
	if _cam_tween != null and _cam_tween.is_running():
		_cam_tween.kill()
	var from_position: Vector2 = _camera.global_position
	var from_zoom: Vector2 = _camera.zoom
	_cam_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_cam_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_method(func(weight: float) -> void:
		if not is_instance_valid(_camera):
			return
		_camera.global_position = from_position.lerp(position, weight)
		_camera.zoom = from_zoom.lerp(zoom, weight)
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

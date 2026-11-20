extends Node

const DialogueBox = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const DEFAULT_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const INTRO_SHOWN := &"r02_checkpoint_intro_shown"

@export_group("🎥 Camera & Mục tiêu Zoom (R02 Checkpoint Intro)")
## Node Checkpoint mà Camera sẽ tự động lia và zoom tới khi Sam bước vào R02 lần đầu tiên.
@export var checkpoint_node: Node2D
## Độ lệch tâm Camera so với vị trí gốc của Checkpoint (px).
@export var focus_offset: Vector2 = Vector2(0.0, -34.0)
## Hệ số phóng đại Camera khi zoom vào Checkpoint (1.8 = phóng to 180%).
@export_range(1.0, 3.5, 0.05) var zoom_multiplier: float = 1.8
## Thời gian Camera lia từ Sam tới Checkpoint (giây).
@export_range(0.1, 3.0, 0.05) var pan_in_duration: float = 0.95
## Thời gian Camera lia từ Checkpoint quay về Sam sau khi đóng hộp thoại (giây).
@export_range(0.1, 3.0, 0.05) var pan_out_duration: float = 0.70

@export_group("💬 Lời thoại KCC Giới Thiệu Checkpoint (Chỉnh trong Inspector)")
## Tên nhân vật hiển thị trên khung Textbox.
@export var speaker_name: String = "Kiên Cún Con"
## Ảnh chân dung hiển thị trong khung Textbox.
@export var speaker_portrait: Texture2D = DEFAULT_PORTRAIT
## Danh sách từng câu thoại giới thiệu Checkpoint (Mỗi phần tử là 1 trang hộp thoại).
@export_multiline var dialogue_lines: PackedStringArray = PackedStringArray([
	"Phù..Thấy cậu an toàn vượt qua lũ Robot tôi mừng quá. Chiến đấu với lũ robot đó chắc hẳn cậu cũng mệt rồi đúng không? Hãy ghé vào checkpoint trước mặt để lưu lại tiến trình và nghỉ ngơi nhé!",
	"Ah quên mất, để đảm bảo không có kẻ xấu nào lợi dụng được checkpoint, tôi đã thêm vào hệ thống bảo mật, cậu phải trả lời 1 câu hỏi trắc nghiệm nhỏ trước khi dùng checkpoint đó!"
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
## Chữ trên nút ở câu thoại cuối cùng.
@export var textbox_close_button_text: String = "TIẾP TỤC"

var _camera: Camera2D
var _start_position: Vector2
var _start_zoom: Vector2
var _interpolation_mode: int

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
	if GameManager.has_checkpoint and GameManager.checkpoint_id == "R02_CHECKPOINT_HANH_LANG":
		return true
	return false

func _resolve_checkpoint_target() -> Node2D:
	if is_instance_valid(checkpoint_node):
		return checkpoint_node
	var parent_room := get_parent()
	if parent_room != null:
		var direct := parent_room.get_node_or_null("Khu_R02_HanhLangPhanTich/R02_Checkpoint_HanhLang") as Node2D
		if is_instance_valid(direct):
			return direct
		var found := parent_room.find_child("R02_Checkpoint_HanhLang", true, false) as Node2D
		if is_instance_valid(found):
			return found
	return null

func _play() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null:
		return
	var world := tree.get_first_node_in_group("world_controller")
	if world == null or world.get("current_room") != get_parent():
		return

	# Chờ hiệu ứng chuyển phòng (fade-in) hoàn tất trước khi zoom vào Checkpoint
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

	var target := _resolve_checkpoint_target()
	if not is_instance_valid(target):
		return

	GameManager.set_meta(INTRO_SHOWN, true)
	_camera = world.get("camera") as Camera2D
	if not is_instance_valid(_camera):
		return
	_start_position = _camera.global_position
	_start_zoom = _camera.zoom
	_interpolation_mode = _camera.physics_interpolation_mode
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	tree.paused = true

	var closeup_zoom: Vector2 = _start_zoom * zoom_multiplier
	var half_view: Vector2 = _camera.get_viewport_rect().size / closeup_zoom * 0.5
	var current_room_node := world.get("current_room") as Node2D
	var room_bounds: Rect2 = current_room_node.get("camera_bounds") as Rect2
	var min_bound: Vector2 = room_bounds.position + half_view
	var max_bound: Vector2 = room_bounds.end - half_view
	if min_bound.x > max_bound.x:
		var mid_x: float = room_bounds.get_center().x
		min_bound.x = mid_x
		max_bound.x = mid_x
	if min_bound.y > max_bound.y:
		var mid_y: float = room_bounds.get_center().y
		min_bound.y = mid_y
		max_bound.y = mid_y
	var focus: Vector2 = (target.global_position + focus_offset).clamp(min_bound, max_bound)
	await _pan_to(focus, closeup_zoom, pan_in_duration)

	var box := DialogueBox.new()
	add_child(box)
	var lines_to_show: PackedStringArray = get_configured_dialogue_lines()
	var style_cfg: Dictionary = get_textbox_style_config()
	var player_node := world.get("player") as Node
	box.open_dialogue(speaker_name, lines_to_show, speaker_portrait, player_node, textbox_center_text, style_cfg)
	await box.closed
	await _pan_to(_start_position, _start_zoom, pan_out_duration)
	_restore_camera()
	GameManager.isolate_menu_input(player_node)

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
		"box_size": textbox_size,
		"bottom_margin": textbox_bottom_margin,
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
	var from_position: Vector2 = _camera.global_position
	var from_zoom: Vector2 = _camera.zoom
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(weight: float) -> void:
		if not is_instance_valid(_camera):
			return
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
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false

func _exit_tree() -> void:
	_restore_camera()

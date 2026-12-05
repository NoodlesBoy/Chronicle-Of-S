@tool
extends Area2D

const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const DEFAULT_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref

@export_group("💬 Lời thoại NPC (Chỉnh sửa tại đây)")
## Tên hiển thị của NPC trên khung hội thoại và nhãn trên đầu.
@export var npc_name: String = "Kiên Cún Con":
	set(value):
		npc_name = value
		if is_node_ready():
			_update_caption()

## Dòng nhắc tương tác hiện dưới tên NPC khi Sam đứng gần.
@export var interact_prompt: String = "Ấn tấn công để trò chuyện":
	set(value):
		interact_prompt = value
		if is_node_ready():
			_update_caption()

## Ảnh chân dung hiển thị trong hộp thoại.
@export var dialogue_portrait: Texture2D = DEFAULT_PORTRAIT

## Bật để dùng trực tiếp lời thoại trong mục này (dành cho R01, thành phố, hoặc NPC cố định).
@export var use_standalone_dialogue: bool = false

## Danh sách từng câu thoại (Mỗi phần tử là 1 lần bấm qua trang hội thoại).
@export_multiline var dialogue_lines: PackedStringArray = []

## Nhập nhanh lời thoại nhiều dòng (Mỗi dòng xuống hàng bằng Enter sẽ tự động tách thành 1 câu thoại). Nếu để trống sẽ dùng danh sách dialogue_lines ở trên.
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

@export_group("🏷️ Nhãn Tên Trên Đầu NPC (Caption)")
## Hiển thị nhãn tên trên đầu NPC ngoài thế giới.
@export var show_overhead_caption: bool = true:
	set(value):
		show_overhead_caption = value
		if is_node_ready():
			_update_caption()
## Cỡ chữ nhãn tên trên đầu NPC.
@export_range(10, 32, 1) var overhead_font_size: int = 15:
	set(value):
		overhead_font_size = value
		if is_node_ready():
			_update_caption()
## Màu chữ nhãn tên trên đầu NPC.
@export var overhead_font_color: Color = Color(1.0, 0.87, 0.48, 1.0):
	set(value):
		overhead_font_color = value
		if is_node_ready():
			_update_caption()

@export_group("Cấu hình Mở rộng & Phòng Thử Thách Kỹ Năng")
## Chọn kỹ năng hướng dẫn ("auto" sẽ tự động nhận diện theo màn thử thách hoặc kỹ năng vừa mở).
@export_enum("auto", "dash", "double_jump", "air_dash") var skill_type: String = "auto"

## Tự động mở hộp thoại ngay lần đầu Sam bước vào vùng đứng của NPC trong màn thử thách.
@export var auto_greet_on_enter: bool = true

## Lời chào xuất hiện duy nhất vào lần đầu tiên Sam gặp NPC (không phụ thuộc nâng cấp kỹ năng nào trước).
@export_multiline var first_meet_lines: PackedStringArray = [
	"Xin chào Sam ! Chúc mừng cậu đã đến với không gian nâng cấp, tại đây cậu sẽ được trải nghiệm các kĩ năng vừa được nâng cấp.",
	"Tớ Kiên Cún Con sẽ hướng dẫn cậu."
]

## Nếu điền lời thoại vào mục này trên Inspector, NPC sẽ dùng trực tiếp lời thoại này thay vì mẫu mặc định bên dưới.
@export_multiline var custom_guide_lines: PackedStringArray = []

## Lời thoại hướng dẫn khi kỹ năng vừa mở khóa là DASH.
@export_multiline var dash_guide_lines: PackedStringArray = [
	"Kỹ năng cậu vừa nhận được là DASH (Lướt ngang)! Hãy bấm phím Shift (hoặc X) để lướt nhanh qua các hố gai và gầm trần thấp.",
	"Ở phía trước có 5 thử thách luyện nhịp lướt và phá cửa chắn. Vượt qua hết và bước vào Cổng Hoàn Thành ở cuối đường để quay về màn chơi nhé!"
]

## Lời thoại hướng dẫn khi kỹ năng vừa mở khóa là DOUBLE JUMP.
@export_multiline var double_jump_guide_lines: PackedStringArray = [
	"Kỹ năng cậu vừa nhận được là DOUBLE JUMP (Nhảy Đôi)! Khi đang ở trên không, hãy bấm Space (hoặc Z) thêm lần nữa để bật nhảy cao hơn.",
	"Hãy dùng Nhảy Đôi để chinh phục 5 thử thách leo vách cao và vượt vực gai phía trước, sau đó bước vào Cổng Hoàn Thành ở cuối đường nhé!"
]

## Lời thoại hướng dẫn khi kỹ năng vừa mở khóa là AIR DASH.
@export_multiline var air_dash_guide_lines: PackedStringArray = [
	"Kỹ năng cậu vừa nhận được là AIR DASH (Lướt Trên Không)! Khi đang ở trên không, bấm Shift (hoặc X) để lướt ngang mà không bị rơi độ cao.",
	"Mẹo nhỏ: Chém xuống (S + J/C) vào quả cầu Pogo xanh sẽ hồi lại Double Jump và Air Dash. Hãy kết hợp Pogo + Double Jump + Air Dash để vượt qua vực rộng phía trước nhé!"
]

var nearby: Node2D
var _player_ref: Node2D
var _active_dialogue_box: CanvasLayer
var busy: bool = false
var greeted_this_visit: bool = false
var anim_time: float = 0.0
var base_sprite_y: float = -60.2
var base_sprite_scale: Vector2 = Vector2(0.12992, 0.12992)
var _aura_fx: Node2D
var _nearby_blend: float = 0.0

func _ready() -> void:
	if has_node("Sprite2D"):
		base_sprite_y = $Sprite2D.position.y
		base_sprite_scale = $Sprite2D.scale
	_update_caption()
	if Engine.is_editor_hint():
		set_process(false)
		return
	_aura_fx = Node2D.new()
	_aura_fx.name = "KienAuraFX"
	_aura_fx.z_index = -1
	_aura_fx.material = VFX_ART.additive_material()
	_aura_fx.draw.connect(_draw_kien_aura)
	add_child(_aura_fx)
	body_entered.connect(_on_body_entered)
	body_exited.connect(func(body):
		if body == nearby:
			nearby = null
			_update_caption())

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_instance_valid(_player_ref) and is_inside_tree():
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	var player := nearby if is_instance_valid(nearby) else _player_ref
	if is_instance_valid(player) and global_position.distance_squared_to(player.global_position) > 900.0 * 900.0:
		return
	anim_time += dt
	var target_blend := 1.0 if is_instance_valid(nearby) else 0.0
	_nearby_blend = move_toward(_nearby_blend, target_blend, dt * 4.5)
	if is_instance_valid(_aura_fx):
		_aura_fx.queue_redraw()
	if has_node("Sprite2D"):
		var breathe := sin(anim_time * 3.2) * 0.018
		$Sprite2D.scale = Vector2(base_sprite_scale.x * (1.0 - breathe * 0.4), base_sprite_scale.y * (1.0 + breathe))
		$Sprite2D.position.y = base_sprite_y - breathe * absf(base_sprite_y)
		if is_instance_valid(player):
			$Sprite2D.flip_h = player.global_position.x > global_position.x + 12.0

func _update_caption() -> void:
	if not has_node("Caption"):
		return
	$Caption.visible = show_overhead_caption
	$Caption.add_theme_font_size_override("font_size", overhead_font_size)
	$Caption.add_theme_color_override("font_color", overhead_font_color)
	var disp_name := Loc.t(npc_name)
	var disp_prompt := Loc.t(interact_prompt)
	if is_instance_valid(nearby) and not disp_prompt.strip_edges().is_empty():
		$Caption.text = disp_name + "\n" + disp_prompt
	else:
		$Caption.text = disp_name

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	nearby = body
	_update_caption()
	if auto_greet_on_enter and not greeted_this_visit:
		greeted_this_visit = true
		_greet_after_transition()

func _greet_after_transition() -> void:
	while is_inside_tree() and progression != null and bool(progression.get("transition_playing")):
		await get_tree().process_frame
	if is_inside_tree():
		open_dialogue()

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or busy:
		return
	if is_instance_valid(nearby) and (event.is_action_pressed("attack") or event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		open_dialogue()

func _resolve_active_skill() -> String:
	if skill_type != "auto" and not skill_type.is_empty():
		return skill_type
	var parent_room: Node = get_parent()
	while parent_room != null:
		var req: Variant = parent_room.get("required_skill")
		if req is String and not (req as String).is_empty():
			return req as String
		parent_room = parent_room.get_parent()
	if progression != null:
		var t_skill := str(progression.get("trial_skill"))
		if not t_skill.is_empty():
			return t_skill
	return "dash"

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

func _build_dialogue_lines() -> PackedStringArray:
	if not quick_dialogue_text.strip_edges().is_empty() or use_standalone_dialogue:
		return get_configured_dialogue_lines()
	var result := PackedStringArray()
	var is_first_meet := true
	if progression != null:
		is_first_meet = not bool(progression.get("met_npc_kien"))
	if is_first_meet:
		for line in first_meet_lines:
			if not line.strip_edges().is_empty():
				result.append(line)
		if progression != null:
			progression.set("met_npc_kien", true)
	var guide_source: PackedStringArray = custom_guide_lines
	if guide_source.is_empty():
		match _resolve_active_skill():
			"double_jump":
				guide_source = double_jump_guide_lines
			"air_dash":
				guide_source = air_dash_guide_lines
			_:
				guide_source = dash_guide_lines
	for line in guide_source:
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

func open_dialogue() -> void:
	if busy or not is_inside_tree():
		return
	if progression != null and bool(progression.get("upgrade_dialog_open")):
		return
	var lines := _build_dialogue_lines()
	if lines.is_empty():
		return
	busy = true
	var box := CanvasLayer.new()
	box.set_script(DIALOGUE_BOX_SCRIPT)
	_active_dialogue_box = box
	get_tree().root.add_child(box)
	box.closed.connect(func():
		busy = false
		_active_dialogue_box = null
	)
	var target_player := nearby if is_instance_valid(nearby) else _player_ref
	box.call("open_dialogue", npc_name, lines, dialogue_portrait, target_player, textbox_center_text, get_textbox_style_config())

func _exit_tree() -> void:
	if is_instance_valid(_active_dialogue_box):
		if _active_dialogue_box.has_method("close"):
			_active_dialogue_box.call("close")
		else:
			_active_dialogue_box.queue_free()
		_active_dialogue_box = null


func _draw_kien_aura() -> void:
	if not is_instance_valid(_aura_fx):
		return
	var pulse := 0.72 + 0.28 * sin(anim_time * 3.0)
	var warm := Color(1.0, 0.86, 0.44, 1.0)
	var cyan := Color(0.38, 0.94, 1.0, 1.0)
	var tint := cyan.lerp(warm, _nearby_blend)
	VFX_ART.draw_soft_light(_aura_fx, Vector2(0.0, -34.0), Vector2(118.0, 126.0), tint, (0.14 + 0.16 * _nearby_blend) * pulse)
	VFX_ART.draw_optical_flare(_aura_fx, Vector2(0.0, -2.0), Vector2(92.0 + 36.0 * _nearby_blend, 16.0), 0.0, tint, (0.26 + 0.44 * _nearby_blend) * pulse)
	if _nearby_blend > 0.02:
		var ring_tex := VFX_ART.painted_emp_ring()
		if ring_tex != null:
			var d := (34.0 + 4.0 * pulse) * 2.55
			_aura_fx.draw_set_transform(Vector2(0.0, -2.0), 0.0, Vector2(1.0, 0.28))
			_aura_fx.draw_texture_rect(ring_tex, Rect2(-d * 0.5, -d * 0.5, d, d), false, Color(warm.r, warm.g, warm.b, 0.42 * _nearby_blend * pulse))
			_aura_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		VFX_ART.draw_parry_star(_aura_fx, Vector2(0.0, -112.0 + sin(anim_time * 4.0) * 3.0), 22.0, anim_time * 1.8, warm, 0.72 * _nearby_blend * pulse)

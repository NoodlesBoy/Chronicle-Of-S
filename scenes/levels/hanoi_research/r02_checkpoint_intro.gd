extends "res://scenes/levels/hanoi_research/intro_dialogue_base.gd"

const INTRO_SHOWN := &"r02_checkpoint_intro_shown"

@export_group("🎥 Camera & Mục tiêu Zoom (R02 Checkpoint Intro)")
@export var checkpoint_node: Node2D
@export var focus_offset: Vector2 = Vector2(0.0, -34.0)
@export_range(1.0, 3.5, 0.05) var zoom_multiplier: float = 1.8
@export_range(0.1, 3.0, 0.05) var pan_in_duration: float = 0.95
@export_range(0.1, 3.0, 0.05) var pan_out_duration: float = 0.70

func _init() -> void:
	dialogue_lines = PackedStringArray([
		"Phù..Thấy cậu an toàn vượt qua lũ Robot tôi mừng quá. Chiến đấu với lũ robot đó chắc hẳn cậu cũng mệt rồi đúng không? Hãy ghé vào checkpoint trước mặt để lưu lại tiến trình và nghỉ ngơi nhé!",
		"Ah quên mất, để đảm bảo không có kẻ xấu nào lợi dụng được checkpoint, tôi đã thêm vào hệ thống bảo mật, cậu phải trả lời 1 câu hỏi trắc nghiệm nhỏ trước khi dùng checkpoint đó!"
	])

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if _should_skip_intro():
		GameManager.set_meta(INTRO_SHOWN, true)
		return
	_play.call_deferred()

func _should_skip_intro() -> bool:
	return bool(GameManager.get_meta(INTRO_SHOWN, false)) or (GameManager.has_checkpoint and GameManager.checkpoint_id == "R02_CHECKPOINT_HANH_LANG")

func _resolve_checkpoint_target() -> Node2D:
	if is_instance_valid(checkpoint_node):
		return checkpoint_node
	var p := get_parent()
	if p != null:
		var direct := p.get_node_or_null("Khu_R02_HanhLangPhanTich/R02_Checkpoint_HanhLang") as Node2D
		return direct if is_instance_valid(direct) else p.find_child("R02_Checkpoint_HanhLang", true, false) as Node2D
	return null

func _play() -> void:
	var world := await _wait_for_cutscene_ready(_should_skip_intro)
	if world == null:
		return
	var target := _resolve_checkpoint_target()
	if not is_instance_valid(target):
		return
	GameManager.set_meta(INTRO_SHOWN, true)
	if not _begin_camera_cutscene(world):
		return
	var closeup_zoom := _start_zoom * zoom_multiplier
	await _pan_to(_clamp_focus(target.global_position + focus_offset, closeup_zoom), closeup_zoom, pan_in_duration)
	var box := DialogueBox.new()
	add_child(box)
	var player_node := world.get("player") as Node
	box.open_dialogue(speaker_name, get_configured_dialogue_lines(), speaker_portrait, player_node, textbox_center_text, get_textbox_style_config())
	await box.closed
	await _pan_to(_start_position, _start_zoom, pan_out_duration)
	_restore_camera()
	GameManager.isolate_menu_input(player_node)

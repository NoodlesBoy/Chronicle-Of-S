extends "res://scenes/levels/hanoi_research/intro_dialogue_base.gd"

const INTRO_SHOWN := &"r03_entry_intro_shown"

@export_group("🎥 Camera & Mục tiêu Zoom (R03 Entry Intro)")
@export_range(1.0, 3.0, 0.05) var elevator_zoom_multiplier: float = 1.45
@export_range(1.0, 3.0, 0.05) var keycard_zoom_multiplier: float = 1.75
@export_range(1.0, 3.0, 0.05) var m7_door_zoom_multiplier: float = 1.60

var _stage_seq_id: int = 0

func _init() -> void:
	dialogue_lines = PackedStringArray([
		"Tốt lắm Sam, tôi có 1 món quà muốn dành cho bạn, hãy gặp tôi ở tầng trên nhé! Thang máy ở ngay phía trên bên phải phòng này thôi.",
		"Ối chết! Tôi để rơi mất 3 chiếc thẻ từ để mở khoá thang máy mất rồi",
		"Chắc chắn là tôi chỉ để rơi ở phòng này thôi. Bạn tìm giúp tôi nhé. Tôi chắc chắn 1 trong 3 chiếc đang nằm tại căn phòng phía tay trái, bạn lấy chìa khoá nó ở cuối hàng lang này nhé."
	])

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if _should_skip_intro():
		GameManager.set_meta(INTRO_SHOWN, true)
		return
	_play.call_deferred()

func _should_skip_intro() -> bool:
	return bool(GameManager.get_meta(INTRO_SHOWN, false)) or bool(GameManager.get_meta("r03_data_gate_opened", false))

func _play() -> void:
	var world := await _wait_for_cutscene_ready(_should_skip_intro)
	if world == null or not _begin_camera_cutscene(world):
		return
	GameManager.set_meta(INTRO_SHOWN, true)
	var box := DialogueBox.new()
	add_child(box)
	box.line_changed.connect(_on_dialogue_line_changed)
	var player_node := world.get("player") as Node
	box.open_dialogue(speaker_name, get_configured_dialogue_lines(), speaker_portrait, player_node, textbox_center_text, get_textbox_style_config())
	await box.closed
	_stage_seq_id += 1
	await _pan_to(_start_position, _start_zoom, 0.70)
	_restore_camera()
	GameManager.isolate_menu_input(player_node)

func _on_dialogue_line_changed(line_idx: int) -> void:
	_stage_seq_id += 1
	var my_seq := _stage_seq_id
	if line_idx == 0:
		var z0 := _start_zoom * elevator_zoom_multiplier
		_pan_to(_clamp_focus(_get_upper_right_elevator_focus(), z0), z0, 0.90)
	elif line_idx == 1:
		_run_keycards_showcase(my_seq)
	elif line_idx >= 2:
		var z2 := _start_zoom * m7_door_zoom_multiplier
		_pan_to(_clamp_focus(_get_m7_corridor_focus(), z2), z2, 0.85)

func _run_keycards_showcase(seq_id: int) -> void:
	var z_kc := _start_zoom * keycard_zoom_multiplier
	await _pan_to(_clamp_focus(_get_keycard_pos(3, Vector2(2580.0, -156.0)) + Vector2(0.0, 24.0), z_kc), z_kc, 0.65)
	if seq_id != _stage_seq_id or not is_inside_tree() or get_tree() == null:
		return
	await get_tree().create_timer(0.30, true).timeout
	if seq_id != _stage_seq_id or not is_inside_tree():
		return
	await _pan_to(_clamp_focus(_get_keycard_pos(1, Vector2(1140.0, -156.0)) + Vector2(0.0, 24.0), z_kc), z_kc, 0.85)

func _get_upper_right_elevator_focus() -> Vector2:
	var p := get_parent()
	if p != null:
		var gate := p.find_child("R03_LockedGate_ToR04", true, false) as Node2D
		var ladder := p.find_child("R03_Ladder_ToR04", true, false) as Node2D
		if is_instance_valid(gate) and is_instance_valid(ladder):
			return Vector2((gate.global_position.x + ladder.global_position.x) * 0.5, gate.global_position.y + 20.0)
		if is_instance_valid(gate):
			return gate.global_position + Vector2(140.0, 20.0)
		if is_instance_valid(ladder):
			return ladder.global_position + Vector2(-120.0, 180.0)
	return Vector2(3240.0, -230.0)

func _get_keycard_pos(term_idx: int, fallback: Vector2) -> Vector2:
	var p := get_parent()
	var term := p.find_child("R03_DataTerminal_%d" % term_idx, true, false) as Node2D if p != null else null
	return term.global_position if is_instance_valid(term) else fallback

func _get_m7_corridor_focus() -> Vector2:
	var p := get_parent()
	if p != null:
		var portal := p.find_child("Portal_To_HTC_Boss", true, false) as Node2D
		if is_instance_valid(portal):
			return portal.global_position + Vector2(-220.0, 10.0)
		var lbl := p.find_child("R03_HTC_DoorLabel", true, false) as Control
		if is_instance_valid(lbl):
			return lbl.global_position + Vector2(120.0, 80.0)
	return Vector2(3380.0, 135.0)

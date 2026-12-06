@tool
extends "res://scenes/levels/danang_coastal/mechanics/coastal_station_base.gd"
class_name KccBridgeRepairStation

## Trạm Sửa Chữa KCC trên Cầu Rồng (Room 10): mở khóa Găng tay trái / Bám tường (Tay 1).
const TEX_LEFT_GLOVE: Texture2D = preload("res://assets/items/left_glove_friction.png")

@export_multiline var question: String = "Samsung Galaxy S5 là chiếc điện thoại thông minh đầu tiên của Samsung hỗ trợ chuẩn kháng bụi và nước IP67?"
@export var answers: PackedStringArray = ["Đúng", "Sai"]
@export var correct_answer: int = 1

var _glove_installed := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var gm := get_node_or_null("/root/GameManager")
	_glove_installed = gm != null and bool(gm.get_meta("r10_kcc_glove_installed", false))
	_setup_station_sprite("KccBridgeSprite", _glove_installed)

func _on_player_entered_station() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and not _glove_installed and not bool(gm.get_meta("r10_kcc_glove_installed", false)) and not _busy:
		call_deferred("_try_open_service")

func _update_prompt() -> void:
	if not prompt_label or not is_instance_valid(_player_near):
		return
	prompt_label.visible = true
	var gm := get_node_or_null("/root/GameManager")
	if _glove_installed or (gm and bool(gm.get_meta("r10_kcc_glove_installed", false))):
		prompt_label.text = Loc.t("[OK] KCC đã lắp Găng tay trái (Bám tường) — Leo cột 4 ô bên phải lấy Hộp Năng Lượng!")
	else:
		prompt_label.text = Loc.t("[E / J] Trạm Sửa Chữa KCC — Làm bài test nhận Găng tay trái (Bám tường)!")

func _try_open_service() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	if _glove_installed or bool(gm.get_meta("r10_kcc_glove_installed", false)):
		_open_dialogue("Kiên Cún Con — TRẠM SỬA CHỮA CẦU RỒNG", PackedStringArray([
			"Kiên Cún Con: \"Găng ma sát (Tay 1) đã thuần thục! Giờ hãy bám lên Cột trạm cao 4 ô ngay phía trước để lấy Hộp Năng Lượng trước khi tiến sâu vào Cầu Rồng nhé!\"",
			"Sam: \"Được rồi, tôi sẽ leo lên lấy ngay.\"",
		]), "TIẾP TỤC (J / Space) [OK]")
		return
	if _quiz_passed or bool(gm.get_meta("r10_kcc_quiz_done", false)):
		_play_kcc_reward_dialogue(gm)
		return
	_open_station_quiz(
		gm, "wall_jump", "TRẠM SỬA CHỮA CẦU RỒNG — BÀI TEST TAY 1 (GĂNG MA SÁT)",
		question, answers, correct_answer,
		"Bạn trả lời đúng rồi đó! KCC đang xuất hiện để hỗ trợ sửa chữa & lắp Găng tay trái!", "r10_kcc_quiz_done",
		func():
			if (_quiz_passed or bool(gm.get_meta("r10_kcc_quiz_done", false))) and not _glove_installed:
				call_deferred("_play_kcc_reward_dialogue", gm),
		"TRẠM SỬA CHỮA CẦU RỒNG — BÀI TEST TAY 1 (GĂNG MA SÁT)",
		"Chọn đáp án đúng (A: Đúng / B: Sai) để Kiên Cún Con hỗ trợ sửa chữa & trang bị Găng ma sát."
	)

func _play_kcc_reward_dialogue(gm: Node) -> void:
	if not is_inside_tree():
		return
	_set_npc_shown(true)
	if not is_instance_valid(_player_near):
		_player_near = get_tree().get_first_node_in_group("player") as Node2D
	_open_dialogue("Kiên Cún Con — TRẠM SỬA CHỮA CẦU RỒNG", PackedStringArray([
		"Bạn trả lời đúng rồi đó, Giờ tôi sẽ giúp bạn sửa chữa một số bộ phận và bổ sung cho bạn 1 Găng tay trái/Găng ma sát (Tay 1). Để leo tiếp bắt buộc cần 2 tay mới qua được đoạn cầu sập phía trước.",
		"Đeo găng này bạn sẽ học được kỹ năng Bám tường (trượt tường 2 ô/giây, nhảy tường cao 3 ô).",
		"Tôi sẽ chuyển bạn tới Không Gian Luyện Tập để làm quen thuần thục kỹ năng Bám Tường trước khi quay về Cầu Rồng!",
	]), "NHẬN GĂNG TAY & VÀO LUYỆN TẬP (J / Space) [OK]", func(): _apply_glove_upgrade(gm))

func _apply_glove_upgrade(gm: Node) -> void:
	_glove_installed = true
	_set_npc_shown(true)
	gm.unlock_skill("wall_jump")
	gm.set_meta("has_left_glove_arm1", true)
	gm.set_meta("r10_kcc_glove_installed", true)
	if is_inside_tree() and get_tree().current_scene != null and is_instance_valid(_player_near):
		var fly_fx := LeftGloveFlyEffect.new()
		fly_fx.start_pos = global_position + Vector2(0.0, -48.0)
		fly_fx.target_player = _player_near
		fly_fx.glove_texture = TEX_LEFT_GLOVE
		get_tree().current_scene.add_child(fly_fx)
	var modal := SHOWCASE_SCRIPT.show_pickup(
		get_tree(), "GĂNG TAY TRÁI / GĂNG MA SÁT (TAY 1)",
		"Kỹ năng Bám tường: Trượt tường 2 ô/giây, nhảy tường cao 3 ô.\nĐang chuyển tới Map Phụ Luyện Tập...",
		Color(0.32, 0.96, 1.0), TEX_LEFT_GLOVE, "glove", 3.2
	)
	if is_instance_valid(modal):
		modal.finished.connect(func():
			if gm.has_method("start_skill_trial"):
				gm.call_deferred("start_skill_trial", "wall_jump", _player_near)
			elif gm.has_signal("notice"):
				gm.emit_signal("notice", "🧤 Thực hành tức thì: Bám lên Cột trạm cao 4 ô ngay bên phải để lấy Hộp Năng Lượng!")
		)
	_update_prompt()

func _draw() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var is_done: bool = _glove_installed or (gm != null and gm.has_skill("wall_jump"))
	_draw_station_shell(is_done, "TRẠM SỬA CHỮA KCC", 108.0, 9, func(font: Font, _pulse: float):
		var g_center := Vector2(-29, -58)
		draw_circle(g_center, 16.0, Color(0.25, 0.95, 1.0, 0.18))
		if TEX_LEFT_GLOVE != null:
			draw_texture_rect(TEX_LEFT_GLOVE, Rect2(g_center - Vector2(16, 16), Vector2(32, 32)), false)
		if font:
			draw_string(font, Vector2(-54, -34), Loc.t("GĂNG TAY 1"), HORIZONTAL_ALIGNMENT_CENTER, 50, 7, Color(0.35, 1.0, 0.65, 0.95))
	)
	if (_npc_visible or Engine.is_editor_hint()) and is_done and ThemeDB.fallback_font:
		var pulse := 0.70 + 0.30 * sin(_time * 4.2)
		var px := 60.0 + sin(_time * 4.8) * 4.0
		draw_string(ThemeDB.fallback_font, Vector2(52.0, -52.0), Loc.t("LEO CỘT 4 Ô ->"), HORIZONTAL_ALIGNMENT_LEFT, 110, 10, Color(1.0, 0.92, 0.32, 0.95 * pulse))
		draw_line(Vector2(px, -44.0), Vector2(px + 20.0, -44.0), Color(0.35, 0.98, 1.0, 0.95 * pulse), 2.4)


class LeftGloveFlyEffect extends Node2D:
	var start_pos := Vector2.ZERO
	var target_player: Node2D = null
	var glove_texture: Texture2D = null
	var _t: float = 0.0

	func _ready() -> void:
		top_level = true; z_index = 68; global_position = start_pos

	func _process(dt: float) -> void:
		_t += dt
		var u: float = clampf(_t / 0.72, 0.0, 1.0)
		var dest := target_player.global_position + Vector2(0.0, -18.0) if is_instance_valid(target_player) else start_pos + Vector2(0.0, -36.0)
		var peak := start_pos.lerp(dest, 0.45) + Vector2(0.0, -72.0)
		global_position = start_pos.lerp(peak, u).lerp(peak.lerp(dest, u), u)
		queue_redraw()
		if u >= 1.0:
			queue_free()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 24.0, Color(0.32, 0.96, 1.0, 0.36))
		draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.90, 0.35, 0.42))
		if glove_texture != null:
			var sz := lerpf(52.0, 22.0, clampf(_t / 0.72, 0.0, 1.0))
			draw_texture_rect(glove_texture, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false)

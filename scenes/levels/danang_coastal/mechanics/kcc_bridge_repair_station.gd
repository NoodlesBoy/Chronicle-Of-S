@tool
extends Area2D
class_name KccBridgeRepairStation

## Trạm Sửa Chữa KCC trên Cầu Rồng (Room 10):
## Thiết kế buồng trạm & màn hình hologram đồng nhất 100% với Trạm Đê R08.
## - Sam bước vào / tương tác để làm bài test:
##   "Samsung Galaxy S5 là chiếc điện thoại thông minh đầu tiên của Samsung hỗ trợ chuẩn kháng bụi và nước IP67?"
##   A. Đúng, B. Sai (Đáp án: Đúng).
## - Trả lời đúng -> KCC xuất hiện & trò chuyện:
##   "Bạn trả lời đúng rồi đó, Giờ tôi sẽ giúp bạn sửa chữa một số bộ phận và bổ sung cho bạn 1 Găng tay trái/Găng ma sát (Tay 1)."
##   "Đeo găng này bạn sẽ học được kỹ năng Bám tường (trượt tường 2 ô/giây, nhảy tường cao 3 ô)"
## - Vật phẩm Găng tay bay lên nhập vào Sam + Showcase toàn màn hình mở khóa Bám tường.
## - KCC hướng dẫn Sam Thực hành tức thì: Bám lên cột trạm cao 4 ô lấy Hộp Năng Lượng.

const QUIZ_SCENE = preload("res://scenes/progression/upgrades/quiz_panel.tscn")
const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const SHOWCASE_SCRIPT = preload("res://scenes/levels/danang_coastal/mechanics/item_pickup_showcase.gd")
const TEX_KCC_SPRITE: Texture2D = preload("res://assets/characters/npc_kien/kien_cun_con.png")
const TEX_KCC_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const TEX_LEFT_GLOVE: Texture2D = preload("res://assets/items/left_glove_friction.png")

static var _cached_glove_tex: Texture2D = null

@export_multiline var question: String = "Samsung Galaxy S5 là chiếc điện thoại thông minh đầu tiên của Samsung hỗ trợ chuẩn kháng bụi và nước IP67?"
@export var answers: PackedStringArray = ["Đúng", "Sai"]
@export var correct_answer: int = 1

var _player_near: Node2D = null
var _busy := false
var _glove_installed := false
var _kcc_visible := false
var _quiz_passed := false
var _kcc_sprite: Sprite2D = null
var _time := 0.0
var _redraw_accum := 0.0

@onready var prompt_label: Label = $PromptLabel

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2

	_kcc_sprite = Sprite2D.new()
	_kcc_sprite.name = "KccBridgeSprite"
	_kcc_sprite.texture = TEX_KCC_SPRITE
	_kcc_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kcc_sprite.position = Vector2(42.0, -60.2)
	_kcc_sprite.scale = Vector2(0.12992, 0.12992)

	var gm := get_node_or_null("/root/GameManager")
	var has_glove: bool = gm != null and bool(gm.get_meta("r10_kcc_glove_installed", false))
	_glove_installed = has_glove
	_kcc_visible = has_glove
	_kcc_sprite.visible = _kcc_visible
	add_child(_kcc_sprite)

	if prompt_label:
		prompt_label.visible = false
	if Engine.is_editor_hint():
		queue_redraw()
		return

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	_time += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = body
		_update_prompt()
		# Khi chưa lắp găng ở R10, Sam bước vào trạm là tự động mở bài test (hoặc hội thoại KCC nếu vừa giải xong)
		var gm := get_node_or_null("/root/GameManager")
		if gm and not _glove_installed and not bool(gm.get_meta("r10_kcc_glove_installed", false)) and not _busy:
			call_deferred("_try_open_service")

func _on_body_exited(body: Node2D) -> void:
	if body == _player_near:
		_player_near = null
		if prompt_label:
			prompt_label.visible = false

func _update_prompt() -> void:
	if not prompt_label or not is_instance_valid(_player_near):
		return
	prompt_label.visible = true
	var gm := get_node_or_null("/root/GameManager")
	if _glove_installed or (gm and bool(gm.get_meta("r10_kcc_glove_installed", false))):
		prompt_label.text = Loc.t("[OK] KCC đã lắp Găng tay trái (Bám tường) — Leo cột 4 ô bên phải lấy Hộp Năng Lượng!")
	else:
		prompt_label.text = Loc.t("[E / J] Trạm Sửa Chữa KCC — Làm bài test nhận Găng tay trái (Bám tường)!")

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _busy or not is_instance_valid(_player_near):
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("attack"):
		_try_open_service()

func _try_open_service() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	if _glove_installed or bool(gm.get_meta("r10_kcc_glove_installed", false)):
		_play_kcc_chat_dialogue()
		return
	if _quiz_passed or bool(gm.get_meta("r10_kcc_quiz_done", false)):
		_play_kcc_reward_dialogue(gm)
		return

	_busy = true
	gm.upgrade_dialog_open = true
	var q := UpgradeQuestion.new()
	q.skill = "wall_jump"
	q.skill_title = "TRẠM SỬA CHỮA CẦU RỒNG — BÀI TEST TAY 1 (GĂNG MA SÁT)"
	q.question = question
	q.answers = answers
	q.correct_answer = clampi(correct_answer, 1, maxi(1, answers.size()))
	q.success_message = "Bạn trả lời đúng rồi đó! KCC đang xuất hiện để hỗ trợ sửa chữa & lắp Găng tay trái!"

	var panel := QUIZ_SCENE.instantiate()
	get_tree().root.add_child(panel)
	_quiz_passed = false
	panel.open_checkpoint(q, _player_near, func():
		_quiz_passed = true
		gm.set_meta("r10_kcc_quiz_done", true)
		_kcc_visible = true
		if is_instance_valid(_kcc_sprite):
			_kcc_sprite.visible = true
			_kcc_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		queue_redraw()
		# Tự động đóng quiz panel sau 0.35s để KCC lập tức mở hộp thoại trò chuyện & lắp găng
		var tw_close := panel.create_tween()
		tw_close.tween_interval(0.35)
		tw_close.tween_callback(func():
			if is_instance_valid(panel):
				panel.close()
		)
	, "TRẠM SỬA CHỮA CẦU RỒNG — BÀI TEST TAY 1 (GĂNG MA SÁT)", "Chọn đáp án đúng (A: Đúng / B: Sai) để Kiên Cún Con hỗ trợ sửa chữa & trang bị Găng ma sát.")
	panel.closed.connect(func():
		_busy = false
		gm.upgrade_dialog_open = false
		_update_prompt()
		if (_quiz_passed or bool(gm.get_meta("r10_kcc_quiz_done", false))) and not _glove_installed:
			call_deferred("_play_kcc_reward_dialogue", gm)
	)

func _play_kcc_reward_dialogue(gm: Node) -> void:
	if not is_inside_tree():
		return
	_kcc_visible = true
	if is_instance_valid(_kcc_sprite):
		_kcc_sprite.visible = true
	queue_redraw()

	if not is_instance_valid(_player_near):
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			_player_near = players[0]

	var lines := PackedStringArray([
		"Bạn trả lời đúng rồi đó, Giờ tôi sẽ giúp bạn sửa chữa một số bộ phận và bổ sung cho bạn 1 Găng tay trái/Găng ma sát (Tay 1). Để leo tiếp bắt buộc cần 2 tay mới qua được đoạn cầu sập phía trước.",
		"Đeo găng này bạn sẽ học được kỹ năng Bám tường (trượt tường 2 ô/giây, nhảy tường cao 3 ô).",
		"Tôi sẽ chuyển bạn tới Không Gian Luyện Tập để làm quen thuần thục kỹ năng Bám Tường trước khi quay về Cầu Rồng!",
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "NHẬN GĂNG TAY & VÀO LUYỆN TẬP (J / Space) [OK]"
	get_tree().root.add_child(box)
	box.open_dialogue("Kiên Cún Con — TRẠM SỬA CHỮA CẦU RỒNG", lines, TEX_KCC_PORTRAIT, _player_near)
	box.closed.connect(func():
		_apply_glove_upgrade(gm)
	)

func _apply_glove_upgrade(gm: Node) -> void:
	_glove_installed = true
	_kcc_visible = true
	if is_instance_valid(_kcc_sprite):
		_kcc_sprite.visible = true
	gm.unlock_skill("wall_jump")
	gm.set_meta("has_left_glove_arm1", true)
	gm.set_meta("r10_kcc_glove_installed", true)

	var glove_tex := _get_left_glove_texture()
	# 1. Hiệu ứng găng tay bay lên từ trạm nhập vào Sam
	if is_inside_tree() and get_tree().current_scene != null and is_instance_valid(_player_near):
		var fly_fx := LeftGloveFlyEffect.new()
		fly_fx.start_pos = global_position + Vector2(0.0, -48.0)
		fly_fx.target_player = _player_near
		fly_fx.glove_texture = glove_tex
		get_tree().current_scene.add_child(fly_fx)

	# 2. Hiệu ứng Showcase toàn màn hình đúng chuẩn các R trước
	var modal := SHOWCASE_SCRIPT.show_pickup(
		get_tree(),
		"GĂNG TAY TRÁI / GĂNG MA SÁT (TAY 1)",
		"Kỹ năng Bám tường: Trượt tường 2 ô/giây, nhảy tường cao 3 ô.\nĐang chuyển tới Map Phụ Luyện Tập...",
		Color(0.32, 0.96, 1.0),
		glove_tex,
		"glove",
		3.2
	)
	if is_instance_valid(modal):
		modal.finished.connect(func():
			if gm.has_method("start_skill_trial"):
				gm.call_deferred("start_skill_trial", "wall_jump", _player_near)
			elif gm.has_signal("notice"):
				gm.emit_signal("notice", "🧤 Thực hành tức thì: Bám lên Cột trạm cao 4 ô ngay bên phải để lấy Hộp Năng Lượng!")
		)

	_update_prompt()
	queue_redraw()

func _play_kcc_chat_dialogue() -> void:
	if not is_inside_tree():
		return
	var lines := PackedStringArray([
		"Kiên Cún Con: \"Găng ma sát (Tay 1) đã thuần thục! Giờ hãy bám lên Cột trạm cao 4 ô ngay phía trước để lấy Hộp Năng Lượng trước khi tiến sâu vào Cầu Rồng nhé!\"",
		"Sam: \"Được rồi, tôi sẽ leo lên lấy ngay.\"",
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "TIẾP TỤC (J / Space) [OK]"
	get_tree().root.add_child(box)
	box.open_dialogue("Kiên Cún Con — TRẠM SỬA CHỮA CẦU RỒNG", lines, TEX_KCC_PORTRAIT, _player_near)

static func _get_left_glove_texture() -> Texture2D:
	if _cached_glove_tex != null:
		return _cached_glove_tex
	if TEX_LEFT_GLOVE != null:
		_cached_glove_tex = TEX_LEFT_GLOVE
		return _cached_glove_tex
	var path := "res://assets/items/left_glove_friction.png"
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			_cached_glove_tex = res
			return _cached_glove_tex
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img and not img.is_empty():
			_cached_glove_tex = ImageTexture.create_from_image(img)
			return _cached_glove_tex
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var armor_dark := Color(0.10, 0.18, 0.30, 1.0)
	var armor_mid := Color(0.18, 0.34, 0.54, 1.0)
	var armor_hi := Color(0.38, 0.72, 0.96, 1.0)
	var cyan_glow := Color(0.32, 0.98, 1.0, 1.0)
	var gold_pad := Color(1.0, 0.84, 0.24, 1.0)
	for y in range(24, 56):
		for x in range(14, 44):
			var edge := (x == 14 or x == 43 or y == 24 or y == 55)
			img.set_pixel(x, y, cyan_glow if edge else (armor_mid if y < 44 else armor_dark))
	var finger_xs := [15, 22, 29, 36]
	var finger_tops := [10, 7, 8, 12]
	for fi in range(4):
		var fx0: int = finger_xs[fi]
		var fy0: int = finger_tops[fi]
		for y in range(fy0, 25):
			for x in range(fx0, fx0 + 6):
				var is_border := (x == fx0 or x == fx0 + 5 or y == fy0)
				if is_border:
					img.set_pixel(x, y, armor_hi)
				elif y < fy0 + 6:
					img.set_pixel(x, y, gold_pad)
				else:
					img.set_pixel(x, y, armor_mid)
	for y in range(28, 43):
		for x in range(44, 54):
			var is_b := (x == 53 or y == 28 or y == 42)
			img.set_pixel(x, y, armor_hi if is_b else (gold_pad if x >= 49 and y < 35 else armor_mid))
	for y in range(31, 45):
		for x in range(22, 36):
			var d := Vector2(x - 29, y - 38).length()
			if d <= 6.2:
				img.set_pixel(x, y, Color(1, 1, 1, 1) if d < 2.5 else (cyan_glow if d < 4.8 else gold_pad))
	_cached_glove_tex = ImageTexture.create_from_image(img)
	return _cached_glove_tex

func _draw() -> void:
	# Bệ bê tông Trạm Sửa Chữa (kích thước & hình khối đồng nhất 100% với R08)
	draw_rect(Rect2(-64, -92, 128, 92), Color(0.12, 0.16, 0.23, 0.98), true)
	draw_rect(Rect2(-68, -98, 136, 10), Color(0.24, 0.30, 0.39), true)
	draw_rect(Rect2(-64, -92, 128, 92), Color(0.35, 0.85, 1.0, 0.85), false, 2.2)

	# Bậc đứng sàn tương tác phía trước trạm
	draw_rect(Rect2(-64, 0, 128, 6), Color(0.18, 0.24, 0.32, 0.98), true)
	draw_rect(Rect2(-64, 0, 128, 6), Color(0.35, 0.75, 0.95, 0.85), false, 1.5)

	var font := ThemeDB.fallback_font
	var gm := get_node_or_null("/root/GameManager")
	var is_done: bool = _glove_installed or (gm != null and gm.has_skill("wall_jump"))

	# Màn hình hologram KHU VỰC TRẢ LỜI CÂU HỎI
	var pulse := 0.70 + 0.30 * sin(_time * 4.2)
	var screen_rect := Rect2(-56, -82, 54, 54)
	draw_rect(screen_rect, Color(0.03, 0.08, 0.16, 0.98), true)
	draw_rect(screen_rect, Color(0.20, 0.90, 1.0, 0.85 * pulse), false, 2.2)
	# 4 góc neon công nghệ bắt sáng
	draw_line(Vector2(-56, -82), Vector2(-44, -82), Color(1.0, 0.88, 0.35, 0.95), 2.6)
	draw_line(Vector2(-56, -82), Vector2(-56, -70), Color(1.0, 0.88, 0.35, 0.95), 2.6)
	draw_line(Vector2(-2, -82), Vector2(-14, -82), Color(1.0, 0.88, 0.35, 0.95), 2.6)
	draw_line(Vector2(-2, -82), Vector2(-2, -70), Color(1.0, 0.88, 0.35, 0.95), 2.6)

	# Bảng tên màn hình nhô lên: "TRẢ LỜI CÂU HỎI"
	draw_rect(Rect2(-56, -96, 54, 12), Color(0.06, 0.14, 0.24, 0.95), true)
	draw_rect(Rect2(-56, -96, 54, 12), Color(1.0, 0.85, 0.25, 0.90 * pulse), false, 1.4)
	if font:
		draw_string(font, Vector2(-55, -87), Loc.t("TRẢ LỜI CÂU HỎI"), HORIZONTAL_ALIGNMENT_CENTER, 52, 6, Color(1.0, 0.92, 0.35, 0.95))

	# Scanline quét liên tục
	var scan_y: float = lerpf(-80.0, -30.0, fmod(_time * 0.75, 1.0))
	draw_line(Vector2(-54, scan_y), Vector2(-4, scan_y), Color(0.35, 0.95, 1.0, 0.45), 1.5)

	if not is_done:
		# Dấu ? vàng hologram lớn nhấp nháy thu hút người chơi
		draw_circle(Vector2(-29, -55), 15.0, Color(0.18, 0.85, 1.0, 0.20 * pulse))
		if font:
			draw_string(font, Vector2(-36, -44), "?", HORIZONTAL_ALIGNMENT_CENTER, 14, 20, Color(1.0, 0.88, 0.25, 0.98 * pulse))
		var arr_y := -105.0 + sin(_time * 4.5) * 3.5
		draw_colored_polygon([
			Vector2(-29, arr_y + 7.0),
			Vector2(-35, arr_y),
			Vector2(-23, arr_y)
		], Color(1.0, 0.85, 0.25, 0.95 * pulse))
		draw_rect(Rect2(-48, 1, 38, 4), Color(1.0, 0.85, 0.25, 0.85 * pulse), true)
		draw_rect(Rect2(-48, 1, 38, 4), Color(0.20, 0.88, 1.0, 0.95), false, 1.2)
	else:
		# Hiển thị đúng asset Găng tay trái ma sát (Tay 1) trên màn hình hologram
		var g_center := Vector2(-29, -58)
		draw_circle(g_center, 16.0, Color(0.25, 0.95, 1.0, 0.18))
		var glove_tex := _get_left_glove_texture()
		if glove_tex != null:
			draw_texture_rect(glove_tex, Rect2(g_center.x - 16.0, g_center.y - 16.0, 32.0, 32.0), false)
		else:
			draw_rect(Rect2(g_center.x - 8, g_center.y - 4, 16, 14), Color(0.25, 0.92, 1.0, 0.92), true)
			for fi in range(4):
				draw_rect(Rect2(g_center.x - 7 + fi * 4, g_center.y - 12, 3, 7), Color(1.0, 0.85, 0.35, 0.95), true)
		if font:
			draw_string(font, Vector2(-54, -34), Loc.t("GĂNG TAY 1"), HORIZONTAL_ALIGNMENT_CENTER, 50, 7, Color(0.35, 1.0, 0.65, 0.95))

	# Cửa cuốn bên phải
	draw_rect(Rect2(6, -62, 46, 62), Color(0.07, 0.10, 0.14), true)
	draw_rect(Rect2(6, -62, 46, 62), Color(0.26, 0.36, 0.48), false, 1.5)

	# Bảng hiệu trên nóc: TRẠM SỬA CHỮA KCC
	draw_rect(Rect2(-54, -118, 108, 22), Color(0.05, 0.11, 0.20), true)
	draw_rect(Rect2(-54, -118, 108, 22), Color(0.35, 0.9, 1.0), false, 2.0)
	if font:
		draw_string(font, Vector2(-50, -102), Loc.t("TRẠM SỬA CHỮA KCC"), HORIZONTAL_ALIGNMENT_CENTER, 100, 9, Color(0.45, 0.96, 1.0))

	# Nhãn KCC & mũi tên chỉ sang Cột trạm 4 ô bên phải
	if _kcc_visible or Engine.is_editor_hint():
		draw_circle(Vector2(42.0, -34.0), 28.0, Color(0.22, 0.92, 0.85, 0.16))
		if font:
			draw_string(font, Vector2(-12.0, -124.0), Loc.t("Kiên Cún Con"), HORIZONTAL_ALIGNMENT_CENTER, 108, 12, Color(0.42, 0.98, 0.92))
		if is_done and font:
			var px := 60.0 + sin(_time * 4.8) * 4.0
			draw_string(font, Vector2(52.0, -52.0), Loc.t("LEO CỘT 4 Ô ->"), HORIZONTAL_ALIGNMENT_LEFT, 110, 10, Color(1.0, 0.92, 0.32, 0.95 * pulse))
			draw_line(Vector2(px, -44.0), Vector2(px + 20.0, -44.0), Color(0.35, 0.98, 1.0, 0.95 * pulse), 2.4)


class LeftGloveFlyEffect extends Node2D:
	var start_pos := Vector2.ZERO
	var target_player: Node2D = null
	var glove_texture: Texture2D = null
	var _t: float = 0.0
	var _dur: float = 0.72

	func _ready() -> void:
		top_level = true
		z_index = 68
		global_position = start_pos

	func _process(dt: float) -> void:
		_t += dt
		var u: float = clampf(_t / _dur, 0.0, 1.0)
		var dest := start_pos + Vector2(0.0, -36.0)
		if is_instance_valid(target_player):
			dest = target_player.global_position + Vector2(0.0, -18.0)
		var peak := start_pos.lerp(dest, 0.45) + Vector2(0.0, -72.0)
		global_position = start_pos.lerp(peak, u).lerp(peak.lerp(dest, u), u)
		queue_redraw()
		if u >= 1.0:
			queue_free()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 24.0, Color(0.32, 0.96, 1.0, 0.36))
		draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.90, 0.35, 0.42))
		if glove_texture != null:
			var u: float = clampf(_t / _dur, 0.0, 1.0)
			var cur_sz := lerpf(52.0, 22.0, u)
			draw_texture_rect(glove_texture, Rect2(-cur_sz * 0.5, -cur_sz * 0.5, cur_sz, cur_sz), false)

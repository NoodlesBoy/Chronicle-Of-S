@tool
extends Area2D
class_name KcdDikeStation

## Trạm Đê (KCD) ở cuối Room 8:
## - Gọi KCD tới lắp Giáp Ngực S4 (-20% sát thương quái thường, tối thiểu 1 HP; không giảm đòn boss) tốn 50$.
## - Làm bài test trắc nghiệm tại trạm để nhận 50$ và gọi KCD lắp ráp!

const QUIZ_SCENE = preload("res://scenes/progression/upgrades/quiz_panel.tscn")
const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const SHOWCASE_SCRIPT = preload("res://scenes/levels/danang_coastal/mechanics/item_pickup_showcase.gd")
const TEX_NEO: Texture2D = preload("res://assets/characters/boss_neo/boss_neo.png")
const TEX_KCD_SPRITE: Texture2D = preload("res://assets/characters/npc_kien/kien_cun_con.png")
const TEX_KCD_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const TEX_ARMOR: Texture2D = preload("res://assets/items/chest_armor_s4.png")

@export var cost_gold: int = 50
@export_multiline var question: String = "IP 67 hỗ trợ kháng nước & bụi ở ???"
@export var answers: PackedStringArray = ["1,5m & 30p", "1m & 30p"]
@export var correct_answer: int = 2

var _player_near: Node2D = null
var _busy := false
var _armor_installed := false
var _kcd_visible := false
var _quiz_passed := false
var _kcd_sprite: Sprite2D = null
var _time := 0.0

@onready var prompt_label: Label = $PromptLabel

var _redraw_accum := 0.0

func _process(delta: float) -> void:
	_time += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()

func _ready() -> void:
	_kcd_sprite = Sprite2D.new()
	_kcd_sprite.name = "KcdMap1Sprite"
	_kcd_sprite.texture = TEX_KCD_SPRITE
	_kcd_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kcd_sprite.position = Vector2(42.0, -60.2)
	_kcd_sprite.scale = Vector2(0.12992, 0.12992)
	_kcd_sprite.visible = Engine.is_editor_hint() or _kcd_visible
	add_child(_kcd_sprite)
	if prompt_label:
		prompt_label.visible = false
	if Engine.is_editor_hint():
		queue_redraw()
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = body
		_update_prompt()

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
	if _armor_installed or (gm and bool(gm.get_meta("has_chest_armor", false))):
		prompt_label.text = Loc.t("[OK] KCD đã lắp Giáp Ngực S4 (-20% sát thương quái thường)")
	elif gm and not bool(gm.get_meta("has_chest_armor_item", false)):
		prompt_label.text = Loc.t("[!] Cần nhặt Mảnh Giáp Ngực dưới vực nước IP67 trước!")
	else:
		prompt_label.text = Loc.t("[E / J] Trạm Đê KCD (Tầng 2) — Làm bài test & trả 50$ để KCD lắp Giáp S4!")

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _busy or not is_instance_valid(_player_near):
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("attack"):
		_try_open_service()

func _try_open_service() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	if not bool(gm.get_meta("has_chest_armor_item", false)):
		gm.notice.emit("🛡️ Hãy lội xuống vực nước IP67 giữa Room 8 nhặt Mảnh Giáp Ngực rồi quay lên tầng 2 Trạm Đê!")
		return
	if _armor_installed or bool(gm.get_meta("has_chest_armor", false)):
		_play_kcd_chat_dialogue()
		return
	if bool(gm.get_meta("r08_kcd_quiz_done", false)):
		if gm.gold >= cost_gold:
			_install_armor(gm)
		else:
			_play_kcd_need_gold_dialogue(gm)
		return
	_busy = true
	gm.upgrade_dialog_open = true
	var q := UpgradeQuestion.new()
	q.skill = "dash"
	q.skill_title = "TRẠM ĐÊ TẦNG 2 — BÀI TEST LẮP GIÁP S4 (PHÍ 50$)"
	q.question = question
	q.answers = answers
	q.correct_answer = clampi(correct_answer, 1, maxi(1, answers.size()))
	q.success_message = "Đúng rồi! KCD đang xuất hiện để lắp Giáp Ngực S4!"
	var panel := QUIZ_SCENE.instantiate()
	get_tree().root.add_child(panel)
	_quiz_passed = false
	panel.open_checkpoint(q, _player_near, func():
		_quiz_passed = true
		gm.set_meta("r08_kcd_quiz_done", true)
		_kcd_visible = true
		if is_instance_valid(_kcd_sprite):
			_kcd_sprite.visible = true
		queue_redraw()
		var tw_close := panel.create_tween()
		tw_close.tween_interval(0.35)
		tw_close.tween_callback(func():
			if is_instance_valid(panel):
				panel.close()
		)
	)
	panel.closed.connect(func():
		_busy = false
		gm.upgrade_dialog_open = false
		_update_prompt()
		if _quiz_passed or bool(gm.get_meta("r08_kcd_quiz_done", false)):
			if gm.gold >= cost_gold:
				_install_armor(gm)
			else:
				_play_kcd_need_gold_dialogue(gm)
	)

func _install_armor(gm: Node) -> void:
	_kcd_visible = true
	if is_instance_valid(_kcd_sprite):
		_kcd_sprite.visible = true
	queue_redraw()
	_play_kcd_neo_dialogue(gm)

func _play_kcd_neo_dialogue(gm: Node) -> void:
	if not is_inside_tree():
		return
	var lines := PackedStringArray([
		"Kiên Cún Con: \"Chào Sam! Trả lời rất chuẩn, IP67 đúng là chuẩn kháng nước ở độ sâu 1m trong 30 phút!\"",
		Loc.t("Kiên Cún Con: \"Phải mất %d$ vàng để mình sửa chữa và lắp ráp bộ Giáp Ngực S4 này nhé!\"") % cost_gold,
		"Sam: \"Được thôi, cứ làm sao dùng được là ok.\"",
		"Kiên Cún Con: \"Xong rồi! Bộ giáp này sẽ giúp cô chịu đòn tốt hơn. Nhưng tránh được thì cứ tránh.\"",
		"Neo: \"Nhất là đạn của tôi. Đừng chạy ngang lúc tôi đang ngắm.\"",
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "NHẬN GIÁP (J / Space) [OK]"
	get_tree().root.add_child(box)
	box.open_dialogue("Kiên Cún Con & NEO — TRẠM ĐÊ S4", lines, TEX_KCD_PORTRAIT, _player_near)
	box.closed.connect(func():
		_apply_armor_upgrade(gm)
	)

func _apply_armor_upgrade(gm: Node) -> void:
	gm.gold = maxi(0, gm.gold - cost_gold)
	gm.gold_changed.emit(gm.gold)
	gm.set_meta("r08_kcd_armor_repaired", true)
	gm.set_meta("has_chest_armor", true)
	_armor_installed = true
	_kcd_visible = true
	if is_instance_valid(_kcd_sprite):
		_kcd_sprite.visible = true
	if is_instance_valid(_player_near):
		var visuals := _player_near.get_node_or_null("Visuals")
		if visuals:
			visuals.modulate = Color(0.95, 1.0, 1.08, 1.0)
			if visuals is CanvasItem:
				(visuals as CanvasItem).queue_redraw()
			# Hiệu ứng lóe sáng khi mặc Giáp S4 lên khung Sam
			var tw := create_tween()
			visuals.modulate = Color(1.35, 1.85, 2.2, 1.0)
			tw.tween_property(visuals, "modulate", Color(0.95, 1.0, 1.08, 1.0), 0.45)
	if gm.has_method("play_sfx"):
		gm.call("play_sfx", "secret_relic_fanfare", 0.05)
	gm.notice.emit("🛡️ Giáp S4: −20% sát thương mọi đòn đánh (kể cả Boss, tối thiểu 1 HP)!")
	# Showcase thông báo giáp nhập vào Sam kèm dòng chữ chính xác
	SHOWCASE_SCRIPT.show_pickup(
		get_tree(),
		"GIÁP S4 HOÀN TẤT LẮP RÁP",
		"Giáp S4: −20% sát thương mọi đòn đánh (kể cả Boss, tối thiểu 1 HP)\nBộ giáp ngực dã chiến được KCD gia cố hoàn thiện!",
		Color(0.25, 0.95, 1.0),
		TEX_ARMOR,
		"armor",
		2.8
	)
	_update_prompt()
	queue_redraw()

func _play_kcd_chat_dialogue() -> void:
	if not is_inside_tree():
		return
	var lines := PackedStringArray([
		"Kiên Cún Con: \"Bộ Giáp S4 đang hoạt động hoàn hảo! Nó giúp giảm 20% sát thương từ mọi đòn đánh, kể cả Boss iPhone 6 phía trước đấy!\"",
		"Neo: \"Đường phía trước dẫn thẳng tới Đấu trường Đầu Rồng ở Khu 9 đấy Sam.\"",
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "TIẾP TỤC (J / Space) [OK]"
	get_tree().root.add_child(box)
	box.open_dialogue("Kiên Cún Con — TRẠM ĐÊ S4", lines, TEX_KCD_PORTRAIT, _player_near)

func _play_kcd_need_gold_dialogue(gm: Node) -> void:
	gm.notice.emit(Loc.t("💰 Đã qua bài test nhưng chưa đủ %d$ vàng (Hiện có: %d$).") % [cost_gold, gm.gold])
	if not is_inside_tree():
		return
	var lines := PackedStringArray([
		Loc.t("Kiên Cún Con: \"Phải mất %d$ vàng để mình lắp giúp bộ Giáp Ngực S4! Hiện cô mới có %d$, kiếm đủ rồi quay lại nhé.\"") % [cost_gold, gm.gold],
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "ĐÃ HIỂU (J / Space) [OK]"
	get_tree().root.add_child(box)
	box.open_dialogue("Kiên Cún Con — TRẠM ĐÊ S4", lines, TEX_KCD_PORTRAIT, _player_near)

func _draw() -> void:
	# Bệ bê tông Trạm Đê & nhà sửa chữa dã chiến bên đê biển
	draw_rect(Rect2(-64, -92, 128, 92), Color(0.12, 0.16, 0.23, 0.98), true)
	draw_rect(Rect2(-68, -98, 136, 10), Color(0.24, 0.30, 0.39), true)
	draw_rect(Rect2(-64, -92, 128, 92), Color(0.35, 0.85, 1.0, 0.85), false, 2.2)

	# Bậc đứng sàn tương tác phía trước trạm
	draw_rect(Rect2(-64, 0, 128, 6), Color(0.18, 0.24, 0.32, 0.98), true)
	draw_rect(Rect2(-64, 0, 128, 6), Color(0.35, 0.75, 0.95, 0.85), false, 1.5)

	var font := ThemeDB.fallback_font
	var gm := get_node_or_null("/root/GameManager")
	var quiz_done: bool = gm != null and bool(gm.get_meta("r08_kcd_quiz_done", false))

	# Màn hình hologram KHU VỰC TRẢ LỜI CÂU HỎI cực kỳ nổi bật
	var pulse := 0.70 + 0.30 * sin(_time * 4.2)
	var screen_rect := Rect2(-56, -82, 54, 54)
	draw_rect(screen_rect, Color(0.03, 0.08, 0.16, 0.98), true)
	draw_rect(screen_rect, Color(0.20, 0.90, 1.0, 0.85 * pulse), false, 2.2)
	# 4 góc neon công nghệ bắt sáng
	draw_line(Vector2(-56, -82), Vector2(-44, -82), Color(1.0, 0.88, 0.35, 0.95), 2.6)
	draw_line(Vector2(-56, -82), Vector2(-56, -70), Color(1.0, 0.88, 0.35, 0.95), 2.6)
	draw_line(Vector2(-2, -82), Vector2(-14, -82), Color(1.0, 0.88, 0.35, 0.95), 2.6)
	draw_line(Vector2(-2, -82), Vector2(-2, -70), Color(1.0, 0.88, 0.35, 0.95), 2.6)

	# Bảng tên màn hình nhô lên: "BÀI TEST 50$"
	draw_rect(Rect2(-56, -96, 54, 12), Color(0.06, 0.14, 0.24, 0.95), true)
	draw_rect(Rect2(-56, -96, 54, 12), Color(1.0, 0.85, 0.25, 0.90 * pulse), false, 1.4)
	if font:
		draw_string(font, Vector2(-55, -87), Loc.t("TRẢ LỜI CÂU HỎI"), HORIZONTAL_ALIGNMENT_CENTER, 52, 6, Color(1.0, 0.92, 0.35, 0.95))

	# Scanline quét liên tục
	var scan_y: float = lerpf(-80.0, -30.0, fmod(_time * 0.75, 1.0))
	draw_line(Vector2(-54, scan_y), Vector2(-4, scan_y), Color(0.35, 0.95, 1.0, 0.45), 1.5)

	if not quiz_done:
		# Dấu ? vàng hologram lớn nhấp nháy thu hút người chơi
		draw_circle(Vector2(-29, -55), 15.0, Color(0.18, 0.85, 1.0, 0.20 * pulse))
		if font:
			draw_string(font, Vector2(-36, -44), "?", HORIZONTAL_ALIGNMENT_CENTER, 14, 20, Color(1.0, 0.88, 0.25, 0.98 * pulse))
		# Mũi tên chỉ dẫn nhấp nháy từ trên xuống
		var arr_y := -105.0 + sin(_time * 4.5) * 3.5
		draw_colored_polygon([
			Vector2(-29, arr_y + 7.0),
			Vector2(-35, arr_y),
			Vector2(-23, arr_y)
		], Color(1.0, 0.85, 0.25, 0.95 * pulse))
		# Vạch đứng tương tác phát sáng trên sàn
		draw_rect(Rect2(-48, 1, 38, 4), Color(1.0, 0.85, 0.25, 0.85 * pulse), true)
		draw_rect(Rect2(-48, 1, 38, 4), Color(0.20, 0.88, 1.0, 0.95), false, 1.2)
	else:
		# Đã làm xong test: Bản vẽ Giáp Ngực S4 màu xanh lục lam hoàn chỉnh
		draw_colored_polygon([
			Vector2(-39, -68), Vector2(-19, -68), Vector2(-21, -44), Vector2(-29, -38), Vector2(-37, -44)
		], Color(0.28, 0.95, 1.0, 0.92))
		draw_circle(Vector2(-29, -54), 4.5, Color(1.0, 0.90, 0.35, 0.95))
		if font:
			draw_string(font, Vector2(-54, -36), Loc.t("ĐÃ HOÀN TẤT"), HORIZONTAL_ALIGNMENT_CENTER, 50, 7, Color(0.35, 1.0, 0.65, 0.95))

	# Cửa cuốn & bảng hiệu TRẠM ĐÊ KCD
	draw_rect(Rect2(6, -62, 46, 62), Color(0.07, 0.10, 0.14), true)
	draw_rect(Rect2(6, -62, 46, 62), Color(0.26, 0.36, 0.48), false, 1.5)
	draw_rect(Rect2(-48, -118, 96, 22), Color(0.05, 0.11, 0.20), true)
	draw_rect(Rect2(-48, -118, 96, 22), Color(0.35, 0.9, 1.0), false, 2.0)
	if font:
		draw_string(font, Vector2(-36, -102), Loc.t("TRẠM ĐÊ KCD"), HORIZONTAL_ALIGNMENT_CENTER, 76, 11, Color(0.45, 0.96, 1.0))
	# Nhãn KCD phía trên sprite Kiên Cún Con từ Map 1 khi xuất hiện
	if _kcd_visible or Engine.is_editor_hint():
		draw_circle(Vector2(42.0, -34.0), 28.0, Color(0.22, 0.92, 0.85, 0.16))
		if font:
			draw_string(font, Vector2(-12.0, -124.0), Loc.t("Kiên Cún Con"), HORIZONTAL_ALIGNMENT_CENTER, 108, 12, Color(0.42, 0.98, 0.92))

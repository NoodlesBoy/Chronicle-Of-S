@tool
extends "res://scenes/levels/danang_coastal/mechanics/coastal_station_base.gd"
class_name KcdDikeStation

## Trạm Đê (KCD) ở cuối Room 8: lắp Giáp Ngực S4 (-20% sát thương) sau bài test IP67 + 50$.
const TEX_ARMOR: Texture2D = preload("res://assets/items/chest_armor_s4.png")

@export var cost_gold: int = 50
@export_multiline var question: String = "IP 67 hỗ trợ kháng nước & bụi ở ???"
@export var answers: PackedStringArray = ["1,5m & 30p", "1m & 30p"]
@export var correct_answer: int = 2

var _armor_installed := false

func _ready() -> void:
	_setup_station_sprite("KcdMap1Sprite", false)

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

func _try_open_service() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	if not bool(gm.get_meta("has_chest_armor_item", false)):
		gm.notice.emit("🛡️ Hãy lội xuống vực nước IP67 giữa Room 8 nhặt Mảnh Giáp Ngực rồi quay lên tầng 2 Trạm Đê!")
		return
	if _armor_installed or bool(gm.get_meta("has_chest_armor", false)):
		_open_dialogue("Kiên Cún Con — TRẠM ĐÊ S4", PackedStringArray([
			"Kiên Cún Con: \"Bộ Giáp S4 đang hoạt động hoàn hảo! Nó giúp giảm 20% sát thương từ mọi đòn đánh, kể cả Boss iPhone 6 phía trước đấy!\"",
			"Neo: \"Đường phía trước dẫn thẳng tới Đấu trường Đầu Rồng ở Khu 9 đấy Sam.\"",
		]), "TIẾP TỤC (J / Space) [OK]")
		return
	if bool(gm.get_meta("r08_kcd_quiz_done", false)):
		_handle_post_quiz(gm)
		return
	_open_station_quiz(
		gm, "dash", "TRẠM ĐÊ TẦNG 2 — BÀI TEST LẮP GIÁP S4 (PHÍ 50$)",
		question, answers, correct_answer,
		"Đúng rồi! KCD đang xuất hiện để lắp Giáp Ngực S4!", "r08_kcd_quiz_done",
		func():
			if _quiz_passed or bool(gm.get_meta("r08_kcd_quiz_done", false)):
				_handle_post_quiz(gm)
	)

func _handle_post_quiz(gm: Node) -> void:
	if gm.gold >= cost_gold:
		_set_npc_shown(true)
		_open_dialogue("Kiên Cún Con & NEO — TRẠM ĐÊ S4", PackedStringArray([
			"Kiên Cún Con: \"Chào Sam! Trả lời rất chuẩn, IP67 đúng là chuẩn kháng nước ở độ sâu 1m trong 30 phút!\"",
			Loc.t("Kiên Cún Con: \"Phải mất %d$ vàng để mình sửa chữa và lắp ráp bộ Giáp Ngực S4 này nhé!\"") % cost_gold,
			"Sam: \"Được thôi, cứ làm sao dùng được là ok.\"",
			"Kiên Cún Con: \"Xong rồi! Bộ giáp này sẽ giúp cô chịu đòn tốt hơn. Nhưng tránh được thì cứ tránh.\"",
			"Neo: \"Nhất là đạn của tôi. Đừng chạy ngang lúc tôi đang ngắm.\"",
		]), "NHẬN GIÁP (J / Space) [OK]", func(): _apply_armor_upgrade(gm))
	else:
		gm.notice.emit(Loc.t("💰 Đã qua bài test nhưng chưa đủ %d$ vàng (Hiện có: %d$).") % [cost_gold, gm.gold])
		_open_dialogue("Kiên Cún Con — TRẠM ĐÊ S4", PackedStringArray([
			Loc.t("Kiên Cún Con: \"Phải mất %d$ vàng để mình lắp giúp bộ Giáp Ngực S4! Hiện cô mới có %d$, kiếm đủ rồi quay lại nhé.\"") % [cost_gold, gm.gold],
		]), "ĐÃ HIỂU (J / Space) [OK]")

func _apply_armor_upgrade(gm: Node) -> void:
	gm.gold = maxi(0, gm.gold - cost_gold)
	gm.gold_changed.emit(gm.gold)
	gm.set_meta("r08_kcd_armor_repaired", true)
	gm.set_meta("has_chest_armor", true)
	_armor_installed = true
	_set_npc_shown(true)
	if is_instance_valid(_player_near):
		var visuals := _player_near.get_node_or_null("Visuals")
		if visuals:
			if visuals is CanvasItem:
				(visuals as CanvasItem).queue_redraw()
			var tw := create_tween()
			visuals.modulate = Color(1.35, 1.85, 2.2, 1.0)
			tw.tween_property(visuals, "modulate", Color(0.95, 1.0, 1.08, 1.0), 0.45)
	if gm.has_method("play_sfx"):
		gm.call("play_sfx", "secret_relic_fanfare", 0.05)
	gm.notice.emit("🛡️ Giáp S4: −20% sát thương mọi đòn đánh (kể cả Boss, tối thiểu 1 HP)!")
	SHOWCASE_SCRIPT.show_pickup(
		get_tree(), "GIÁP S4 HOÀN TẤT LẮP RÁP",
		"Giáp S4: −20% sát thương mọi đòn đánh (kể cả Boss, tối thiểu 1 HP)\nBộ giáp ngực dã chiến được KCD gia cố hoàn thiện!",
		Color(0.25, 0.95, 1.0), TEX_ARMOR, "armor", 2.8
	)
	_update_prompt()

func _draw() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var quiz_done: bool = gm != null and bool(gm.get_meta("r08_kcd_quiz_done", false))
	_draw_station_shell(quiz_done, "TRẠM ĐÊ KCD", 96.0, 11, func(font: Font, _pulse: float):
		draw_colored_polygon([Vector2(-39, -68), Vector2(-19, -68), Vector2(-21, -44), Vector2(-29, -38), Vector2(-37, -44)], Color(0.28, 0.95, 1.0, 0.92))
		draw_circle(Vector2(-29, -54), 4.5, Color(1.0, 0.90, 0.35, 0.95))
		if font:
			draw_string(font, Vector2(-54, -36), Loc.t("ĐÃ HOÀN TẤT"), HORIZONTAL_ALIGNMENT_CENTER, 50, 7, Color(0.35, 1.0, 0.65, 0.95))
	)

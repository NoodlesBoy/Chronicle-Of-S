@tool
extends Node2D
class_name DanangItems

const ART = preload("res://scenes/levels/danang_coastal/mechanics/danang_realistic_art.gd")
const SHOWCASE_SCRIPT = preload("res://scenes/levels/danang_coastal/mechanics/item_pickup_showcase.gd")
const TEX_CHEST_ARMOR: Texture2D = preload("res://assets/items/chest_armor_s4.png")
const TEX_GALAXY_S5: Texture2D = preload("res://assets/items/galaxy_s5_phone.png")
const TEX_ELECTRICAL_BOX: Texture2D = preload("res://assets/items/electrical_box_r10.png")

static func _get_electrical_box_texture() -> Texture2D: return TEX_ELECTRICAL_BOX
static func _get_galaxy_s5_texture() -> Texture2D: return TEX_GALAXY_S5
static func _get_chest_armor_texture() -> Texture2D: return TEX_CHEST_ARMOR

signal chest_armor_picked_up
signal secret_crystal_viewed

enum ItemType {
	S_BEAM_CHEST, SOFT_BARRIER_GATE, CHEST_ARMOR_ITEM, FAST_CHARGER_CHEST,
	S7_LOCKED_CHEST, MEMORY_SHARD_2, BOSS_MEMORY_IPHONE, SECRET_CRYSTAL,
	SECRET_ENERGY_CORE, ENERGY_BOX, MAINTENANCE_HEAL_STATION, MEMORY_SHARD_S4, WARDEN_CHEST
}

const COLLECTED_METAS := {
	ItemType.S_BEAM_CHEST: ["has_s_beam"],
	ItemType.CHEST_ARMOR_ITEM: ["has_chest_armor_item"],
	ItemType.BOSS_MEMORY_IPHONE: ["boss_iphone6_memory"],
	ItemType.SECRET_CRYSTAL: ["secret_crystal_viewed"],
	ItemType.SECRET_ENERGY_CORE: ["danang_secret_energy_core"],
	ItemType.MAINTENANCE_HEAL_STATION: ["danang_secret_heal_used", "has_shard_s5"],
	ItemType.MEMORY_SHARD_2: ["has_shard_s3"],
	ItemType.MEMORY_SHARD_S4: ["has_shard_s4"],
	ItemType.WARDEN_CHEST: ["has_warden_chest"],
}

const PROMPT_TEXTS := {
	ItemType.CHEST_ARMOR_ITEM: "[E] Nhặt Mảnh Giáp Ngực dưới dòng nước xiết IP67",
	ItemType.FAST_CHARGER_CHEST: "[E] Mở Rương: Bộ Sạc Nhanh",
	ItemType.S7_LOCKED_CHEST: "Rương S-Beam (Khóa chặt bằng xích sắt)",
	ItemType.MEMORY_SHARD_2: "[E] Nhặt Mảnh Ghép Ký Ức S3",
	ItemType.MEMORY_SHARD_S4: "[E] Nhặt Mảnh Ghép Ký Ức S4",
	ItemType.WARDEN_CHEST: "[E] Kiểm Tra Rương Báu Của Kẻ Canh Giữ",
	ItemType.BOSS_MEMORY_IPHONE: "[E] Thu Nhận Ký Ức Boss Chính 1/6 — iPhone 6",
	ItemType.SECRET_CRYSTAL: "[E] Chạm vào Tinh Thể Ký Ức",
	ItemType.SECRET_ENERGY_CORE: "[E] Mở Rương: Lõi Năng Lượng Khí Qi",
	ItemType.ENERGY_BOX: "[E] Mở Hộp Năng Lượng (Bám Tường)",
	ItemType.MAINTENANCE_HEAL_STATION: "[E] Thu nhận Mảnh Ký Ức S5 (Galaxy S5 · Hồi đầy HP)",
}

@export var item_type: ItemType = ItemType.S_BEAM_CHEST:
	set(value):
		item_type = value
		queue_redraw()
@export var is_collected := false
@export var require_pirate_key := false
@export var start_hidden_until_revealed := false

var _time := 0.0
var _hit_shake := 0.0
var _redraw_accum := 0.0

@onready var interact_area: Area2D = $InteractArea
@onready var label_prompt: Label = $LabelPrompt
@onready var hurtbox: Area2D = $Hurtbox

func _ready() -> void:
	add_to_group("danang_interactables")
	if label_prompt:
		label_prompt.visible = false
	if Engine.is_editor_hint():
		queue_redraw()
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and COLLECTED_METAS.has(item_type):
		for mk in COLLECTED_METAS[item_type]:
			if bool(gm.get_meta(mk, false)):
				is_collected = true
				break
	if is_collected and hurtbox:
		hurtbox.set_deferred("monitorable", false)
	if start_hidden_until_revealed and not is_collected:
		visible = false
	if interact_area:
		interact_area.body_entered.connect(_on_body_entered)
		interact_area.body_exited.connect(_on_body_exited)
	set_process(visible and not is_collected)

func reveal_from_hold() -> void:
	visible = true
	set_process(not is_collected)
	queue_redraw()
	_pop_effect(Color(1.0, 0.85, 0.35))

func reveal_drop_with_flash(start_pos: Vector2, target_ground_y: float, flash_col: Color = Color(1.0, 0.85, 0.35)) -> void:
	visible = true
	set_process(not is_collected)
	global_position = start_pos
	modulate = Color(1.8, 1.8, 2.0, 1.0)
	var tw := create_tween()
	tw.tween_property(self, "global_position:y", target_ground_y, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "global_position:y", target_ground_y - 22.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position:y", target_ground_y, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): _play_landing_flash_vfx(flash_col))

func _play_landing_flash_vfx(flash_col: Color) -> void:
	modulate = flash_col * 2.8
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.5)
	var fx := ItemLandingFlashVFX.new()
	fx.global_position = global_position + Vector2(0, -18)
	fx.accent_color = flash_col
	var host := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if host != null:
		host.add_child(fx)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "popup_flash", 0.04)

func _process(delta: float) -> void:
	_time += delta
	var shaking := _hit_shake > 0.0
	if shaking:
		_hit_shake = maxf(0.0, _hit_shake - delta * 6.0)
	if not is_collected or shaking:
		_redraw_accum += delta
		if shaking or _redraw_accum >= 0.05:
			_redraw_accum = 0.0
			queue_redraw()
	else:
		set_process(false)

func _on_body_entered(body: Node2D) -> void:
	if not visible or (is_collected and item_type != ItemType.S7_LOCKED_CHEST):
		return
	if body.is_in_group("player"):
		label_prompt.visible = true
		_update_prompt_text()
		if item_type == ItemType.S7_LOCKED_CHEST:
			var neos := get_tree().get_nodes_in_group("neo_companion")
			if neos.size() > 0:
				neos[0].say_short("...", 2.0)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		label_prompt.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not visible or not label_prompt.visible or is_collected:
		return
	if event.is_action_pressed("interact"):
		collect()

func _is_pirate_locked(gm: Node) -> bool:
	return require_pirate_key and (gm == null or not bool(gm.get_meta("r07_pirate_key_given", false)))

func receive_slash(_dmg: int, _dir: Vector2, _hit_pos: Vector2) -> bool:
	if is_collected or item_type != ItemType.S_BEAM_CHEST:
		return false
	var gm := get_node_or_null("/root/GameManager")
	if _is_pirate_locked(gm):
		_hit_shake = 0.6
		set_process(true)
		if gm:
			gm.notice.emit("🔒 Cướp Biển đang giữ chìa khóa rương — nói chuyện với hắn để mở!")
		return false
	_hit_shake = 1.0
	set_process(true)
	collect()
	return true

func _update_prompt_text() -> void:
	if item_type == ItemType.S_BEAM_CHEST:
		var gm := get_node_or_null("/root/GameManager")
		label_prompt.text = Loc.t("🔒 Đang khóa — nói chuyện với Cướp Biển!" if _is_pirate_locked(gm) else "[E / J] Mở Rương Gươm S-Beam")
	elif PROMPT_TEXTS.has(item_type):
		label_prompt.text = Loc.t(PROMPT_TEXTS[item_type])

func _award_standard(gm: Node, player: Node, metas: Array, heal_full: bool, add_qi_amt: float, gold_amt: int, sfx: String, notice_txt: String, pop_col: Color, title: String, desc: String, sc_col: Color, tex: Texture2D, kind: String, dur: float) -> CanvasLayer:
	is_collected = true
	if heal_full and player and player.has_method("heal"):
		player.heal(999)
	if gm:
		for mk in metas:
			gm.set_meta(mk, true)
		if add_qi_amt > 0.0 and gm.has_method("add_qi"):
			gm.call("add_qi", add_qi_amt)
		if gold_amt > 0 and gm.has_method("award_gold"):
			gm.call("award_gold", gold_amt, global_position)
		if not sfx.is_empty() and gm.has_method("play_sfx"):
			gm.call("play_sfx", sfx, 0.04)
		if not notice_txt.is_empty():
			gm.notice.emit(notice_txt)
	if pop_col.a > 0.0:
		_pop_effect(pop_col)
	return SHOWCASE_SCRIPT.show_pickup(get_tree(), title, desc, sc_col, tex, kind, dur)

func collect() -> void:
	if is_collected and item_type != ItemType.S7_LOCKED_CHEST:
		return
	var gm := get_node_or_null("/root/GameManager")
	var players := get_tree().get_nodes_in_group("player")
	var player: Node2D = players[0] if players.size() > 0 else null
	match item_type:
		ItemType.S_BEAM_CHEST:
			if _is_pirate_locked(gm):
				if gm:
					gm.notice.emit("🔒 Khóa chặt. Hãy nhận chìa từ NPC Cướp Biển trên boong!")
				return
			if hurtbox:
				hurtbox.set_deferred("monitorable", false)
			if player and "combat" in player and is_instance_valid(player.combat) and "unarmed_mode" in player.combat:
				player.combat.unarmed_mode = false
			var metas := ["has_s_beam"]
			if get_parent() == null or get_parent().get_node_or_null("MemoryShard_S3") == null:
				metas.append("has_shard_s3")
			if gm:
				gm.set_meta("unarmed_mode", false)
			var sc := _award_standard(gm, player, metas, false, 5.0, 0, "secret_relic_fanfare",
				"⚔️ NHẬN GƯƠM S-BEAM (thay gậy) & SẠC ĐẦY KHÍ QI! Sang trái qua thang đọc Bảng Hướng Dẫn!",
				Color(0, 0, 0, 0), "GƯƠM S-BEAM",
				"Vũ khí cộng hưởng quang học thay thế gậy.\nĐòn 3 trong combo (J-J-J) chém mạnh, phá khiên và cắt đứt lưới thép!",
				Color(0.20, 0.98, 0.78), ART.get_sbeam_sword_texture(), "sword", 2.5)
			sc.finished.connect(func():
				if is_inside_tree():
					_spawn_sbeam_reveal_vfx(player))
		ItemType.CHEST_ARMOR_ITEM:
			if hurtbox:
				hurtbox.set_deferred("monitorable", false)
			if gm and not bool(gm.get_meta("r08_kcd_armor_repaired", false)):
				gm.set_meta("has_chest_armor", false)
			var sc := _award_standard(gm, player, ["has_chest_armor_item"], false, 0.0, 0, "",
				"🛡️ Đã thu Mảnh Giáp Ngực (cũ nát — Sam chưa mặc được, cần sửa tại Trạm Đê KCD tầng 2)!",
				Color(0.35, 0.9, 1.0), "MẢNH GIÁP NGỰC (CŨ NÁT)",
				"Giáp bảo hộ rơi dưới dòng nước chảy xiết IP67.\nHiện quá cũ nát nên Sam chưa thể mặc ngay — hãy mang tới Trạm Đê KCD sửa chữa!",
				Color(0.35, 0.85, 1.0), TEX_CHEST_ARMOR, "armor", 1.8)
			if sc:
				sc.finished.connect(func():
					if is_inside_tree():
						_spawn_chest_armor_reveal_vfx(player)
						chest_armor_picked_up.emit())
			else:
				chest_armor_picked_up.emit()
		ItemType.FAST_CHARGER_CHEST, ItemType.ENERGY_BOX:
			_award_standard(gm, player, [], true, 5.0, 0, "",
				"🔋 ĐÃ MỞ HỘP ĐIỆN NĂNG LƯỢNG: Hồi đầy HP và sạc đầy Khí Qi!",
				Color(1.0, 0.85, 0.25), "HỘP ĐIỆN NĂNG LƯỢNG TRẠM CẦU",
				"Hồi phục toàn bộ HP và sạc đầy ngay thanh Khí Qi!",
				Color(1.0, 0.86, 0.28), TEX_ELECTRICAL_BOX, "energy", 2.2)
		ItemType.S7_LOCKED_CHEST:
			if gm:
				gm.notice.emit("🔒 Khóa chặt. Không phải khóa thường.")
		ItemType.MEMORY_SHARD_2:
			_award_standard(gm, player, ["has_shard_s3", "danang_memory_shard_2"], false, 0.0, 0, "",
				"🔮 ĐÃ THU NHẬN MẢNH GHÉP KÝ ỨC S3! Làm bài test của mảnh tại Trạm Lưu trên boong!",
				Color(0.85, 0.35, 1.0), "MẢNH KÝ ỨC S3",
				"Mảnh dữ liệu Dự án 'S' kết nối từ Hà Nội tới con tàu đắm Đà Nẵng.",
				Color(0.28, 0.96, 0.86), ART.get_memory_shard_s3_texture(), "shard", 2.3)
		ItemType.MEMORY_SHARD_S4:
			_award_standard(gm, player, ["has_shard_s4"], true, 5.0, 0, "",
				"🔮 ĐÃ THU NHẬN MẢNH GHÉP KÝ ỨC S4 (+ HỒI ĐẦY HP & KHÍ QI)! Giải mã bài test S4 tại Trạm Lưu!",
				Color(0.35, 0.85, 1.0), "MẢNH GHÉP KÝ ỨC S4",
				"Mảnh dữ liệu thế hệ Galaxy S4 thu hồi sau khi vượt qua Boss iPhone 6.\nĐã hồi đầy 100% HP & Khí Qi cho Sam — hãy tới Điểm Lưu cạnh bên giải mã câu hỏi!",
				Color(0.35, 0.88, 1.0), ART.get_memory_shard_s4_texture(), "shard", 2.8)
		ItemType.WARDEN_CHEST:
			_award_standard(gm, player, ["has_warden_chest"], false, 0.0, 0, "",
				"🗝️ “Chìa khóa vẫn nằm trong tay kẻ canh giữ, khi hắn gục ngã, hãy trở lại… thứ bên trong vẫn đang chờ ngươi.” (Đã cất Rương vào hành trang Sam tới S7)",
				Color(1.0, 0.78, 0.25), "RƯƠNG BÁU CỦA KẺ CANH GIỮ (ĐANG KHÓA)",
				"“Chìa khóa vẫn nằm trong tay kẻ canh giữ, khi hắn gục ngã, hãy trở lại… thứ bên trong vẫn đang chờ ngươi.”\n(Vật phẩm đã lưu vào hành trang của Sam — treo tới S7 khi Neo nổ sẽ mở rương cứu Neo)",
				Color(1.0, 0.82, 0.28), ART.get_warden_chest_texture(), "warden_chest", 3.5)
		ItemType.MAINTENANCE_HEAL_STATION:
			_award_standard(gm, player, ["has_shard_s5", "danang_secret_s5_collected", "danang_secret_heal_used"], true, 0.0, 0, "",
				"📱 ĐÃ THU THẬP MẢNH KÝ ỨC S5 (Samsung Galaxy S5 · IP67): Hồi đầy 100% HP cho Sam!",
				Color(0.25, 0.95, 1.0), "MẢNH KÝ ỨC S5 · GALAXY S5 (IP67)",
				"Huyền thoại kháng nước & bụi IP67 thời kỳ đầu... Hồi phục toàn bộ HP cho Sam và mở khóa mảnh ký ức công nghệ ngầm!",
				Color(0.25, 0.92, 1.0), TEX_GALAXY_S5, "shard", 3.2)
		ItemType.BOSS_MEMORY_IPHONE:
			_award_standard(gm, player, ["boss_iphone6_memory"], true, 5.0, 0, "",
				"📱 ĐÃ THU NHẬN KÝ ỨC IPHONE 6 (Boss chính 1/6 tính True Ending)! Đã hồi đầy HP & Khí Qi!",
				Color(1.0, 0.95, 0.8), "KÝ ỨC BOSS 1/6 — IPHONE 6",
				"Ký ức Boss CHÍNH 1/6 (tính True Ending, phát lại ở S26).\nĐã hồi phục 100% Máu và sạc đầy Khí Qi!",
				Color(0.95, 0.88, 0.45), ART.get_boss_iphone6_texture(), "iphone", 2.8)
		ItemType.SECRET_CRYSTAL:
			is_collected = true
			if player and player.has_method("heal"):
				player.heal(999)
			_play_secret_crystal_cutscene(player)
		ItemType.SECRET_ENERGY_CORE:
			_award_standard(gm, player, ["danang_secret_energy_core"], true, 5.0, 100, "secret_relic_fanfare",
				"✨ ĐÃ NHẬN LÕI NĂNG LƯỢNG KHÍ QI! Hồi đầy HP, đầy Khí Qi & +100 Vàng!",
				Color(1.0, 0.85, 0.2), "LÕI NĂNG LƯỢNG KHÍ QI",
				"Lõi cộng hưởng năng lượng ẩn dưới gầm cầu.\nHồi đầy 100% HP, nạp đầy thanh Khí Qi và thưởng +100 Vàng!",
				Color(1.0, 0.86, 0.25), null, "core", 2.8)
	if is_collected and label_prompt:
		label_prompt.visible = false
	queue_redraw()

func _spawn_chest_armor_reveal_vfx(target_player: Node2D) -> void:
	var rev := ItemFlyRevealVFX.new()
	rev.global_position = global_position + Vector2(0, -24)
	rev.configure(target_player, "armor", TEX_CHEST_ARMOR, null)
	get_parent().add_child(rev)

func _spawn_sbeam_reveal_vfx(target_player: Node2D) -> void:
	var rev := ItemFlyRevealVFX.new()
	rev.global_position = global_position + Vector2(0, -18)
	rev.configure(target_player, "sword", ART.get_sbeam_sword_texture(), ART.get_memory_shard_s3_texture())
	get_parent().add_child(rev)
	rev.reveal_completed.connect(func():
		if not is_inside_tree() or not is_instance_valid(target_player) or get_parent() == null:
			return
		if get_parent().get_node_or_null("MemoryShard_S3") != null:
			return
		var board := get_parent().get_node_or_null("SBeamTutorialBoard")
		if board and board.has_method("open_tutorial_board") and not bool(board.get("_has_auto_shown")):
			board.set("_has_auto_shown", true)
			board.set("_player_inside", target_player)
			board.call("open_tutorial_board"))

func _pop_effect(col: Color) -> void:
	if label_prompt:
		label_prompt.visible = false
	var tw := create_tween()
	tw.tween_property($Visual, "modulate", col * 2.0, 0.1)
	tw.tween_property($Visual, "scale", Vector2(1.4, 1.4), 0.12)
	tw.parallel().tween_property($Visual, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func(): $Visual.visible = false)

func _play_secret_crystal_cutscene(target_player: Node2D = null) -> void:
	secret_crystal_viewed.emit()
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("secret_crystal_viewed", true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "secret_glass_shatter", 0.03)
			gm.call("play_sfx", "secret_relic_fanfare", 0.02)
		gm.notice.emit("🔮 KÝ ỨC VỠ CHỚP HIỆN: Hình bóng người cầm bút phát sáng (Neo) đứng trong mưa đêm trên Cầu Rồng... Đã hồi đầy 100% HP cho Sam!")
	if is_instance_valid(target_player) and target_player.has_method("heal"):
		target_player.call("heal", 999)
	var layer := CanvasLayer.new()
	layer.layer = 110
	layer.add_child(NightRainSilhouetteVision.new())
	get_tree().root.add_child(layer)
	var tw := layer.create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(func():
		if is_instance_valid(target_player) and target_player.has_method("heal"):
			target_player.call("heal", 999)
		layer.queue_free())

func _draw_glow_badge(center: Vector2, outer_r: float, inner_r: float, arc_r: float, glow_col: Color, inner_col: Color, arc_col: Color, tex: Texture2D, tex_rect: Rect2, label_txt: String, label_pos: Vector2, label_w: float, label_col: Color) -> void:
	draw_circle(center, outer_r, glow_col)
	draw_circle(center, inner_r, inner_col)
	if arc_r > 0.0:
		draw_arc(center, arc_r, 0.0, TAU, 32, arc_col, 2.0)
	if tex != null:
		draw_texture_rect(tex, tex_rect, false)
	if not label_txt.is_empty() and ThemeDB.fallback_font != null:
		draw_string(ThemeDB.fallback_font, label_pos, Loc.t(label_txt), HORIZONTAL_ALIGNMENT_CENTER, label_w, 9, label_col)

func _draw() -> void:
	match item_type:
		ItemType.S_BEAM_CHEST: _draw_institute_weapon_crate(false); return
		ItemType.S7_LOCKED_CHEST: _draw_institute_weapon_crate(true); return
		ItemType.SECRET_CRYSTAL: _draw_secret_memory_crystal(); return
		ItemType.SECRET_ENERGY_CORE: _draw_secret_energy_core_case(); return
	if is_collected:
		return
	var pulse := 0.78 + 0.22 * sin(_time * 4.5)
	var bob_y := sin(_time * 3.2) * 4.0
	match item_type:
		ItemType.MEMORY_SHARD_2:
			var p2 := 0.75 + 0.25 * sin(_time * 4.0)
			_draw_glow_badge(Vector2(0, -20), 22.0, 14.0, 0.0, Color(0.18, 0.96, 0.78, 0.25 * p2), Color(1, 1, 1, 0.35 * p2), Color.TRANSPARENT, ART.get_memory_shard_s3_texture(), Rect2(-11, -39, 22, 38), "", Vector2.ZERO, 0.0, Color.WHITE)
		ItemType.MEMORY_SHARD_S4:
			_draw_glow_badge(Vector2(0, -28 + bob_y), 30.0, 19.0, 26.0, Color(0.25, 0.82, 1.0, 0.28 * pulse), Color(1.0, 0.95, 1.0, 0.38 * pulse), Color(0.45, 0.92, 1.0, 0.75 * pulse), ART.get_memory_shard_s4_texture(), Rect2(-15, -54 + bob_y, 30, 52), "MẢNH S4", Vector2(-42, -60 + bob_y), 84.0, Color(0.55, 0.95, 1.0, 0.95 * pulse))
		ItemType.WARDEN_CHEST:
			var pw := 0.75 + 0.25 * sin(_time * 4.0)
			var wtex: Texture2D = ART.get_warden_chest_texture()
			_draw_glow_badge(Vector2(0, -26), 36.0, 22.0, 32.0, Color(1.0, 0.78, 0.22, 0.25 * pw), Color(1.0, 0.92, 0.55, 0.30 * pw), Color(1.0, 0.85, 0.30, 0.70 * pw), wtex, Rect2(-26, -52, 52, 52), "🔒 RƯƠNG KẺ CANH GIỮ", Vector2(-50, -58), 100.0, Color(1.0, 0.88, 0.35, 0.98 * pw))
			if wtex == null:
				draw_rect(Rect2(-24, -44, 48, 44), Color(0.58, 0.38, 0.26), true)
				draw_rect(Rect2(-24, -44, 48, 44), Color(0.98, 0.78, 0.25), false, 3.0)
		ItemType.MAINTENANCE_HEAL_STATION:
			_draw_glow_badge(Vector2(0, -28 + bob_y), 32.0, 20.0, 28.0, Color(0.20, 0.85, 1.0, 0.26 * pulse), Color(1, 1, 1, 0.38 * pulse), Color(0.40, 0.95, 1.0, 0.85 * pulse), TEX_GALAXY_S5, Rect2(-16, -56 + bob_y, 32, 56), "MẢNH S5 (IP67)", Vector2(-48, -62 + bob_y), 96.0, Color(0.45, 0.98, 1.0, 0.95 * pulse))
		ItemType.CHEST_ARMOR_ITEM:
			_draw_chest_armor_pedestal()
		ItemType.ENERGY_BOX, ItemType.FAST_CHARGER_CHEST:
			draw_circle(Vector2(0.0, -24.0), 26.0, Color(1.0, 0.85, 0.25, 0.20 * (0.78 + 0.22 * sin(_time * 4.2))))
			draw_texture_rect(TEX_ELECTRICAL_BOX, Rect2(-22.0, -46.0, 44.0, 44.0), false)
		_:
			draw_rect(Rect2(-16, -20, 32, 20), Color(0.2, 0.5, 0.8), true)
			draw_rect(Rect2(-16, -20, 32, 20), Color(0.9, 0.95, 1.0), false, 2.0)

func _draw_chest_armor_pedestal() -> void:
	var rock_pts := PackedVector2Array([Vector2(-28, 4), Vector2(-30, -4), Vector2(-22, -12), Vector2(-10, -15), Vector2(10, -15), Vector2(22, -12), Vector2(30, -4), Vector2(28, 4)])
	draw_colored_polygon(rock_pts, Color(0.24, 0.28, 0.35, 0.98))
	draw_polyline(rock_pts, Color(0.42, 0.48, 0.58, 0.95), 1.8)
	draw_line(Vector2(-18, -12), Vector2(18, -12), Color(0.28, 0.48, 0.32, 0.90), 2.2)
	draw_line(Vector2(-6, -14), Vector2(-12, -4), Color(0.12, 0.15, 0.20, 0.95), 1.6)
	draw_line(Vector2(8, -13), Vector2(14, -3), Color(0.12, 0.15, 0.20, 0.95), 1.6)
	var base_pulse := 0.72 + 0.28 * sin(_time * 3.8)
	var bob_y := sin(_time * 2.5) * 3.0
	var c := Vector2(0.0, -36.0 + bob_y)
	draw_circle(c, 28.0, Color(0.20, 0.82, 1.0, 0.22 * base_pulse))
	draw_circle(c, 18.0, Color(0.70, 0.95, 1.0, 0.30 * base_pulse))
	draw_arc(c, 24.0, 0.0, TAU, 28, Color(0.45, 0.92, 1.0, 0.65 * base_pulse), 1.8)
	for ri in range(4):
		var ang := _time * 0.8 + float(ri) * (PI * 0.5)
		draw_line(c, c + Vector2(cos(ang), sin(ang)) * (22.0 + 6.0 * base_pulse), Color(0.55, 0.96, 1.0, 0.45 * base_pulse), 1.5)
	for pi in range(3):
		var ph := fmod(_time * 1.5 + float(pi) * 1.2, 2.0)
		draw_circle(c + Vector2(sin(_time * 2.0 + float(pi) * 2.1) * 14.0, 10.0 - ph * 18.0), 1.8, Color(1.0, 1.0, 0.75, (1.0 - ph * 0.5) * base_pulse))
	var cycle := fmod(_time, 5.0)
	var flash_t := sin((cycle / 0.9) * PI) if cycle < 0.9 else 0.0
	if flash_t > 0.01:
		var fr := 20.0 + flash_t * 36.0
		draw_circle(c, fr, Color(0.35, 0.90, 1.0, 0.35 * flash_t))
		draw_circle(c, 14.0 + flash_t * 12.0, Color(1, 1, 1, 0.75 * flash_t))
		draw_arc(c, fr, 0, TAU, 32, Color(0.60, 0.98, 1.0, 0.85 * flash_t), 2.4)
		var rl := 38.0 * flash_t
		draw_line(c - Vector2(0, rl), c + Vector2(0, rl), Color(1, 1, 1, 0.95 * flash_t), 2.4)
		draw_line(c - Vector2(rl, 0), c + Vector2(rl, 0), Color(1, 1, 1, 0.95 * flash_t), 2.4)
	var armor_rect := Rect2(-20, -56 + bob_y, 40, 48)
	draw_texture_rect(TEX_CHEST_ARMOR, armor_rect, false)
	if flash_t > 0.01:
		draw_texture_rect(TEX_CHEST_ARMOR, armor_rect, false, Color(1.4, 1.4, 1.4, 0.65 * flash_t))
	if ThemeDB.fallback_font:
		draw_string(ThemeDB.fallback_font, Vector2(-48, -62 + bob_y), Loc.t("GIÁP NGỰC"), HORIZONTAL_ALIGNMENT_CENTER, 96, 9, Color(0.45, 0.96, 1.0, 0.95 * base_pulse))

func _draw_institute_weapon_crate(is_chained: bool = false) -> void:
	var dent_pts := PackedVector2Array([Vector2(-26, 0), Vector2(-28, -16), Vector2(-22, -26), Vector2(-8, -28), Vector2(2, -25), Vector2(24, -27), Vector2(27, -12), Vector2(26, 0)])
	var border_col := Color(0.48, 0.58, 0.68)
	var rust_col := Color(0.38, 0.22, 0.14, 0.85)
	draw_colored_polygon(dent_pts, Color(0.20, 0.23, 0.27) if not is_collected else Color(0.14, 0.16, 0.19))
	draw_polyline(dent_pts + PackedVector2Array([Vector2(-26, 0)]), border_col, 2.0)
	draw_line(Vector2(-20, -20), Vector2(-8, -10), rust_col, 2.2)
	draw_line(Vector2(8, -22), Vector2(20, -8), rust_col, 2.0)
	draw_line(Vector2(-16, -6), Vector2(18, -6), Color(0.12, 0.14, 0.18), 2.2)
	for rx in [-21, 21]:
		draw_circle(Vector2(rx, -4), 1.6, Color(0.65, 0.72, 0.80))
		draw_circle(Vector2(rx, -20), 1.6, Color(0.65, 0.72, 0.80))
	for sx in [-24, 18]:
		draw_rect(Rect2(sx, -24, 6, 24), Color(0.16, 0.19, 0.23), true)
		draw_rect(Rect2(sx, -24, 6, 24), Color(0.35, 0.45, 0.55), false, 1.2)
	var font := ThemeDB.fallback_font
	if not is_collected:
		var pulse := 0.65 + 0.35 * sin(_time * 4.5)
		draw_line(Vector2(-22, -19), Vector2(23, -19), Color(0.25, 0.95, 1.0, 0.65 * pulse), 2.5)
		draw_circle(Vector2(0, -12), 16.0, Color(0.20, 0.90, 1.0, 0.15 * pulse))
		draw_rect(Rect2(-20, -17, 40, 12), Color(0.06, 0.10, 0.15, 0.95), true)
		draw_rect(Rect2(-20, -17, 40, 12), Color(0.30, 0.90, 1.0, 0.75 * pulse), false, 1.2)
		if font:
			draw_string(font, Vector2(-19, -8), "S-BEAM", HORIZONTAL_ALIGNMENT_CENTER, 38, 8, Color(0.40, 1.0, 0.95, 0.98))
	else:
		draw_colored_polygon([Vector2(-26, -26), Vector2(-38, -44), Vector2(4, -48), Vector2(-12, -26)], Color(0.24, 0.28, 0.33))
		draw_line(Vector2(-26, -26), Vector2(-38, -44), border_col, 2.0)
		if font:
			draw_string(font, Vector2(-19, -8), "S-BEAM", HORIZONTAL_ALIGNMENT_CENTER, 38, 8, Color(0.35, 0.50, 0.55, 0.6))
	if is_chained:
		draw_line(Vector2(-26, -25), Vector2(25, -2), Color(0.60, 0.65, 0.72), 3.2)
		draw_line(Vector2(25, -25), Vector2(-26, -2), Color(0.60, 0.65, 0.72), 3.2)
		draw_line(Vector2(-26, -25), Vector2(25, -2), Color(0.22, 0.14, 0.08, 0.7), 1.2)
		draw_arc(Vector2(0, -14), 5.5, PI, TAU, 10, Color(0.80, 0.85, 0.90), 2.4)
		draw_rect(Rect2(-7, -14, 14, 12), Color(0.68, 0.50, 0.18), true)
		draw_rect(Rect2(-7, -14, 14, 12), Color(0.92, 0.78, 0.32), false, 1.4)
		draw_circle(Vector2(0, -8), 1.8, Color(0.12, 0.10, 0.08))

func _draw_secret_memory_crystal() -> void:
	var dim := 0.38 if is_collected else 1.0
	var center := Vector2(0.0, -56.0 + (sin(_time * 2.6) * 6.0 if not is_collected else 0.0))
	var pulse := 0.75 + 0.25 * sin(_time * 4.2)
	if not is_collected:
		draw_colored_polygon(PackedVector2Array([Vector2(-42, -12), Vector2(42, -12), Vector2(78, -170), Vector2(-78, -170)]), Color(0.58, 0.16, 0.92, 0.12 * pulse))
	draw_rect(Rect2(-52, -14, 104, 14), Color(0.14, 0.08, 0.24, 0.96), true)
	draw_rect(Rect2(-52, -14, 104, 14), Color(0.75, 0.32, 1.0, 0.85 * dim), false, 2.0)
	draw_line(Vector2(-36, -14), Vector2(36, -14), Color(0.35, 0.92, 1.0, 0.9 * dim), 3.0)
	draw_arc(center, 48.0, 0.0, TAU, 36, Color(0.75, 0.28, 1.0, 0.40 * dim * pulse), 2.0, true)
	draw_arc(center, 35.0, 0.0, TAU, 28, Color(0.32, 0.90, 1.0, 0.50 * dim), 1.8, true)
	for i in range(6):
		var a1 := _time * 1.1 + float(i) * TAU / 6.0
		draw_circle(center + Vector2(cos(a1), sin(a1)) * 48.0, 3.0, Color(0.92, 0.55, 1.0, 0.85 * dim))
		var a2 := -_time * 1.6 + float(i) * TAU / 6.0
		draw_circle(center + Vector2(cos(a2), sin(a2)) * 35.0, 2.2, Color(0.38, 0.95, 1.0, 0.85 * dim))
	for i in range(4):
		var ang := _time * 1.4 + float(i) * PI * 0.5
		var sp := center + Vector2(cos(ang) * 40.0, sin(ang * 2.0) * 14.0)
		var poly := PackedVector2Array([sp + Vector2(0, -12), sp + Vector2(7, -1.5), sp + Vector2(0, 11), sp + Vector2(-7, 1.5)])
		draw_colored_polygon(poly, Color(0.68, 0.24, 0.96, 0.84 * dim))
		draw_polyline(poly, Color(0.45, 0.95, 1.0, 0.85 * dim), 1.4)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -52), center + Vector2(28, -16), center + Vector2(22, 24), center + Vector2(0, 48), center + Vector2(-22, 24), center + Vector2(-28, -16)]), Color(0.55, 0.16, 0.88, 0.35 * dim * pulse))
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -42), center + Vector2(0, 38), center + Vector2(-17, 18), center + Vector2(-22, -14)]), Color(0.48, 0.16, 0.82, 0.95 * dim))
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -42), center + Vector2(22, -14), center + Vector2(17, 18), center + Vector2(0, 38)]), Color(0.78, 0.32, 1.0, 0.95 * dim))
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -24), center + Vector2(11, -4), center + Vector2(0, 20), center + Vector2(-11, -4)]), Color(0.55, 0.96, 1.0, 0.92 * dim * pulse))
	draw_circle(center + Vector2(0, -3), 5.5 * pulse, Color(1, 1, 1, 0.98 * dim))
	var tube_top := -124.0
	var tube_bot := -14.0
	var tube_h := 110.0
	var tube_w := 88.0
	draw_rect(Rect2(-tube_w * 0.5 - 5.0, tube_top, 4.0, tube_h), Color(0.16, 0.24, 0.36, 0.92), true)
	draw_rect(Rect2(tube_w * 0.5 + 1.0, tube_top, 4.0, tube_h), Color(0.16, 0.24, 0.36, 0.92), true)
	if not is_collected:
		draw_rect(Rect2(-tube_w * 0.5, tube_top, tube_w, tube_h), Color(0.22, 0.78, 1.0, 0.14), true)
		draw_rect(Rect2(-tube_w * 0.5, tube_top, tube_w, tube_h), Color(0.48, 0.92, 1.0, 0.72), false, 2.0)
		draw_line(Vector2(-30, tube_top + 8), Vector2(-30, tube_bot - 8), Color(0.85, 0.98, 1.0, 0.42), 3.5)
		var sy := lerpf(tube_top + 8.0, tube_bot - 8.0, 0.5 + 0.5 * sin(_time * 2.4))
		draw_line(Vector2(-tube_w * 0.5 + 3.0, sy), Vector2(tube_w * 0.5 - 3.0, sy), Color(0.38, 0.98, 1.0, 0.65), 1.8)
	else:
		var jagged := PackedVector2Array([Vector2(-44, tube_bot), Vector2(-44, tube_bot - 22), Vector2(-22, tube_bot - 10), Vector2(-6, tube_bot - 26), Vector2(14, tube_bot - 12), Vector2(30, tube_bot - 20), Vector2(44, tube_bot - 12), Vector2(44, tube_bot)])
		draw_colored_polygon(jagged, Color(0.22, 0.78, 1.0, 0.18))
		draw_polyline(jagged, Color(0.55, 0.95, 1.0, 0.65), 1.6)
	draw_rect(Rect2(-50, tube_top - 14, 100, 14), Color(0.12, 0.18, 0.28, 0.98), true)
	draw_rect(Rect2(-50, tube_top - 14, 100, 14), Color(0.45, 0.90, 1.0, 0.85 * dim), false, 2.0)
	if ThemeDB.fallback_font != null:
		draw_string(ThemeDB.fallback_font, Vector2(-50, tube_top - 3), Loc.t("TINH THỂ KÝ ỨC"), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 9, Color(0.65, 0.96, 1.0, 0.95 * dim))

func _draw_secret_energy_core_case() -> void:
	var pulse := 0.65 + 0.35 * sin(_time * 4.5)
	var accent := Color(1.0, 0.85, 0.22, 0.98) if not is_collected else Color(0.35, 0.75, 0.65, 0.45)
	draw_rect(Rect2(-44, -14, 88, 14), Color(0.08, 0.13, 0.22, 0.98), true)
	draw_rect(Rect2(-44, -14, 88, 14), accent, false, 2.0)
	draw_rect(Rect2(-34, -20, 68, 6), Color(0.14, 0.22, 0.34, 0.96), true)
	draw_line(Vector2(-28, -7), Vector2(28, -7), accent, 2.5)
	if not is_collected:
		draw_colored_polygon(PackedVector2Array([Vector2(-26, -20), Vector2(26, -20), Vector2(34, -84), Vector2(-34, -84)]), Color(accent.r, accent.g, accent.b, 0.15 * pulse))
		draw_circle(Vector2(0, -48), 42.0 + pulse * 5.0, Color(accent.r, accent.g, accent.b, 0.16 * pulse))
		draw_arc(Vector2(0, -48), 46.0, _time * 1.8, _time * 1.8 + PI * 1.4, 24, Color(1.0, 0.90, 0.32, 0.60 * pulse), 2.5, true)
		var ic := Vector2(0.0, -50.0 + sin(_time * 3.4) * 4.5)
		draw_arc(ic, 22.0, _time * 2.5, _time * 2.5 + TAU * 0.75, 24, Color(0.35, 0.96, 1.0, 0.92), 2.4)
		draw_arc(ic, 16.0, -_time * 3.2, -_time * 3.2 + TAU * 0.8, 20, Color(1.0, 0.88, 0.24, 0.96), 2.6)
		draw_circle(ic, 11.5 * (0.92 + 0.08 * pulse), Color(1.0, 0.82, 0.16, 0.96))
		draw_circle(ic, 7.0, Color(0.55, 0.98, 1.0, 0.98))
		draw_circle(ic, 3.5, Color.WHITE)
	var case_alpha := 0.35 if is_collected else 1.0
	var case_top := -110.0 if is_collected else -86.0
	draw_rect(Rect2(-40, -86, 4, 66), Color(0.16, 0.24, 0.36, 0.92), true)
	draw_rect(Rect2(36, -86, 4, 66), Color(0.16, 0.24, 0.36, 0.92), true)
	draw_rect(Rect2(-36, case_top, 72, 66), Color(0.28, 0.88, 1.0, 0.16 * case_alpha), true)
	draw_rect(Rect2(-36, case_top, 72, 66), Color(accent.r, accent.g, accent.b, 0.82 * case_alpha), false, 2.2)
	draw_line(Vector2(-24, case_top + 6), Vector2(-24, case_top + 60), Color(0.90, 0.99, 1.0, 0.45 * case_alpha), 3.5)
	if not is_collected:
		var sy := lerpf(case_top + 8.0, case_top + 58.0, 0.5 + 0.5 * sin(_time * 2.8))
		draw_line(Vector2(-33, sy), Vector2(33, sy), Color(1.0, 0.92, 0.35, 0.65), 1.6)
	draw_rect(Rect2(-40, case_top - 10, 80, 10), Color(0.12, 0.20, 0.32, 0.98), true)
	draw_rect(Rect2(-40, case_top - 10, 80, 10), accent, false, 2.0)
	if ThemeDB.fallback_font != null and not is_collected:
		draw_string(ThemeDB.fallback_font, Vector2(-60, case_top - 14), Loc.t("⚡ LÕI NĂNG LƯỢNG"), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 9, Color(1.0, 0.90, 0.30, 0.98 * pulse))

class ItemFlyRevealVFX extends Node2D:
	signal reveal_completed
	var target_player: Node2D = null
	var kind := "armor"
	var main_tex: Texture2D = null
	var side_tex: Texture2D = null
	var _t := 0.0
	var _dur := 1.35
	var _absorbed := false

	func configure(player: Node2D, p_kind: String, p_main: Texture2D, p_side: Texture2D) -> void:
		target_player = player
		kind = p_kind
		main_tex = p_main
		side_tex = p_side
		_dur = 1.35 if kind == "armor" else 0.95
		z_index = 50 if kind == "armor" else 48

	func _process(dt: float) -> void:
		_t += dt
		var lift_t := 0.78 if kind == "armor" else 0.55
		if _t < lift_t:
			position.y -= (74.0 if kind == "armor" else 72.0) * dt
		elif is_instance_valid(target_player):
			var goal := target_player.global_position + Vector2(0, 10 if kind == "armor" else 12)
			global_position = global_position.lerp(goal, minf(1.0, dt * (13.0 if kind == "armor" else 12.0)))
			if kind == "armor" and not _absorbed and global_position.distance_to(goal) < 26.0:
				_absorbed = true
				var vis := target_player.get_node_or_null("Visuals") as CanvasItem
				if vis:
					vis.modulate = Color(1.6, 2.0, 2.4, 1.0)
					vis.create_tween().tween_property(vis, "modulate", Color.WHITE, 0.35)
					vis.queue_redraw()
		if _t >= _dur:
			reveal_completed.emit()
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_t / _dur, 0.0, 1.0)
		var is_armor := kind == "armor"
		var cut := 0.78 if is_armor else 0.7
		var alpha := 1.0 if u < cut else (1.0 - (u - cut) / (1.0 - cut))
		var pulse := 0.85 + 0.15 * sin(_t * 28.0)
		var c := Vector2.ZERO if is_armor else Vector2(0, -24)
		var ring_r := lerpf(18.0, 78.0 if is_armor else 74.0, clampf(u * 1.4, 0.0, 1.0))
		draw_circle(c, (52.0 if is_armor else 48.0) * pulse, Color(0.28, 0.78, 1.0, 0.30 * alpha) if is_armor else Color(0.14, 0.96, 0.72, 0.25 * alpha))
		draw_circle(c, (28.0 if is_armor else 24.0) * pulse, Color(1.0, 0.94, 0.58, 0.55 * alpha) if is_armor else Color(0.75, 1.0, 0.90, 0.45 * alpha))
		draw_arc(c, ring_r, 0.0, TAU, 36, Color(0.52, 0.94, 1.0, 0.92 * alpha) if is_armor else Color(0.22, 0.98, 0.76, 0.85 * alpha), 3.0)
		var hx := 54.0 if is_armor else 44.0
		draw_line(c + Vector2(-hx, 0), c + Vector2(hx, 0), Color(1.0, 0.98, 0.86, 0.90 * alpha), 2.6)
		draw_line(c + Vector2(0, -56 if is_armor else -48), c + Vector2(0, 56 if is_armor else 46), Color(0.55, 0.95, 1.0, 0.90 * alpha) if is_armor else Color(0.18, 0.96, 0.72, 0.75 * alpha), 2.3)
		var font := ThemeDB.fallback_font
		if is_armor:
			if main_tex != null:
				var sz := Vector2(48.0, 56.0) * lerpf(1.08, 0.45, clampf((u - 0.58) / 0.42, 0.0, 1.0))
				draw_texture_rect(main_tex, Rect2(-sz * 0.5, sz), false, Color(0.92, 0.90, 0.86, alpha))
			if font:
				draw_string(font, Vector2(-110, -52), Loc.t("Mảnh Giáp Ngực"), HORIZONTAL_ALIGNMENT_CENTER, 220, 15, Color(1.0, 0.95, 0.65, alpha))
				draw_string(font, Vector2(-120, -35), Loc.t("(Cũ nát — chưa mặc được)"), HORIZONTAL_ALIGNMENT_CENTER, 240, 11, Color(0.75, 0.92, 1.0, alpha))
		else:
			if side_tex:
				draw_texture_rect(side_tex, Rect2(-38, -42, 28, 28), false, Color(1, 1, 1, alpha))
			if main_tex:
				draw_texture_rect(main_tex, Rect2(-16, -64, 36, 72), false, Color(1, 1, 1, alpha))
			if font:
				draw_string(font, Vector2(-130, -78), Loc.t("ĐỔI VŨ KHÍ: GẬY ➔ GƯƠM S-BEAM (+ SẠC KHÍ QI)"), HORIZONTAL_ALIGNMENT_CENTER, 260, 12, Color(0.32, 1.0, 0.80, alpha))

class NightRainSilhouetteVision extends Node2D:
	var _t := 0.0
	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()
	func _draw() -> void:
		var vp := get_viewport_rect().size
		if vp.x <= 10.0:
			vp = Vector2(1280.0, 720.0)
		var p := clampf(_t / 2.0, 0.0, 1.0)
		var alpha := clampf(p / 0.12 if p < 0.12 else ((1.0 - p) / 0.18 if p > 0.82 else 1.0), 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.04, 0.10, 0.92 * alpha), true)
		var cx := vp.x * 0.5
		var gy := vp.y * 0.72
		draw_arc(Vector2(cx, gy + 120.0), 420.0, PI * 1.15, PI * 1.85, 48, Color(0.85, 0.62, 0.15, 0.25 * alpha), 14.0)
		draw_arc(Vector2(cx, gy + 120.0), 420.0, PI * 1.15, PI * 1.85, 48, Color(1.0, 0.82, 0.28, 0.42 * alpha), 4.0)
		draw_rect(Rect2(0, gy, vp.x, vp.y - gy), Color(0.04, 0.07, 0.14, 0.96 * alpha), true)
		draw_line(Vector2(0, gy), Vector2(vp.x, gy), Color(0.32, 0.55, 0.85, 0.85 * alpha), 4.0)
		draw_line(Vector2(0, gy - 28.0), Vector2(vp.x, gy - 28.0), Color(0.22, 0.36, 0.58, 0.55 * alpha), 2.0)
		for i in range(65):
			var rx := fmod(float(i * 73 + int(_t * 280.0)), vp.x)
			var ry := fmod(float(i * 41 + int(_t * 680.0)), vp.y)
			draw_line(Vector2(rx, ry), Vector2(rx - 10, ry + 30), Color(0.55, 0.85, 1.0, 0.45 * alpha), 1.6)
		var sw := sin(_t * 14.0) * 8.0
		draw_colored_polygon([Vector2(cx - 4, gy - 84), Vector2(cx - 58, gy - 72 + sw), Vector2(cx - 48, gy - 58 + sw * 0.7), Vector2(cx - 6, gy - 74)], Color(0.75, 0.14, 0.20, 0.82 * alpha))
		var body_pts := [Vector2(cx - 20, gy), Vector2(cx - 14, gy - 86), Vector2(cx + 14, gy - 86), Vector2(cx + 22, gy)]
		draw_colored_polygon(body_pts, Color(0.03, 0.05, 0.10, alpha))
		draw_polyline(body_pts, Color(0.35, 0.85, 1.0, 0.65 * alpha), 2.0)
		draw_circle(Vector2(cx, gy - 102), 16.0, Color(0.03, 0.05, 0.10, alpha))
		draw_arc(Vector2(cx, gy - 102), 16.0, -PI * 0.8, PI * 0.5, 18, Color(0.45, 0.92, 1.0, 0.75 * alpha), 2.0)
		var pp := 0.85 + 0.15 * sin(_t * 24.0)
		var pc := Vector2(cx + 32.0, gy - 72.0)
		draw_circle(pc, 44.0 * pp, Color(0.20, 0.88, 1.0, 0.28 * alpha))
		draw_circle(pc, 22.0 * pp, Color(0.65, 0.98, 1.0, 0.55 * alpha))
		draw_line(Vector2(cx + 18, gy - 46), Vector2(cx + 44, gy - 102), Color(0.28, 0.95, 1.0, 0.95 * alpha), 8.0)
		draw_line(Vector2(cx + 18, gy - 46), Vector2(cx + 44, gy - 102), Color(0.95, 1.0, 1.0, alpha), 3.6)
		if ThemeDB.fallback_font:
			draw_string(ThemeDB.fallback_font, Vector2(0, gy + 56.0), Loc.t("⚡ KÝ ỨC CHỚP HIỆN: BÓNG NGƯỜI CẦM BÚT S-PEN TRONG MƯA ĐÊM TRÊN CẦU (+ HỒI ĐẦY 100% HP) ⚡"), HORIZONTAL_ALIGNMENT_CENTER, vp.x, 18, Color(0.65, 0.98, 1.0, 0.96 * alpha))

class ItemLandingFlashVFX extends Node2D:
	var accent_color: Color = Color(1.0, 0.85, 0.35)
	var _t := 0.0
	var _dur := 0.65
	var _particles: Array = []
	func _ready() -> void:
		z_index = 60
		top_level = true
		for i in range(14):
			var ang := randf_range(0.0, TAU)
			var spd := randf_range(50.0, 170.0)
			_particles.append({"pos": Vector2.ZERO, "vel": Vector2(cos(ang) * spd, -absf(sin(ang)) * spd * 1.3 - 35.0), "size": randf_range(2.0, 4.5), "life": randf_range(0.35, 0.65)})
	func _process(dt: float) -> void:
		_t += dt
		for p in _particles:
			p["pos"] += p["vel"] * dt
			p["vel"].y += 180.0 * dt
		if _t >= _dur:
			queue_free()
			return
		queue_redraw()
	func _draw() -> void:
		var u := clampf(_t / _dur, 0.0, 1.0)
		var fa := 1.0 - u * u
		draw_circle(Vector2.ZERO, 38.0 * fa, Color(accent_color.r, accent_color.g, accent_color.b, 0.35 * fa))
		draw_circle(Vector2.ZERO, 18.0 * fa, Color(1, 1, 1, 0.75 * fa))
		draw_arc(Vector2.ZERO, lerpf(12.0, 72.0, u), 0.0, TAU, 32, Color(accent_color.r, accent_color.g, accent_color.b, 0.85 * fa), 3.0)
		var rl := lerpf(68.0, 18.0, u)
		draw_line(Vector2(-rl, 0), Vector2(rl, 0), Color(1, 1, 1, fa), 2.5)
		draw_line(Vector2(0, -rl * 1.2), Vector2(0, rl * 0.6), Color(1, 1, 1, fa), 2.5)
		var dl := rl * 0.65
		draw_line(Vector2(-dl, -dl), Vector2(dl, dl), Color(accent_color.r, accent_color.g, accent_color.b, 0.8 * fa), 1.8)
		draw_line(Vector2(-dl, dl), Vector2(dl, -dl), Color(accent_color.r, accent_color.g, accent_color.b, 0.8 * fa), 1.8)
		for p in _particles:
			var pa := clampf(1.0 - (_t / float(p["life"])), 0.0, 1.0)
			if pa > 0.0:
				draw_circle(p["pos"], float(p["size"]) * pa, Color(1.0, 0.95, 0.75, pa))
				draw_circle(p["pos"], float(p["size"]) * 0.5 * pa, Color(1, 1, 1, pa))

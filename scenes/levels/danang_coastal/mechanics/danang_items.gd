@tool
extends Node2D
class_name DanangItems

const ART = preload("res://scenes/levels/danang_coastal/mechanics/danang_realistic_art.gd")
const SHOWCASE_SCRIPT = preload("res://scenes/levels/danang_coastal/mechanics/item_pickup_showcase.gd")
const CHEST_ARMOR_PATH := "res://assets/items/chest_armor_s4.png"
const GALAXY_S5_PATH := "res://assets/items/galaxy_s5_phone.png"
const ELECTRICAL_BOX_PATH := "res://assets/items/electrical_box_r10.png"

static var _cached_chest_armor_tex: Texture2D = null
static var _cached_galaxy_s5_tex: Texture2D = null
static var _cached_electrical_box_tex: Texture2D = null

static func _get_electrical_box_texture() -> Texture2D:
	if _cached_electrical_box_tex != null:
		return _cached_electrical_box_tex
	if ResourceLoader.exists(ELECTRICAL_BOX_PATH):
		var res := ResourceLoader.load(ELECTRICAL_BOX_PATH)
		if res is Texture2D:
			_cached_electrical_box_tex = res
			return _cached_electrical_box_tex
	var abs_path := ProjectSettings.globalize_path(ELECTRICAL_BOX_PATH)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			_cached_electrical_box_tex = ImageTexture.create_from_image(img)
	return _cached_electrical_box_tex

static func _get_galaxy_s5_texture() -> Texture2D:
	if _cached_galaxy_s5_tex != null:
		return _cached_galaxy_s5_tex
	if ResourceLoader.exists(GALAXY_S5_PATH):
		var res := ResourceLoader.load(GALAXY_S5_PATH)
		if res is Texture2D:
			_cached_galaxy_s5_tex = res
			return _cached_galaxy_s5_tex
	var abs_path := ProjectSettings.globalize_path(GALAXY_S5_PATH)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			_cached_galaxy_s5_tex = ImageTexture.create_from_image(img)
	return _cached_galaxy_s5_tex

static func _get_chest_armor_texture() -> Texture2D:
	if _cached_chest_armor_tex != null:
		return _cached_chest_armor_tex
	if ResourceLoader.exists(CHEST_ARMOR_PATH):
		var res := ResourceLoader.load(CHEST_ARMOR_PATH)
		if res is Texture2D:
			_cached_chest_armor_tex = res
			return _cached_chest_armor_tex
	var abs_path := ProjectSettings.globalize_path(CHEST_ARMOR_PATH)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			_cached_chest_armor_tex = ImageTexture.create_from_image(img)
	return _cached_chest_armor_tex

# Generic interactable chest / prop for Map 2
signal chest_armor_picked_up
signal secret_crystal_viewed

enum ItemType {
	S_BEAM_CHEST,            # Room 7: Grants S-Beam + Memory Shard S3 (slash to smash open)
	SOFT_BARRIER_GATE,       # Unused alias
	CHEST_ARMOR_ITEM,        # Room 8: Chest armor pickup on broken phone pile (triggers ambush)
	FAST_CHARGER_CHEST,      # Energy recovery / fast charger
	S7_LOCKED_CHEST,         # Room 6: Chained secret chest ("Khóa chặt. Không phải khóa thường.")
	MEMORY_SHARD_2,          # Alias / Memory Shard S3
	BOSS_MEMORY_IPHONE,      # Room 9: Main Boss 1/6 Memory (iPhone 6)
	SECRET_CRYSTAL,          # Secret: Glowing pen wielder silhouette in night rain (2s flash)
	SECRET_ENERGY_CORE,      # Secret: +1 Ultimate cell permanently
	ENERGY_BOX,              # Room 10 Segment A: Column climb practice box (refills Ultimate)
	MAINTENANCE_HEAL_STATION,# Secret: 1-time full HP recovery station
	MEMORY_SHARD_S4,         # Room 9: Shard S4 unlocked after boss
	WARDEN_CHEST             # Room 9: Rương báu của kẻ canh giữ (treo tới S7)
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
	if gm:
		match item_type:
			ItemType.S_BEAM_CHEST:
				if bool(gm.get_meta("has_s_beam", false)):
					is_collected = true
			ItemType.CHEST_ARMOR_ITEM:
				if bool(gm.get_meta("has_chest_armor_item", false)):
					is_collected = true
			ItemType.BOSS_MEMORY_IPHONE:
				if bool(gm.get_meta("boss_iphone6_memory", false)):
					is_collected = true
			ItemType.SECRET_CRYSTAL:
				if bool(gm.get_meta("secret_crystal_viewed", false)):
					is_collected = true
			ItemType.SECRET_ENERGY_CORE:
				if bool(gm.get_meta("danang_secret_energy_core", false)):
					is_collected = true
			ItemType.MAINTENANCE_HEAL_STATION:
				if bool(gm.get_meta("danang_secret_heal_used", false)) or bool(gm.get_meta("has_shard_s5", false)):
					is_collected = true
			ItemType.MEMORY_SHARD_2:
				if bool(gm.get_meta("has_shard_s3", false)):
					is_collected = true
			ItemType.MEMORY_SHARD_S4:
				if bool(gm.get_meta("has_shard_s4", false)):
					is_collected = true
			ItemType.WARDEN_CHEST:
				if bool(gm.get_meta("has_warden_chest", false)):
					is_collected = true
	if is_collected and hurtbox:
		hurtbox.set_deferred("monitorable", false)
	if start_hidden_until_revealed and not is_collected:
		visible = false
	if interact_area:
		interact_area.body_entered.connect(_on_body_entered)
		interact_area.body_exited.connect(_on_body_exited)

func reveal_from_hold() -> void:
	visible = true
	queue_redraw()
	_pop_effect(Color(1.0, 0.85, 0.35))

func reveal_drop_with_flash(start_pos: Vector2, target_ground_y: float, flash_col: Color = Color(1.0, 0.85, 0.35)) -> void:
	visible = true
	global_position = start_pos
	modulate = Color(1.8, 1.8, 2.0, 1.0)
	
	var drop_dur := 0.44
	var tw := create_tween()
	# Rơi xuống mặt đất theo đường parabol trọng lực
	tw.tween_property(self, "global_position:y", target_ground_y, drop_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Nảy lên nhẹ tạo độ nảy vật lý
	tw.tween_property(self, "global_position:y", target_ground_y - 22.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position:y", target_ground_y, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	
	# Hiệu ứng lóe sáng bùng nổ khi chạm đất
	tw.tween_callback(func():
		_play_landing_flash_vfx(flash_col)
	)

func _play_landing_flash_vfx(flash_col: Color) -> void:
	# Chớp sáng lóa vật phẩm rồi dịu dần
	var tw := create_tween()
	modulate = flash_col * 2.8
	tw.tween_property(self, "modulate", Color.WHITE, 0.5)

	# Sinh hiệu ứng tia sáng & hạt sao chớp lóa trên mặt đất
	var fx := ItemLandingFlashVFX.new()
	fx.global_position = global_position + Vector2(0, -18)
	fx.accent_color = flash_col
	var cur_scene := get_tree().current_scene
	if cur_scene != null:
		cur_scene.add_child(fx)
	elif get_parent() != null:
		get_parent().add_child(fx)

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "popup_flash", 0.04)

var _redraw_accum := 0.0

func _process(delta: float) -> void:
	_time += delta
	var shaking := _hit_shake > 0.0
	if shaking:
		_hit_shake = maxf(0.0, _hit_shake - delta * 6.0)
	if item_type == ItemType.S_BEAM_CHEST or not is_collected:
		_redraw_accum += delta
		if shaking or _redraw_accum >= 0.05:
			_redraw_accum = 0.0
			queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if not visible:
		return
	if is_collected and item_type != ItemType.S7_LOCKED_CHEST:
		return
	if body.is_in_group("player"):
		label_prompt.visible = true
		_update_prompt_text()
		if item_type == ItemType.S7_LOCKED_CHEST:
			var neos = get_tree().get_nodes_in_group("neo_companion")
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

func receive_slash(_dmg: int, _dir: Vector2, _hit_pos: Vector2) -> bool:
	if is_collected:
		return false
	if item_type == ItemType.S_BEAM_CHEST:
		if require_pirate_key:
			var gm := get_node_or_null("/root/GameManager")
			if gm == null or not bool(gm.get_meta("r07_pirate_key_given", false)):
				_hit_shake = 0.6
				if gm:
					gm.notice.emit("🔒 Cướp Biển đang giữ chìa khóa rương — nói chuyện với hắn để mở!")
				return false
		_hit_shake = 1.0
		collect()
		return true
	return false

func _update_prompt_text() -> void:
	match item_type:
		ItemType.S_BEAM_CHEST:
			var gm := get_node_or_null("/root/GameManager")
			if require_pirate_key and (gm == null or not bool(gm.get_meta("r07_pirate_key_given", false))):
				label_prompt.text = "🔒 Đang khóa — nói chuyện với Cướp Biển!"
			else:
				label_prompt.text = "[E / J] Mở Rương Gươm S-Beam"
		ItemType.CHEST_ARMOR_ITEM:
			label_prompt.text = "[E] Nhặt Mảnh Giáp Ngực dưới dòng nước xiết IP67"
		ItemType.FAST_CHARGER_CHEST:
			label_prompt.text = "[E] Mở Rương: Bộ Sạc Nhanh"
		ItemType.S7_LOCKED_CHEST:
			label_prompt.text = "Rương S-Beam (Khóa chặt bằng xích sắt)"
		ItemType.MEMORY_SHARD_2:
			label_prompt.text = "[E] Nhặt Mảnh Ghép Ký Ức S3"
		ItemType.MEMORY_SHARD_S4:
			label_prompt.text = "[E] Nhặt Mảnh Ghép Ký Ức S4"
		ItemType.WARDEN_CHEST:
			label_prompt.text = "[E] Kiểm Tra Rương Báu Của Kẻ Canh Giữ"
		ItemType.BOSS_MEMORY_IPHONE:
			label_prompt.text = "[E] Thu Nhận Ký Ức Boss Chính 1/6 — iPhone 6"
		ItemType.SECRET_CRYSTAL:
			label_prompt.text = "[E] Chạm vào Tinh Thể Ký Ức"
		ItemType.SECRET_ENERGY_CORE:
			label_prompt.text = "[E] Mở Rương: Lõi Năng Lượng Mở Rộng (+1 Ô Ultimate)"
		ItemType.ENERGY_BOX:
			label_prompt.text = "[E] Mở Hộp Năng Lượng (Bám Tường)"
		ItemType.MAINTENANCE_HEAL_STATION:
			label_prompt.text = "[E] Thu nhận Mảnh Ký Ức S5 (Galaxy S5 · Hồi đầy HP)"

func collect() -> void:
	if is_collected and item_type != ItemType.S7_LOCKED_CHEST:
		return
	var gm = get_node_or_null("/root/GameManager")
	var players = get_tree().get_nodes_in_group("player")
	var player = players[0] if players.size() > 0 else null

	match item_type:
		ItemType.S_BEAM_CHEST:
			if require_pirate_key and (gm == null or not bool(gm.get_meta("r07_pirate_key_given", false))):
				if gm:
					gm.notice.emit("🔒 Khóa chặt. Hãy nhận chìa từ NPC Cướp Biển trên boong!")
				return
			is_collected = true
			if hurtbox:
				hurtbox.set_deferred("monitorable", false)
			if player and "combat" in player and is_instance_valid(player.combat) and "unarmed_mode" in player.combat:
				player.combat.unarmed_mode = false
			if gm:
				gm.set_meta("has_s_beam", true)
				gm.set_meta("unarmed_mode", false)
				if get_parent() == null or get_parent().get_node_or_null("MemoryShard_S3") == null:
					gm.set_meta("has_shard_s3", true)
				gm.has_ultimate_core = true
				gm.max_ultimate_cells = maxi(1, gm.max_ultimate_cells)
				gm.set_meta("has_ultimate_core", true)
				gm.fill_ultimate_full()
				if gm.has_method("play_sfx"):
					gm.call("play_sfx", "secret_relic_fanfare", 0.05)
				gm.notice.emit("⚔️ NHẬN GƯƠM S-BEAM (thay gậy) & SẠC ĐẦY ULTIMATE! Sang trái qua thang đọc Bảng Hướng Dẫn!")
			var sword_showcase := SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"GƯƠM S-BEAM",
				"Vũ khí cộng hưởng quang học thay thế gậy.\nKhi đầy Ultimate, Đòn 3 sẽ phóng ra vòng cung ánh sáng sát thương cực đại!",
				Color(0.20, 0.98, 0.78),
				ART.get_sbeam_sword_texture(),
				"sword",
				2.5
			)
			sword_showcase.finished.connect(func():
				if is_inside_tree():
					_spawn_sbeam_reveal_vfx(player)
			)

		ItemType.CHEST_ARMOR_ITEM:
			is_collected = true
			if hurtbox:
				hurtbox.set_deferred("monitorable", false)
			if gm:
				gm.set_meta("has_chest_armor_item", true)
				if not bool(gm.get_meta("r08_kcd_armor_repaired", false)):
					gm.set_meta("has_chest_armor", false)
				gm.notice.emit("🛡️ Đã thu Mảnh Giáp Ngực (cũ nát — Sam chưa mặc được, cần sửa tại Trạm Đê KCD tầng 2)!")
			_pop_effect(Color(0.35, 0.9, 1.0))
			var armor_showcase := SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"MẢNH GIÁP NGỰC (CŨ NÁT)",
				"Giáp bảo hộ rơi dưới dòng nước chảy xiết IP67.\nHiện quá cũ nát nên Sam chưa thể mặc ngay — hãy mang tới Trạm Đê KCD sửa chữa!",
				Color(0.35, 0.85, 1.0),
				_get_chest_armor_texture(),
				"armor",
				1.8
			)
			if armor_showcase:
				armor_showcase.finished.connect(func():
					if is_inside_tree():
						_spawn_chest_armor_reveal_vfx(player)
						chest_armor_picked_up.emit()
				)
			else:
				chest_armor_picked_up.emit()

		ItemType.FAST_CHARGER_CHEST, ItemType.ENERGY_BOX:
			is_collected = true
			if player and player.has_method("heal"):
				player.heal(999)
			if gm:
				gm.fill_ultimate_full()
				gm.notice.emit("🔋 ĐÃ MỞ HỘP ĐIỆN NĂNG LƯỢNG: Hồi đầy HP và sạc đầy thanh Ultimate!")
			_pop_effect(Color(1.0, 0.85, 0.25))
			SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"HỘP ĐIỆN NĂNG LƯỢNG TRẠM CẦU",
				"Hồi phục toàn bộ HP và sạc đầy ngay thanh năng lượng Ultimate!",
				Color(1.0, 0.86, 0.28),
				_get_electrical_box_texture(),
				"energy",
				2.2
			)

		ItemType.S7_LOCKED_CHEST:
			if gm:
				gm.notice.emit("🔒 Khóa chặt. Không phải khóa thường.")

		ItemType.MEMORY_SHARD_2:
			is_collected = true
			if gm:
				gm.set_meta("has_shard_s3", true)
				gm.set_meta("danang_memory_shard_2", true)
				gm.notice.emit("🔮 ĐÃ THU NHẬN MẢNH GHÉP KÝ ỨC S3! Làm bài test của mảnh tại Trạm Lưu trên boong!")
			_pop_effect(Color(0.85, 0.35, 1.0))
			SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"MẢNH KÝ ỨC S3",
				"Mảnh dữ liệu Dự án 'S' kết nối từ Hà Nội tới con tàu đắm Đà Nẵng.",
				Color(0.28, 0.96, 0.86),
				ART.get_memory_shard_s3_texture(),
				"shard",
				2.3
			)

		ItemType.MEMORY_SHARD_S4:
			is_collected = true
			if player and player.has_method("heal"):
				player.heal(999)
			if gm:
				gm.set_meta("has_shard_s4", true)
				gm.fill_ultimate_full()
				gm.notice.emit("🔮 ĐÃ THU NHẬN MẢNH GHÉP KÝ ỨC S4 (+ HỒI ĐẦY HP & ULTIMATE)! Giải mã bài test S4 tại Trạm Lưu!")
			_pop_effect(Color(0.35, 0.85, 1.0))
			SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"MẢNH GHÉP KÝ ỨC S4",
				"Mảnh dữ liệu thế hệ Galaxy S4 thu hồi sau khi vượt qua Boss iPhone 6.\nĐã hồi đầy 100% HP & thanh Ultimate cho Sam — hãy tới Điểm Lưu cạnh bên giải mã câu hỏi!",
				Color(0.35, 0.88, 1.0),
				ART.get_memory_shard_s4_texture(),
				"shard",
				2.8
			)

		ItemType.WARDEN_CHEST:
			is_collected = true
			if gm:
				gm.set_meta("has_warden_chest", true)
				gm.notice.emit("🗝️ “Chìa khóa vẫn nằm trong tay kẻ canh giữ, khi hắn gục ngã, hãy trở lại… thứ bên trong vẫn đang chờ ngươi.” (Đã cất Rương vào hành trang Sam tới S7)")
			_pop_effect(Color(1.0, 0.78, 0.25))
			SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"RƯƠNG BÁU CỦA KẺ CANH GIỮ (ĐANG KHÓA)",
				"“Chìa khóa vẫn nằm trong tay kẻ canh giữ, khi hắn gục ngã, hãy trở lại… thứ bên trong vẫn đang chờ ngươi.”\n(Vật phẩm đã lưu vào hành trang của Sam — treo tới S7 khi Neo nổ sẽ mở rương cứu Neo)",
				Color(1.0, 0.82, 0.28),
				ART.get_warden_chest_texture(),
				"warden_chest",
				3.5
			)

		ItemType.MAINTENANCE_HEAL_STATION:
			is_collected = true
			if player and player.has_method("heal"):
				player.heal(999)
			if gm:
				gm.set_meta("has_shard_s5", true)
				gm.set_meta("danang_secret_s5_collected", true)
				gm.set_meta("danang_secret_heal_used", true)
				gm.notice.emit("📱 ĐÃ THU THẬP MẢNH KÝ ỨC S5 (Samsung Galaxy S5 · IP67): Hồi đầy 100% HP cho Sam!")
			_pop_effect(Color(0.25, 0.95, 1.0))
			SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"MẢNH KÝ ỨC S5 · GALAXY S5 (IP67)",
				"Huyền thoại kháng nước & bụi IP67 thời kỳ đầu... Hồi phục toàn bộ HP cho Sam và mở khóa mảnh ký ức công nghệ ngầm!",
				Color(0.25, 0.92, 1.0),
				_get_galaxy_s5_texture(),
				"shard",
				3.2
			)

		ItemType.BOSS_MEMORY_IPHONE:
			is_collected = true
			if player and player.has_method("heal"):
				player.heal(999)
			if gm:
				gm.set_meta("boss_iphone6_memory", true)
				gm.fill_ultimate_full()
				gm.notice.emit("📱 ĐÃ THU NHẬN KÝ ỨC IPHONE 6 (Boss chính 1/6 tính True Ending)! Đã hồi đầy HP/Ultimate!")
			_pop_effect(Color(1.0, 0.95, 0.8))
			SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"KÝ ỨC BOSS 1/6 — IPHONE 6",
				"Ký ức Boss CHÍNH 1/6 (tính True Ending, phát lại ở S26).\nĐã hồi phục 100% Máu và đầy năng lượng Tuyệt Kỹ!",
				Color(0.95, 0.88, 0.45),
				ART.get_boss_iphone6_texture(),
				"iphone",
				2.8
			)

		ItemType.SECRET_CRYSTAL:
			is_collected = true
			if player and player.has_method("heal"):
				player.heal(999)
			_play_secret_crystal_cutscene(player)

		ItemType.SECRET_ENERGY_CORE:
			is_collected = true
			if gm:
				var already_got_core := bool(gm.get_meta("danang_secret_energy_core", false))
				gm.set_meta("danang_secret_energy_core", true)
				gm.has_ultimate_core = true
				gm.set_meta("has_ultimate_core", true)
				if not already_got_core:
					gm.max_ultimate_cells = maxi(2, int(gm.max_ultimate_cells) + 1)
				else:
					gm.max_ultimate_cells = maxi(2, int(gm.max_ultimate_cells))
				gm.fill_ultimate_full()
				if gm.has_method("play_sfx"):
					gm.call("play_sfx", "secret_relic_fanfare", 0.04)
				gm.notice.emit("✨ ĐÃ NHẬN LÕI NĂNG LƯỢNG MỞ RỘNG (+1 Ô ULTIMATE)! Tổng 2/2 Ô Ultimate đã được bơm đầy — có thể dùng liên tiếp 2 lần!")
			_pop_effect(Color(1.0, 0.85, 0.2))
			SHOWCASE_SCRIPT.show_pickup(
				get_tree(),
				"LÕI NĂNG LƯỢNG MỞ RỘNG (+1 Ô ULTIMATE)",
				"Tăng vĩnh viễn +1 Ô Năng Lượng Ultimate (Tổng cộng: 2 Ô Ultimate)!\nCả 2 Ô Ultimate đã được bơm đầy ngay lập tức — về sau đánh quái hút đầy 2 ô có thể tung Tuyệt Kỹ liên tục 2 lần!",
				Color(1.0, 0.86, 0.25),
				null,
				"core",
				2.8
			)

	if is_collected and label_prompt:
		label_prompt.visible = false
	queue_redraw()

func _spawn_chest_armor_reveal_vfx(target_player: Node2D) -> void:
	var reveal := ChestArmorRevealVFX.new()
	reveal.global_position = global_position + Vector2(0, -24)
	reveal.target_player = target_player
	reveal.armor_texture = _get_chest_armor_texture()
	get_parent().add_child(reveal)

func _spawn_sbeam_reveal_vfx(target_player: Node2D) -> void:
	var reveal := SBeamSwordRevealVFX.new()
	reveal.global_position = global_position + Vector2(0, -18)
	reveal.target_player = target_player
	get_parent().add_child(reveal)
	reveal.reveal_completed.connect(func():
		if not is_inside_tree() or not is_instance_valid(target_player):
			return
		var parent_room := get_parent()
		if parent_room == null:
			return
		# Only auto-open if there is no separate MemoryShard_S3 (legacy full-map fallback)
		if parent_room.get_node_or_null("MemoryShard_S3") != null:
			return
		var board := parent_room.get_node_or_null("SBeamTutorialBoard")
		if board and board.has_method("open_tutorial_board") and not bool(board.get("_has_auto_shown")):
			board.set("_has_auto_shown", true)
			board.set("_player_inside", target_player)
			board.call("open_tutorial_board")
	)

func _pop_effect(col: Color) -> void:
	if label_prompt:
		label_prompt.visible = false
	var tw = create_tween()
	tw.tween_property($Visual, "modulate", col * 2.0, 0.1)
	tw.tween_property($Visual, "scale", Vector2(1.4, 1.4), 0.12)
	tw.parallel().tween_property($Visual, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func(): $Visual.visible = false)

func _play_secret_crystal_cutscene(target_player: Node2D = null) -> void:
	secret_crystal_viewed.emit()
	var gm = get_node_or_null("/root/GameManager")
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
	var vision := NightRainSilhouetteVision.new()
	layer.add_child(vision)
	get_tree().root.add_child(layer)
	var tw = layer.create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(func():
		if is_instance_valid(target_player) and target_player.has_method("heal"):
			target_player.call("heal", 999)
		layer.queue_free()
	)

func _draw() -> void:
	if item_type == ItemType.S_BEAM_CHEST:
		_draw_institute_weapon_crate(false)
		return
	if item_type == ItemType.S7_LOCKED_CHEST:
		_draw_institute_weapon_crate(true)
		return
	if item_type == ItemType.SECRET_CRYSTAL:
		_draw_secret_memory_crystal()
		return
	if item_type == ItemType.SECRET_ENERGY_CORE:
		_draw_secret_energy_core_case()
		return
	if is_collected:
		return
	match item_type:
		ItemType.MEMORY_SHARD_2:
			var stex: Texture2D = ART.get_memory_shard_s3_texture()
			var pulse := 0.75 + 0.25 * sin(_time * 4.0)
			draw_circle(Vector2(0, -20), 22.0, Color(0.18, 0.96, 0.78, 0.25 * pulse))
			draw_circle(Vector2(0, -20), 14.0, Color(1.0, 1.0, 1.0, 0.35 * pulse))
			if stex:
				draw_texture_rect(stex, Rect2(Vector2(-11, -39), Vector2(22, 38)), false)

		ItemType.MEMORY_SHARD_S4:
			var s4tex: Texture2D = ART.get_memory_shard_s4_texture()
			var pulse := 0.78 + 0.22 * sin(_time * 4.5)
			var bob_y := sin(_time * 3.2) * 4.0
			draw_circle(Vector2(0, -28 + bob_y), 30.0, Color(0.25, 0.82, 1.0, 0.28 * pulse))
			draw_circle(Vector2(0, -28 + bob_y), 19.0, Color(1.0, 0.95, 1.0, 0.38 * pulse))
			draw_arc(Vector2(0, -28 + bob_y), 26.0, 0.0, TAU, 28, Color(0.45, 0.92, 1.0, 0.75 * pulse), 2.0)
			if s4tex:
				# Tỷ lệ dọc thực tế của Galaxy S4 rõ nét
				draw_texture_rect(s4tex, Rect2(Vector2(-15, -54 + bob_y), Vector2(30, 52)), false)
			var font := ThemeDB.fallback_font
			if font:
				draw_string(font, Vector2(-42, -60 + bob_y), "MẢNH S4", HORIZONTAL_ALIGNMENT_CENTER, 84, 9, Color(0.55, 0.95, 1.0, 0.95 * pulse))

		ItemType.WARDEN_CHEST:
			_draw_warden_chest()
		ItemType.MAINTENANCE_HEAL_STATION:
			var s5_tex := _get_galaxy_s5_texture()
			var pulse := 0.78 + 0.22 * sin(_time * 4.5)
			var bob_y := sin(_time * 3.2) * 4.0
			draw_circle(Vector2(0, -28 + bob_y), 32.0, Color(0.20, 0.85, 1.0, 0.26 * pulse))
			draw_circle(Vector2(0, -28 + bob_y), 20.0, Color(1.0, 1.0, 1.0, 0.38 * pulse))
			draw_arc(Vector2(0, -28 + bob_y), 28.0, 0.0, TAU, 32, Color(0.40, 0.95, 1.0, 0.85 * pulse), 2.2)
			if s5_tex:
				# Tỷ lệ dọc thực tế của Galaxy S5 (IP67)
				draw_texture_rect(s5_tex, Rect2(Vector2(-16, -56 + bob_y), Vector2(32, 56)), false)
			else:
				draw_rect(Rect2(-14, -50 + bob_y, 28, 48), Color(0.10, 0.18, 0.28), true)
				draw_rect(Rect2(-14, -50 + bob_y, 28, 48), Color(0.35, 0.95, 1.0), false, 2.0)
			var font := ThemeDB.fallback_font
			if font:
				draw_string(font, Vector2(-48, -62 + bob_y), "MẢNH S5 (IP67)", HORIZONTAL_ALIGNMENT_CENTER, 96, 9, Color(0.45, 0.98, 1.0, 0.95 * pulse))
		ItemType.CHEST_ARMOR_ITEM:
			# 1. Ụ đá ven biển vững chãi nâng Giáp Ngực nổi hẳn lên trên mặt nước
			var rock_pts := PackedVector2Array([
				Vector2(-28.0, 4.0),
				Vector2(-30.0, -4.0),
				Vector2(-22.0, -12.0),
				Vector2(-10.0, -15.0),
				Vector2(10.0, -15.0),
				Vector2(22.0, -12.0),
				Vector2(30.0, -4.0),
				Vector2(28.0, 4.0)
			])
			draw_colored_polygon(rock_pts, Color(0.24, 0.28, 0.35, 0.98))
			draw_polyline(rock_pts, Color(0.42, 0.48, 0.58, 0.95), 1.8)
			# Vệt rêu phong ẩm ướt & khe nứt đá
			draw_line(Vector2(-18.0, -12.0), Vector2(18.0, -12.0), Color(0.28, 0.48, 0.32, 0.90), 2.2)
			draw_line(Vector2(-6.0, -14.0), Vector2(-12.0, -4.0), Color(0.12, 0.15, 0.20, 0.95), 1.6)
			draw_line(Vector2(8.0, -13.0), Vector2(14.0, -3.0), Color(0.12, 0.15, 0.20, 0.95), 1.6)

			# 2. Hào quang phát sáng liên tục (continuous luminous beacon)
			var base_pulse := 0.72 + 0.28 * sin(_time * 3.8)
			var bob_y := sin(_time * 2.5) * 3.0
			var armor_center := Vector2(0.0, -36.0 + bob_y)

			# Vòng hào quang xanh lam thở đều đặn
			draw_circle(armor_center, 28.0, Color(0.20, 0.82, 1.0, 0.22 * base_pulse))
			draw_circle(armor_center, 18.0, Color(0.70, 0.95, 1.0, 0.30 * base_pulse))
			draw_arc(armor_center, 24.0, 0.0, TAU, 28, Color(0.45, 0.92, 1.0, 0.65 * base_pulse), 1.8)

			# Các tia sáng quay chậm lan tỏa liên tục
			var ray_rot := _time * 0.8
			for ri in range(4):
				var ang := ray_rot + float(ri) * (PI * 0.5)
				var rdir := Vector2(cos(ang), sin(ang))
				draw_line(armor_center, armor_center + rdir * (22.0 + 6.0 * base_pulse), Color(0.55, 0.96, 1.0, 0.45 * base_pulse), 1.5)

			# Hạt bụi sáng lơ lửng bốc lên
			for pi in range(3):
				var p_phase := fmod(_time * 1.5 + float(pi) * 1.2, 2.0)
				var p_pos := armor_center + Vector2(sin(_time * 2.0 + float(pi) * 2.1) * 14.0, 10.0 - p_phase * 18.0)
				var p_alpha := (1.0 - (p_phase / 2.0)) * base_pulse
				draw_circle(p_pos, 1.8, Color(1.0, 1.0, 0.75, p_alpha))

			# 3. Chu kỳ lóe sáng bùng nổ định kỳ mỗi 5s
			var cycle := fmod(_time, 5.0)
			var flash_t := 0.0
			if cycle < 0.9:
				flash_t = sin((cycle / 0.9) * PI)
			if flash_t > 0.01:
				var flare_r := 20.0 + flash_t * 36.0
				draw_circle(armor_center, flare_r, Color(0.35, 0.90, 1.0, 0.35 * flash_t))
				draw_circle(armor_center, 14.0 + flash_t * 12.0, Color(1.0, 1.0, 1.0, 0.75 * flash_t))
				draw_arc(armor_center, flare_r, 0, TAU, 32, Color(0.60, 0.98, 1.0, 0.85 * flash_t), 2.4)
				var ray_len := 38.0 * flash_t
				draw_line(armor_center - Vector2(0, ray_len), armor_center + Vector2(0, ray_len), Color(1.0, 1.0, 1.0, 0.95 * flash_t), 2.4)
				draw_line(armor_center - Vector2(ray_len, 0), armor_center + Vector2(ray_len, 0), Color(1.0, 1.0, 1.0, 0.95 * flash_t), 2.4)

			# 4. Vẽ Texture Giáp Ngực đặt trên ụ đá
			var atex := _get_chest_armor_texture()
			if atex != null:
				var armor_rect := Rect2(Vector2(-20, -56 + bob_y), Vector2(40, 48))
				draw_texture_rect(atex, armor_rect, false)
				if flash_t > 0.01:
					draw_texture_rect(atex, armor_rect, false, Color(1.4, 1.4, 1.4, 0.65 * flash_t))
			else:
				draw_colored_polygon([Vector2(-14, -48 + bob_y), Vector2(14, -48 + bob_y), Vector2(18, -30 + bob_y), Vector2(0, -22 + bob_y), Vector2(-18, -30 + bob_y)], Color(0.25, 0.55, 0.85))
				draw_rect(Rect2(-5, -42 + bob_y, 10, 12), Color(1.0, 0.85, 0.25), true)

			var font := ThemeDB.fallback_font
			if font:
				draw_string(font, Vector2(-48, -62 + bob_y), "GIÁP NGỰC", HORIZONTAL_ALIGNMENT_CENTER, 96, 9, Color(0.45, 0.96, 1.0, 0.95 * base_pulse))
		ItemType.SECRET_CRYSTAL:
			draw_circle(Vector2(0, -22), 22.0, Color(0.3, 0.8, 1.0, 0.4))
			draw_colored_polygon([Vector2(0, -40), Vector2(14, -22), Vector2(0, -4), Vector2(-14, -22)], Color(0.5, 0.95, 1.0))
		ItemType.ENERGY_BOX, ItemType.FAST_CHARGER_CHEST:
			var ebox_tex := _get_electrical_box_texture()
			var pulse := 0.78 + 0.22 * sin(_time * 4.2)
			draw_circle(Vector2(0.0, -24.0), 26.0, Color(1.0, 0.85, 0.25, 0.20 * pulse))
			if ebox_tex != null:
				draw_texture_rect(ebox_tex, Rect2(Vector2(-22.0, -46.0), Vector2(44.0, 44.0)), false)
			else:
				# Vector fallback chuẩn hình hộp điện
				draw_rect(Rect2(-15.0, -44.0, 30.0, 36.0), Color(0.95, 0.96, 0.98), true)
				draw_rect(Rect2(-15.0, -44.0, 30.0, 36.0), Color(0.05, 0.06, 0.08), false, 2.2)
				draw_colored_polygon([Vector2(0.0, -38.0), Vector2(9.0, -22.0), Vector2(-9.0, -22.0)], Color(0.98, 0.82, 0.25))
		_:
			draw_rect(Rect2(-16, -20, 32, 20), Color(0.2, 0.5, 0.8), true)
			draw_rect(Rect2(-16, -20, 32, 20), Color(0.9, 0.95, 1.0), false, 2.0)

func _draw_institute_weapon_crate(is_chained: bool = false) -> void:
	# Rương vũ khí thử nghiệm Gươm S-Beam cũ nát của Viện Nghiên Cứu (dùng chung cho cả R06 và R07)
	var dent_pts := PackedVector2Array([
		Vector2(-26, 0),
		Vector2(-28, -16),
		Vector2(-22, -26),  # Góc trái móp lõm do va đập tàu đắm
		Vector2(-8, -28),
		Vector2(2, -25),    # Vết móp giữa nắp
		Vector2(24, -27),
		Vector2(27, -12),
		Vector2(26, 0)
	])
	var crate_col := Color(0.20, 0.23, 0.27) if not is_collected else Color(0.14, 0.16, 0.19)
	var border_col := Color(0.48, 0.58, 0.68)
	var rust_col := Color(0.38, 0.22, 0.14, 0.85)

	# 1. Thân rương kim loại móp méo
	draw_colored_polygon(dent_pts, crate_col)
	draw_polyline(dent_pts + PackedVector2Array([Vector2(-26, 0)]), border_col, 2.0)

	# 2. Vệt rỉ sét & đinh tán công nghiệp
	draw_line(Vector2(-20, -20), Vector2(-8, -10), rust_col, 2.2)
	draw_line(Vector2(8, -22), Vector2(20, -8), rust_col, 2.0)
	draw_line(Vector2(-16, -6), Vector2(18, -6), Color(0.12, 0.14, 0.18), 2.2)
	for rx in [-21, 21]:
		draw_circle(Vector2(rx, -4), 1.6, Color(0.65, 0.72, 0.80))
		draw_circle(Vector2(rx, -20), 1.6, Color(0.65, 0.72, 0.80))

	# 3. Nẹp viền thép gia cố hai bên
	draw_rect(Rect2(-24, -24, 6, 24), Color(0.16, 0.19, 0.23), true)
	draw_rect(Rect2(-24, -24, 6, 24), Color(0.35, 0.45, 0.55), false, 1.2)
	draw_rect(Rect2(18, -24, 6, 24), Color(0.16, 0.19, 0.23), true)
	draw_rect(Rect2(18, -24, 6, 24), Color(0.35, 0.45, 0.55), false, 1.2)

	var font := ThemeDB.fallback_font

	if not is_collected:
		# 4. Hào quang rò rỉ từ khe nắp rương
		var pulse := 0.65 + 0.35 * sin(_time * 4.5)
		draw_line(Vector2(-22, -19), Vector2(23, -19), Color(0.25, 0.95, 1.0, 0.65 * pulse), 2.5)
		draw_circle(Vector2(0, -12), 16.0, Color(0.20, 0.90, 1.0, 0.15 * pulse))

		# Bảng tên stenciled S-BEAM nổi bật ở mặt trước báo hiệu cho người chơi
		draw_rect(Rect2(-20, -17, 40, 12), Color(0.06, 0.10, 0.15, 0.95), true)
		draw_rect(Rect2(-20, -17, 40, 12), Color(0.30, 0.90, 1.0, 0.75 * pulse), false, 1.2)
		if font:
			draw_string(font, Vector2(-19, -8), "S-BEAM", HORIZONTAL_ALIGNMENT_CENTER, 38, 8, Color(0.40, 1.0, 0.95, 0.98))
	else:
		# Nắp thép bung bật nghiêng sang trái sau khi Sam chém vỡ rương
		draw_colored_polygon([Vector2(-26, -26), Vector2(-38, -44), Vector2(4, -48), Vector2(-12, -26)], Color(0.24, 0.28, 0.33))
		draw_line(Vector2(-26, -26), Vector2(-38, -44), border_col, 2.0)
		if font:
			draw_string(font, Vector2(-19, -8), "S-BEAM", HORIZONTAL_ALIGNMENT_CENTER, 38, 8, Color(0.35, 0.50, 0.55, 0.6))

	# 5. Nếu rương bị xích ở R06: vẽ thêm xích sắt quấn chéo và ổ khóa hải tặc
	if is_chained:
		# Dây xích sắt rỉ quấn chéo qua rương S-Beam
		draw_line(Vector2(-26, -25), Vector2(25, -2), Color(0.60, 0.65, 0.72), 3.2)
		draw_line(Vector2(25, -25), Vector2(-26, -2), Color(0.60, 0.65, 0.72), 3.2)
		draw_line(Vector2(-26, -25), Vector2(25, -2), Color(0.22, 0.14, 0.08, 0.7), 1.2)
		# Ổ khóa lớn ở chính giữa đè lên xích
		draw_arc(Vector2(0, -14), 5.5, PI, TAU, 10, Color(0.80, 0.85, 0.90), 2.4)
		draw_rect(Rect2(-7, -14, 14, 12), Color(0.68, 0.50, 0.18), true)
		draw_rect(Rect2(-7, -14, 14, 12), Color(0.92, 0.78, 0.32), false, 1.4)
		draw_circle(Vector2(0, -8), 1.8, Color(0.12, 0.10, 0.08))

func _draw_warden_chest() -> void:
	var pulse := 0.75 + 0.25 * sin(_time * 4.0)
	var wtex: Texture2D = ART.get_warden_chest_texture()

	# Quầng sáng hoàng kim & phong ấn bao quanh Rương Báu Kẻ Canh Giữ
	draw_circle(Vector2(0, -26), 36.0, Color(1.0, 0.78, 0.22, 0.25 * pulse))
	draw_circle(Vector2(0, -26), 22.0, Color(1.0, 0.92, 0.55, 0.30 * pulse))
	draw_arc(Vector2(0, -26), 32.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.30, 0.70 * pulse), 2.0)

	if wtex != null:
		# Vẽ trực tiếp asset Rương Báu khóa ổ vàng đặc biệt mà người dùng cung cấp
		draw_texture_rect(wtex, Rect2(Vector2(-26, -52), Vector2(52, 52)), false)
	else:
		var body_col := Color(0.58, 0.38, 0.26)
		var gold_trim := Color(0.98, 0.78, 0.25)
		draw_rect(Rect2(-24, -44, 48, 44), body_col, true)
		draw_rect(Rect2(-24, -44, 48, 44), gold_trim, false, 3.0)

	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, Vector2(-50, -58), "🔒 RƯƠNG KẺ CANH GIỮ", HORIZONTAL_ALIGNMENT_CENTER, 100, 9, Color(1.0, 0.88, 0.35, 0.98 * pulse))

func _draw_secret_memory_crystal() -> void:
	# Tạo hình Tinh Thể Ký Ức giống hệt Map 1 (Cryo-Glass Containment Display Case & Multi-Faceted Singularity Prism)
	var dim: float = 0.38 if is_collected else 1.0
	var hover_y: float = sin(_time * 2.6) * 6.0 if not is_collected else 0.0
	var center := Vector2(0.0, -56.0 + hover_y)
	var pulse: float = 0.75 + 0.25 * sin(_time * 4.2)

	# 1. Cột ánh sáng huyền bí & Bệ máy phát cũ (Containment Pedestal on Floor y=0)
	if not is_collected:
		var beam_pts := PackedVector2Array([
			Vector2(-42.0, -12.0),
			Vector2(42.0, -12.0),
			Vector2(78.0, -170.0),
			Vector2(-78.0, -170.0)
		])
		draw_colored_polygon(beam_pts, Color(0.58, 0.16, 0.92, 0.12 * pulse))

	# Chân bệ máy phát cũ trên mặt sàn
	draw_rect(Rect2(-52.0, -14.0, 104.0, 14.0), Color(0.14, 0.08, 0.24, 0.96), true)
	draw_rect(Rect2(-52.0, -14.0, 104.0, 14.0), Color(0.75, 0.32, 1.0, 0.85 * dim), false, 2.0)
	draw_line(Vector2(-36.0, -14.0), Vector2(36.0, -14.0), Color(0.35, 0.92, 1.0, 0.9 * dim), 3.0)

	# 2. Vòng đĩa quỹ đạo Hologram xoay ngược chiều & Cổ ngữ
	var r1: float = 48.0
	var r2: float = 35.0
	draw_arc(center, r1, 0.0, TAU, 36, Color(0.75, 0.28, 1.0, 0.40 * dim * pulse), 2.0, true)
	draw_arc(center, r2, 0.0, TAU, 28, Color(0.32, 0.90, 1.0, 0.50 * dim), 1.8, true)
	for i in range(6):
		var a1: float = _time * 1.1 + float(i) * TAU / 6.0
		var p1 := center + Vector2(cos(a1), sin(a1)) * r1
		draw_circle(p1, 3.0, Color(0.92, 0.55, 1.0, 0.85 * dim))
		var a2: float = -_time * 1.6 + float(i) * TAU / 6.0
		var p2 := center + Vector2(cos(a2), sin(a2)) * r2
		draw_circle(p2, 2.2, Color(0.38, 0.95, 1.0, 0.85 * dim))

	# 3. 4 Mảnh tinh thể vệ tinh xoay quanh
	for i in range(4):
		var ang: float = _time * 1.4 + float(i) * PI * 0.5
		var shard_pos := center + Vector2(cos(ang) * 40.0, sin(ang * 2.0) * 14.0)
		var shard_poly := PackedVector2Array([
			shard_pos + Vector2(0.0, -12.0),
			shard_pos + Vector2(7.0, -1.5),
			shard_pos + Vector2(0.0, 11.0),
			shard_pos + Vector2(-7.0, 1.5)
		])
		draw_colored_polygon(shard_poly, Color(0.68, 0.24, 0.96, 0.84 * dim))
		draw_polyline(shard_poly, Color(0.45, 0.95, 1.0, 0.85 * dim), 1.4)

	# 4. Lõi Lăng Kính Tinh Thể Ký Ức đa diện ở trung tâm
	var outer_glow := PackedVector2Array([
		center + Vector2(0.0, -52.0),
		center + Vector2(28.0, -16.0),
		center + Vector2(22.0, 24.0),
		center + Vector2(0.0, 48.0),
		center + Vector2(-22.0, 24.0),
		center + Vector2(-28.0, -16.0)
	])
	draw_colored_polygon(outer_glow, Color(0.55, 0.16, 0.88, 0.35 * dim * pulse))

	var left_facet := PackedVector2Array([
		center + Vector2(0.0, -42.0),
		center + Vector2(0.0, 38.0),
		center + Vector2(-17.0, 18.0),
		center + Vector2(-22.0, -14.0)
	])
	draw_colored_polygon(left_facet, Color(0.48, 0.16, 0.82, 0.95 * dim))

	var right_facet := PackedVector2Array([
		center + Vector2(0.0, -42.0),
		center + Vector2(22.0, -14.0),
		center + Vector2(17.0, 18.0),
		center + Vector2(0.0, 38.0)
	])
	draw_colored_polygon(right_facet, Color(0.78, 0.32, 1.0, 0.95 * dim))

	var core_facet := PackedVector2Array([
		center + Vector2(0.0, -24.0),
		center + Vector2(11.0, -4.0),
		center + Vector2(0.0, 20.0),
		center + Vector2(-11.0, -4.0)
	])
	draw_colored_polygon(core_facet, Color(0.55, 0.96, 1.0, 0.92 * dim * pulse))
	draw_circle(center + Vector2(0.0, -3.0), 5.5 * pulse, Color(1.0, 1.0, 1.0, 0.98 * dim))

	# 5. Lồng kính bảo quản Cryo-Glass & Nắp Titan
	var tube_top: float = -124.0
	var tube_bot: float = -14.0
	var tube_h: float = tube_bot - tube_top
	var tube_w: float = 88.0
	draw_rect(Rect2(-tube_w * 0.5 - 5.0, tube_top, 4.0, tube_h), Color(0.16, 0.24, 0.36, 0.92), true)
	draw_rect(Rect2(tube_w * 0.5 + 1.0, tube_top, 4.0, tube_h), Color(0.16, 0.24, 0.36, 0.92), true)

	if not is_collected:
		draw_rect(Rect2(-tube_w * 0.5, tube_top, tube_w, tube_h), Color(0.22, 0.78, 1.0, 0.14), true)
		draw_rect(Rect2(-tube_w * 0.5, tube_top, tube_w, tube_h), Color(0.48, 0.92, 1.0, 0.72), false, 2.0)
		draw_line(Vector2(-30.0, tube_top + 8.0), Vector2(-30.0, tube_bot - 8.0), Color(0.85, 0.98, 1.0, 0.42), 3.5)
		var scan_y: float = lerpf(tube_top + 8.0, tube_bot - 8.0, 0.5 + 0.5 * sin(_time * 2.4))
		draw_line(Vector2(-tube_w * 0.5 + 3.0, scan_y), Vector2(tube_w * 0.5 - 3.0, scan_y), Color(0.38, 0.98, 1.0, 0.65), 1.8)
	else:
		var bot_jagged := PackedVector2Array([
			Vector2(-tube_w * 0.5, tube_bot),
			Vector2(-tube_w * 0.5, tube_bot - 22.0),
			Vector2(-22.0, tube_bot - 10.0),
			Vector2(-6.0, tube_bot - 26.0),
			Vector2(14.0, tube_bot - 12.0),
			Vector2(30.0, tube_bot - 20.0),
			Vector2(tube_w * 0.5, tube_bot - 12.0),
			Vector2(tube_w * 0.5, tube_bot)
		])
		draw_colored_polygon(bot_jagged, Color(0.22, 0.78, 1.0, 0.18))
		draw_polyline(bot_jagged, Color(0.55, 0.95, 1.0, 0.65), 1.6)

	draw_rect(Rect2(-50.0, tube_top - 14.0, 100.0, 14.0), Color(0.12, 0.18, 0.28, 0.98), true)
	draw_rect(Rect2(-50.0, tube_top - 14.0, 100.0, 14.0), Color(0.45, 0.90, 1.0, 0.85 * dim), false, 2.0)
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(-50.0, tube_top - 3.0), "TINH THỂ KÝ ỨC", HORIZONTAL_ALIGNMENT_CENTER, 100.0, 9, Color(0.65, 0.96, 1.0, 0.95 * dim))

func _draw_secret_energy_core_case() -> void:
	# Tạo hình Lõi Năng Lượng Mở Rộng giống hệt Map 1 (Tủ Kính Trưng Bày Bảo Vật + Quả Cầu Lõi Năng Lượng Vàng-Lam Xoay)
	var pulse := 0.65 + 0.35 * sin(_time * 4.5)
	var accent := Color(1.0, 0.85, 0.22, 0.98) if not is_collected else Color(0.35, 0.75, 0.65, 0.45)

	# 1. Chân bệ thép bảo vệ
	draw_rect(Rect2(-44.0, -14.0, 88.0, 14.0), Color(0.08, 0.13, 0.22, 0.98), true)
	draw_rect(Rect2(-44.0, -14.0, 88.0, 14.0), accent, false, 2.0)
	draw_rect(Rect2(-34.0, -20.0, 68.0, 6.0), Color(0.14, 0.22, 0.34, 0.96), true)
	draw_line(Vector2(-28.0, -7.0), Vector2(28.0, -7.0), accent, 2.5)

	if not is_collected:
		# Cột sáng chiếu từ bệ lên Lõi Năng Lượng
		var beam_pts := PackedVector2Array([
			Vector2(-26.0, -20.0),
			Vector2(26.0, -20.0),
			Vector2(34.0, -84.0),
			Vector2(-34.0, -84.0)
		])
		draw_colored_polygon(beam_pts, Color(accent.r, accent.g, accent.b, 0.15 * pulse))
		draw_circle(Vector2(0.0, -48.0), 42.0 + pulse * 5.0, Color(accent.r, accent.g, accent.b, 0.16 * pulse))
		draw_arc(Vector2(0.0, -48.0), 46.0, _time * 1.8, _time * 1.8 + PI * 1.4, 24, Color(1.0, 0.90, 0.32, 0.60 * pulse), 2.5, true)

		# 2. Quả Cầu Lõi Năng Lượng Mở Rộng (+1 Ô Ultimate) lơ lửng bên trong
		var hover_y: float = -50.0 + sin(_time * 3.4) * 4.5
		var item_center := Vector2(0.0, hover_y)
		draw_arc(item_center, 22.0, _time * 2.5, _time * 2.5 + TAU * 0.75, 24, Color(0.35, 0.96, 1.0, 0.92), 2.4)
		draw_arc(item_center, 16.0, -_time * 3.2, -_time * 3.2 + TAU * 0.8, 20, Color(1.0, 0.88, 0.24, 0.96), 2.6)
		draw_circle(item_center, 11.5 * (0.92 + 0.08 * pulse), Color(1.0, 0.82, 0.16, 0.96))
		draw_circle(item_center, 7.0, Color(0.55, 0.98, 1.0, 0.98))
		draw_circle(item_center, 3.5, Color(1.0, 1.0, 1.0, 1.0))

	# 3. Tủ kính cường lực & Nắp chụp Titan
	var case_lift: float = 24.0 if is_collected else 0.0
	var case_alpha: float = 0.35 if is_collected else 1.0
	var case_top: float = -86.0 - case_lift
	var case_h: float = 66.0
	var case_w: float = 72.0
	draw_rect(Rect2(-case_w * 0.5 - 4.0, -86.0, 4.0, 66.0), Color(0.16, 0.24, 0.36, 0.92), true)
	draw_rect(Rect2(case_w * 0.5, -86.0, 4.0, 66.0), Color(0.16, 0.24, 0.36, 0.92), true)
	draw_rect(Rect2(-case_w * 0.5, case_top, case_w, case_h), Color(0.28, 0.88, 1.0, 0.16 * case_alpha), true)
	draw_rect(Rect2(-case_w * 0.5, case_top, case_w, case_h), Color(accent.r, accent.g, accent.b, 0.82 * case_alpha), false, 2.2)
	draw_line(Vector2(-24.0, case_top + 6.0), Vector2(-24.0, case_top + case_h - 6.0), Color(0.90, 0.99, 1.0, 0.45 * case_alpha), 3.5)
	if not is_collected:
		var scan_y: float = lerpf(case_top + 8.0, case_top + case_h - 8.0, 0.5 + 0.5 * sin(_time * 2.8))
		draw_line(Vector2(-case_w * 0.5 + 3.0, scan_y), Vector2(case_w * 0.5 - 3.0, scan_y), Color(1.0, 0.92, 0.35, 0.65 * case_alpha), 1.6)
	draw_rect(Rect2(-40.0, case_top - 10.0, 80.0, 10.0), Color(0.12, 0.20, 0.32, 0.98), true)
	draw_rect(Rect2(-40.0, case_top - 10.0, 80.0, 10.0), accent, false, 2.0)
	var font := ThemeDB.fallback_font
	if font != null and not is_collected:
		draw_string(font, Vector2(-60.0, case_top - 14.0), "⚡ LÕI ULTIMATE (+1 Ô)", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 9, Color(1.0, 0.90, 0.30, 0.98 * pulse))

class ChestArmorRevealVFX extends Node2D:
	var target_player: Node2D = null
	var armor_texture: Texture2D = null
	var _t := 0.0
	var _dur := 1.35
	var _absorbed := false

	func _ready() -> void:
		z_index = 50

	func _process(dt: float) -> void:
		_t += dt
		if _t < 0.78:
			position.y -= 74.0 * dt
		elif is_instance_valid(target_player):
			global_position = global_position.lerp(target_player.global_position + Vector2(0, 10), minf(1.0, dt * 13.0))
			if not _absorbed and global_position.distance_to(target_player.global_position + Vector2(0, 10)) < 26.0:
				_absorbed = true
				if target_player.has_node("Visuals"):
					var vis := target_player.get_node("Visuals") as CanvasItem
					var tw := vis.create_tween()
					vis.modulate = Color(1.6, 2.0, 2.4, 1.0)
					tw.tween_property(vis, "modulate", Color.WHITE, 0.35)
				if target_player.has_method("_sync_hearts_from_points"):
					var sam_vis := target_player.get_node_or_null("Visuals") as CanvasItem
					if sam_vis:
						sam_vis.queue_redraw()
		if _t >= _dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_t / _dur, 0.0, 1.0)
		var alpha := 1.0 if u < 0.78 else (1.0 - (u - 0.78) / 0.22)
		var pulse := 0.85 + 0.15 * sin(_t * 28.0)
		var ring_r := lerpf(18.0, 78.0, clampf(u * 1.4, 0.0, 1.0))
		draw_circle(Vector2.ZERO, 52.0 * pulse, Color(0.28, 0.78, 1.0, 0.30 * alpha))
		draw_circle(Vector2.ZERO, 28.0 * pulse, Color(1.0, 0.94, 0.58, 0.55 * alpha))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(0.52, 0.94, 1.0, 0.92 * alpha), 3.2)
		draw_line(Vector2(-54, 0), Vector2(54, 0), Color(1.0, 0.98, 0.86, 0.90 * alpha), 2.8)
		draw_line(Vector2(0, -56), Vector2(0, 56), Color(0.55, 0.95, 1.0, 0.90 * alpha), 2.4)
		var scl := lerpf(1.08, 0.45, clampf((u - 0.58) / 0.42, 0.0, 1.0))
		if armor_texture != null:
			var sz := Vector2(48.0, 56.0) * scl
			# Áp tint hơi sờn cũ (chưa đánh bóng S4) cho mảnh giáp nhặt được
			draw_texture_rect(armor_texture, Rect2(-sz * 0.5, sz), false, Color(0.92, 0.90, 0.86, alpha))
		var font := ThemeDB.fallback_font
		if font:
			draw_string(font, Vector2(-110, -52), "Mảnh Giáp Ngực", HORIZONTAL_ALIGNMENT_CENTER, 220, 15, Color(1.0, 0.95, 0.65, alpha))
			draw_string(font, Vector2(-120, -35), "(Cũ nát — chưa mặc được)", HORIZONTAL_ALIGNMENT_CENTER, 240, 11, Color(0.75, 0.92, 1.0, alpha))

class SBeamSwordRevealVFX extends Node2D:
	signal reveal_completed
	const SWORD_ART = preload("res://scenes/levels/danang_coastal/mechanics/danang_realistic_art.gd")
	var target_player: Node2D = null
	var _t := 0.0
	var _dur := 0.95

	func _ready() -> void:
		z_index = 48

	func _process(dt: float) -> void:
		_t += dt
		if _t < 0.55:
			position.y -= 72.0 * dt
		elif is_instance_valid(target_player):
			global_position = global_position.lerp(target_player.global_position + Vector2(0, 12), minf(1.0, dt * 12.0))
		if _t >= _dur:
			reveal_completed.emit()
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_t / _dur, 0.0, 1.0)
		var alpha := 1.0 if u < 0.7 else (1.0 - (u - 0.7) / 0.3)
		var pulse := 0.85 + 0.15 * sin(_t * 28.0)

		# Sóng chuyển hóa vũ khí xanh ngọc rực sáng (Gậy -> Gươm S-Beam + Mảnh S3)
		var ring_r := lerpf(18.0, 74.0, clampf(u * 1.4, 0.0, 1.0))
		draw_circle(Vector2(0, -24), 48.0 * pulse, Color(0.14, 0.96, 0.72, 0.25 * alpha))
		draw_circle(Vector2(0, -24), 24.0 * pulse, Color(0.75, 1.0, 0.90, 0.45 * alpha))
		draw_arc(Vector2(0, -24), ring_r, 0.0, TAU, 36, Color(0.22, 0.98, 0.76, 0.85 * alpha), 3.0)
		draw_line(Vector2(-44, -24), Vector2(44, -24), Color(0.85, 1.0, 0.94, 0.8 * alpha), 2.5)
		draw_line(Vector2(0, -72), Vector2(0, 22), Color(0.18, 0.96, 0.72, 0.75 * alpha), 2.2)

		var sword_tex: Texture2D = SWORD_ART.get_sbeam_sword_texture()
		var shard_tex: Texture2D = SWORD_ART.get_memory_shard_s3_texture()
		if shard_tex:
			draw_texture_rect(shard_tex, Rect2(Vector2(-38, -42), Vector2(28, 28)), false, Color(1, 1, 1, alpha))
		if sword_tex:
			draw_texture_rect(sword_tex, Rect2(Vector2(-16, -64), Vector2(36, 72)), false, Color(1, 1, 1, alpha))
		var font := ThemeDB.fallback_font
		if font:
			draw_string(font, Vector2(-130, -78), "ĐỔI VŨ KHÍ: GẬY ➔ GƯƠM S-BEAM (+ SẠC ULTIMATE)", HORIZONTAL_ALIGNMENT_CENTER, 260, 12, Color(0.32, 1.0, 0.80, alpha))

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
		var alpha := 1.0
		if p < 0.12:
			alpha = p / 0.12
		elif p > 0.82:
			alpha = (1.0 - p) / 0.18
		alpha = clampf(alpha, 0.0, 1.0)

		# 1. Nền đêm mưa giông sâu thẳm trên Cầu Rồng
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.04, 0.10, 0.92 * alpha), true)

		var cx := vp.x * 0.5
		var gy := vp.y * 0.72

		# 2. Vòm sắt Cầu Rồng mờ ảo phía xa trong màn đêm mưa
		draw_arc(Vector2(cx, gy + 120.0), 420.0, PI * 1.15, PI * 1.85, 48, Color(0.85, 0.62, 0.15, 0.25 * alpha), 14.0)
		draw_arc(Vector2(cx, gy + 120.0), 420.0, PI * 1.15, PI * 1.85, 48, Color(1.0, 0.82, 0.28, 0.42 * alpha), 4.0)

		# 3. Mặt cầu & lan can dưới mưa đêm
		draw_rect(Rect2(0, gy, vp.x, vp.y - gy), Color(0.04, 0.07, 0.14, 0.96 * alpha), true)
		draw_line(Vector2(0, gy), Vector2(vp.x, gy), Color(0.32, 0.55, 0.85, 0.85 * alpha), 4.0)
		draw_line(Vector2(0, gy - 28.0), Vector2(vp.x, gy - 28.0), Color(0.22, 0.36, 0.58, 0.55 * alpha), 2.0)

		# 4. Cơn mưa đêm nặng hạt quất chéo
		for i in range(65):
			var rx := fmod(float(i * 73 + int(_t * 280.0)), vp.x)
			var ry := fmod(float(i * 41 + int(_t * 680.0)), vp.y)
			draw_line(Vector2(rx, ry), Vector2(rx - 10, ry + 30), Color(0.55, 0.85, 1.0, 0.45 * alpha), 1.6)

		# 5. Bóng người (Neo) khoác khăn choàng đứng cô độc giữa cầu trong mưa đêm
		var scarf_wave := sin(_t * 14.0) * 8.0
		draw_colored_polygon([
			Vector2(cx - 4.0, gy - 84.0),
			Vector2(cx - 58.0, gy - 72.0 + scarf_wave),
			Vector2(cx - 48.0, gy - 58.0 + scarf_wave * 0.7),
			Vector2(cx - 6.0, gy - 74.0)
		], Color(0.75, 0.14, 0.20, 0.82 * alpha))
		# Thân hình & đầu bóng người
		draw_colored_polygon([Vector2(cx - 20, gy), Vector2(cx - 14, gy - 86), Vector2(cx + 14, gy - 86), Vector2(cx + 22, gy)], Color(0.03, 0.05, 0.10, alpha))
		draw_polyline([Vector2(cx - 20, gy), Vector2(cx - 14, gy - 86), Vector2(cx + 14, gy - 86), Vector2(cx + 22, gy)], Color(0.35, 0.85, 1.0, 0.65 * alpha), 2.0)
		draw_circle(Vector2(cx, gy - 102), 16.0, Color(0.03, 0.05, 0.10, alpha))
		draw_arc(Vector2(cx, gy - 102), 16.0, -PI * 0.8, PI * 0.5, 18, Color(0.45, 0.92, 1.0, 0.75 * alpha), 2.0)

		# 6. Cây bút S-Pen phát sáng rực rỡ trong tay phải
		var pen_pulse := 0.85 + 0.15 * sin(_t * 24.0)
		var pen_center := Vector2(cx + 32.0, gy - 72.0)
		draw_circle(pen_center, 44.0 * pen_pulse, Color(0.20, 0.88, 1.0, 0.28 * alpha))
		draw_circle(pen_center, 22.0 * pen_pulse, Color(0.65, 0.98, 1.0, 0.55 * alpha))
		draw_line(Vector2(cx + 18.0, gy - 46.0), Vector2(cx + 44.0, gy - 102.0), Color(0.28, 0.95, 1.0, 0.95 * alpha), 8.0)
		draw_line(Vector2(cx + 18.0, gy - 46.0), Vector2(cx + 44.0, gy - 102.0), Color(0.95, 1.0, 1.0, 1.0 * alpha), 3.6)

		var font := ThemeDB.fallback_font
		if font:
			draw_string(font, Vector2(0, gy + 56.0), "⚡ KÝ ỨC CHỚP HIỆN: BÓNG NGƯỜI CẦM BÚT S-PEN TRONG MƯA ĐÊM TRÊN CẦU (+ HỒI ĐẦY 100% HP) ⚡", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 18, Color(0.65, 0.98, 1.0, 0.96 * alpha))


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
			_particles.append({
				"pos": Vector2.ZERO,
				"vel": Vector2(cos(ang) * spd, -absf(sin(ang)) * spd * 1.3 - 35.0),
				"size": randf_range(2.0, 4.5),
				"life": randf_range(0.35, 0.65)
			})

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
		var flash_alpha := 1.0 - pow(u, 2.0)
		var pulse := 1.0 - u

		# Vòng hào quang bùng nổ
		var r_outer := lerpf(12.0, 72.0, u)
		draw_circle(Vector2.ZERO, 38.0 * flash_alpha, Color(accent_color.r, accent_color.g, accent_color.b, 0.35 * flash_alpha))
		draw_circle(Vector2.ZERO, 18.0 * flash_alpha, Color(1.0, 1.0, 1.0, 0.75 * flash_alpha))
		draw_arc(Vector2.ZERO, r_outer, 0.0, TAU, 32, Color(accent_color.r, accent_color.g, accent_color.b, 0.85 * flash_alpha), 3.0)

		# Tia sao 8 cánh rực rỡ
		var ray_len := lerpf(68.0, 18.0, u)
		draw_line(Vector2(-ray_len, 0), Vector2(ray_len, 0), Color(1.0, 1.0, 1.0, flash_alpha), 2.5)
		draw_line(Vector2(0, -ray_len * 1.2), Vector2(0, ray_len * 0.6), Color(1.0, 1.0, 1.0, flash_alpha), 2.5)
		var d_len := ray_len * 0.65
		draw_line(Vector2(-d_len, -d_len), Vector2(d_len, d_len), Color(accent_color.r, accent_color.g, accent_color.b, 0.8 * flash_alpha), 1.8)
		draw_line(Vector2(-d_len, d_len), Vector2(d_len, -d_len), Color(accent_color.r, accent_color.g, accent_color.b, 0.8 * flash_alpha), 1.8)

		# Các hạt sao lấp lánh bắn lên
		for p in _particles:
			var p_alpha := clampf(1.0 - (_t / float(p["life"])), 0.0, 1.0)
			if p_alpha > 0.0:
				draw_circle(p["pos"], float(p["size"]) * p_alpha, Color(1.0, 0.95, 0.75, p_alpha))
				draw_circle(p["pos"], float(p["size"]) * 0.5 * p_alpha, Color(1.0, 1.0, 1.0, p_alpha))


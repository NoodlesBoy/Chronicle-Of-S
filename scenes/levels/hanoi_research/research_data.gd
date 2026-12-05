@tool
extends Area2D

const PickupShowcase = preload("res://scenes/ui/hud/item_pickup_showcase.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export var data_id := "r01_data_1"
@export_enum("research_data", "experimental_gloves", "gold_chest") var reward_type: String = "research_data"
@export_range(1, 2) var box_index := 1
@export var is_secret_bonus_chest := false
@export var is_chest := false
@export var label_text := "HỘP DỮ LIỆU NGHIÊN CỨU 1/2"
@export var gold_reward := 35
@export_multiline var dossier_title := ""
@export_multiline var dossier_content := ""
@export var data_title := ""
@export_multiline var data_lore := ""

var _collected := false
var _opening := false
var _nearby_player: Node2D = null
var _time := 0.0
var _redraw_accum := 0.0
var _lid_open_ratio := 0.0

func _is_precious_relic() -> bool:
	return reward_type == "experimental_gloves"

func _ready() -> void:
	_refresh_caption()
	_update_visual_nodes()
	queue_redraw()
	if Engine.is_editor_hint():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get_meta("collected_" + data_id, false)):
		_collected = true
		_lid_open_ratio = 1.0
		if reward_type == "experimental_gloves" and gm.has_method("unlock_experimental_gloves"):
			gm.call("unlock_experimental_gloves")
		if has_node("Visual"):
			$Visual.modulate = Color(0.55, 0.65, 0.75, 0.45)
		_refresh_caption()
		queue_redraw()
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _update_visual_nodes() -> void:
	if not has_node("Visual"):
		return
	var is_data := reward_type == "research_data"
	if has_node("Visual/TreasureSprite"):
		$Visual/TreasureSprite.visible = not is_data
	if has_node("Visual/Crystal"):
		$Visual/Crystal.visible = false
	if has_node("Visual/Core"):
		$Visual/Core.visible = false

func _get_default_title() -> String:
	if reward_type == "experimental_gloves":
		return "🥊 BẢO VẬT QUÝ GIÁ: GĂNG TAY THỬ NGHIỆM (PROTOTYPE GAUNTLETS)"
	if is_secret_bonus_chest or reward_type == "gold_chest":
		return "RƯƠNG TIẾP TẾ BÍ MẬT (THƯỞNG DOUBLE JUMP)"
	if not dossier_title.is_empty():
		return dossier_title
	if box_index == 1:
		return "HỒ SƠ THÍ NGHIỆM \"S\" · MẢNH 1/2: DỰ ÁN TẠO RA SAM"
	return "HỒ SƠ THÍ NGHIỆM \"S\" · MẢNH 2/2: BÍ MẬT CÁC MẪU THỬ NGHIỆM"

func _get_default_content() -> String:
	if reward_type == "experimental_gloves":
		return "Hiệu quả Vĩnh Viễn: Tăng +20% SÁT THƯƠNG ĐẤM và +0.3 Ô TẦM ĐẤM!\nTrang bị chuyên dụng của Viện Nghiên Cứu giúp từng cú đấm tay không của Sam vươn xa hơn, uy lực hơn và phát xung lực điện từ mạnh mẽ — trợ lực cực lớn cho trận chiến tại R05!"
	if not dossier_content.is_empty():
		return dossier_content
	if box_index == 1:
		return "Ghi chép Nghiên cứu #01 — Viện Nghiên Cứu Hà Nội:\n\"Dự án 'S' được khởi động nhằm kiến tạo một thực thể mang tấm nền ánh sáng Super AMOLED có khả năng khôi phục sắc màu cho thế giới đơn sắc. Sam (Mẫu thử S1) chính là kết tinh đầu tiên được đánh thức từ Buồng Trùng Sinh.\""
	return "Ghi chép Tuyệt mật #02 — Lưu trữ Trung tâm:\n\"Dữ liệu lõi tiết lộ: Sam KHÔNG phải là cá thể duy nhất. Sam chỉ là một trong chuỗi các Mẫu Thử Nghiệm thuộc Dự án 'S'. Những mẫu thử khác đã thức tỉnh trước Sam và đang chờ đợi ở các khu vực tiếp theo...\""

func _refresh_caption() -> void:
	if not has_node("Caption"):
		return
	$Caption.add_theme_font_size_override("font_size", 11)
	if _collected:
		$Caption.text = "✓ " + label_text
		$Caption.visible = false
	elif is_instance_valid(_nearby_player) and not _opening:
		$Caption.visible = true
		if _is_precious_relic():
			$Caption.text = Loc.t("[E / J] Mở Rương Bảo Vật")
			$Caption.modulate = Color(1.0, 0.94, 0.35, 1.0)
		elif is_secret_bonus_chest or reward_type == "gold_chest":
			$Caption.text = Loc.t("[E / J] Mở Rương Bí Mật")
			$Caption.modulate = Color(0.45, 0.98, 1.0, 1.0)
		else:
			$Caption.text = Loc.t("[E / J] Mở Hộp Dữ Liệu")
			$Caption.modulate = Color(0.45, 0.98, 1.0, 1.0)
	else:
		if Engine.is_editor_hint():
			$Caption.visible = true
			$Caption.text = label_text
			$Caption.modulate = Color(0.55, 0.96, 1.0, 0.95)
		else:
			$Caption.visible = false

func _process(dt: float) -> void:
	if _collected and not Engine.is_editor_hint():
		set_process(false)
		return
	_time += dt
	if not _collected and has_node("Visual"):
		$Visual.position.y = sin(_time * 3.2) * 3.0
	_redraw_accum += dt
	if _opening or _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()
	if Engine.is_editor_hint() or _collected or _opening:
		return
	if is_instance_valid(_nearby_player):
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("attack"):
			_start_open_sequence(_nearby_player)

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _collected or _opening or not is_instance_valid(_nearby_player):
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("attack"):
		_start_open_sequence(_nearby_player)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_F, KEY_ENTER]:
		_start_open_sequence(_nearby_player)

func _on_body_entered(body: Node2D) -> void:
	if _collected or _opening or not body.is_in_group("player"):
		return
	_nearby_player = body
	_refresh_caption()

func _on_body_exited(body: Node2D) -> void:
	if body == _nearby_player:
		_nearby_player = null
		_refresh_caption()

func _draw() -> void:
	var pulse := 0.65 + 0.35 * sin(_time * 4.5)
	var accent := Color(0.25, 0.92, 1.0, 0.92)
	if reward_type == "experimental_gloves":
		accent = Color(0.28, 1.0, 0.72, 0.96)
	elif is_secret_bonus_chest or reward_type == "gold_chest":
		accent = Color(1.0, 0.82, 0.25, 0.92)
	if _collected:
		accent = Color(0.35, 0.75, 0.65, 0.45)

	if _is_precious_relic() or is_secret_bonus_chest:
		# High-Tech Laboratory Glass Containment Display Case (Tủ Kính Trưng Bày Bảo Vật)
		# 1. Heavy Armored Base Pedestal
		draw_rect(Rect2(-44.0, 6.0, 88.0, 16.0), Color(0.08, 0.13, 0.22, 0.98), true)
		draw_rect(Rect2(-44.0, 6.0, 88.0, 16.0), accent, false, 2.0)
		draw_rect(Rect2(-34.0, 0.0, 68.0, 7.0), Color(0.14, 0.22, 0.34, 0.96), true)
		draw_line(Vector2(-28.0, 14.0), Vector2(28.0, 14.0), accent, 2.5)

		if not _collected:
			# Soft volumetric spotlight + painted shock ring inside the glass display case
			VFX_ART.draw_soft_light(self, Vector2(0.0, -32.0), Vector2(138.0, 148.0) * (0.9 + 0.1 * pulse), accent, 0.36 * pulse)
			VFX_ART.draw_optical_flare(self, Vector2(0.0, -2.0), Vector2(96.0, 26.0), 0.0, accent.lightened(0.3), 0.62 * pulse)
			VFX_ART.draw_emp_ring(self, Vector2(0.0, -28.0), 42.0 + pulse * 4.0, _time * 1.6, Color(1.0, 0.90, 0.36), 0.52 * pulse)

			# 2. The Precious Artifact Floating Inside the Glass Case!
			var hover_y: float = -30.0 + sin(_time * 3.4) * 4.5
			if reward_type == "experimental_gloves":
				# Pair of Cybernetic Power Gauntlets floating in the glass case
				for side in [-1.0, 1.0]:
					var s: float = float(side)
					var gx: float = s * 13.0
					var gy: float = hover_y + sin(_time * 3.4 + s) * 2.0
					draw_rect(Rect2(gx - 8.0, gy - 11.0, 16.0, 22.0), Color(0.12, 0.26, 0.32, 0.98), true)
					draw_rect(Rect2(gx - 8.0, gy - 11.0, 16.0, 22.0), accent, false, 2.0)
					draw_rect(Rect2(gx - 6.0, gy - 7.0, 12.0, 6.0), Color(0.38, 1.0, 0.78, 0.95), true)
					draw_circle(Vector2(gx, gy + 4.0), 3.5, Color(1.0, 0.92, 0.35, 0.95))

		# 3. Transparent Reinforced Glass Display Dome/Cabinet + Top Titanium Cap
		var case_lift: float = _lid_open_ratio * 26.0
		var case_alpha: float = 1.0 - _lid_open_ratio * 0.65
		var case_top: float = -66.0 - case_lift
		var case_h: float = 66.0
		var case_w: float = 72.0
		# Side titanium frame rods
		draw_rect(Rect2(-case_w * 0.5 - 4.0, -66.0, 4.0, 66.0), Color(0.16, 0.24, 0.36, 0.92), true)
		draw_rect(Rect2(case_w * 0.5, -66.0, 4.0, 66.0), Color(0.16, 0.24, 0.36, 0.92), true)
		# Glass walls & reflections
		draw_rect(Rect2(-case_w * 0.5, case_top, case_w, case_h), Color(0.28, 0.88, 1.0, 0.16 * case_alpha), true)
		draw_rect(Rect2(-case_w * 0.5, case_top, case_w, case_h), Color(accent.r, accent.g, accent.b, 0.82 * case_alpha), false, 2.2)
		draw_line(Vector2(-24.0, case_top + 6.0), Vector2(-24.0, case_top + case_h - 6.0), Color(0.90, 0.99, 1.0, 0.45 * case_alpha), 3.5)
		draw_line(Vector2(-16.0, case_top + 10.0), Vector2(-16.0, case_top + case_h - 10.0), Color(0.90, 0.99, 1.0, 0.20 * case_alpha), 1.8)
		if not _collected:
			var scan_y: float = lerpf(case_top + 8.0, case_top + case_h - 8.0, 0.5 + 0.5 * sin(_time * 2.8))
			draw_line(Vector2(-case_w * 0.5 + 3.0, scan_y), Vector2(case_w * 0.5 - 3.0, scan_y), Color(1.0, 0.92, 0.35, 0.65 * case_alpha), 1.6)
		# Top titanium canopy lid
		draw_rect(Rect2(-40.0, case_top - 10.0, 80.0, 10.0), Color(0.12, 0.20, 0.32, 0.98), true)
		draw_rect(Rect2(-40.0, case_top - 10.0, 80.0, 10.0), accent, false, 2.0)
		return

	# Special Sci-Fi Holographic Data Vault (Hộp Dữ Liệu Nghiên Cứu 1/2 & 2/2)
	var glow_pulse := 0.70 + 0.30 * sin(_time * 4.0)
	var shard_float_y := -18.0 + sin(_time * 3.2) * 5.0
	var shard_center := Vector2(0.0, shard_float_y)

	if not _collected:
		# 1. Soft vertical beacon column + multi-layered radiant auras (zero raw polygon/circle/arc)
		VFX_ART.draw_energy_beam(self, Vector2(0.0, 10.0), Vector2(0.0, -120.0), 62.0, Color(0.28, 0.92, 1.0), 0.34 * glow_pulse)
		VFX_ART.draw_soft_light(self, shard_center, Vector2(142.0, 142.0) * (0.92 + 0.08 * glow_pulse), Color(0.22, 0.90, 1.0), 0.42 * glow_pulse)
		VFX_ART.draw_optical_flare(self, shard_center, Vector2(124.0, 42.0) * (0.90 + 0.10 * glow_pulse), 0.0, Color(1.0, 0.92, 0.48), 0.56 * glow_pulse)
		VFX_ART.draw_emp_ring(self, shard_center, 36.0 + glow_pulse * 4.0, _time * 1.8, Color(0.38, 0.98, 1.0), 0.62 * glow_pulse)

		# 2. Floating sparkling energy motes rising along the beacon column
		for i in range(6):
			var seed_f := float(i) * 1.047
			var mote_phase := fmod(_time * 1.35 + float(i) * 0.28, 1.0)
			var my := lerpf(8.0, -92.0, mote_phase)
			var mx := sin(_time * 2.5 + seed_f) * (18.0 + float(i % 3) * 6.0)
			var m_alpha := sin(mote_phase * PI) * 0.88 * glow_pulse
			var m_col := Color(0.38, 0.98, 1.0) if (i % 2 == 0) else Color(1.0, 0.92, 0.44)
			VFX_ART.draw_optical_flare(self, Vector2(mx, my), Vector2(14.0, 10.0), 0.0, m_col, m_alpha)

		# 3. Spinning Hologram Orbit Energy Ribbon
		var ring_angle := _time * 2.8
		var rx := 28.0 * cos(ring_angle)
		var ry := 9.0 * sin(ring_angle)
		VFX_ART.draw_energy_beam(self, shard_center + Vector2(-rx, -ry), shard_center + Vector2(rx, ry), 7.5, Color(0.45, 1.0, 0.90), 0.72 * glow_pulse)
		VFX_ART.draw_parry_star(self, shard_center + Vector2(rx, ry), 22.0, _time * 3.0, Color(1.0, 0.95, 0.55), 0.85)
		VFX_ART.draw_parry_star(self, shard_center + Vector2(-rx, -ry), 20.0, -_time * 3.0, Color(0.40, 0.96, 1.0), 0.85)

		# 5. The Legendary Super AMOLED Data Shard (Lõi Tinh Thể Dữ Liệu Lơ Lửng)
		var outer_pts := PackedVector2Array([
			shard_center + Vector2(0.0, -22.0),
			shard_center + Vector2(16.0, 0.0),
			shard_center + Vector2(0.0, 22.0),
			shard_center + Vector2(-16.0, 0.0)
		])
		draw_colored_polygon(outer_pts, Color(0.12, 0.65, 0.95, 0.85))
		draw_polyline(outer_pts + PackedVector2Array([outer_pts[0]]), Color(0.45, 1.0, 1.0, 0.98), 2.2)

		# Inner Gold Super AMOLED Core
		var inner_pts := PackedVector2Array([
			shard_center + Vector2(0.0, -13.0),
			shard_center + Vector2(9.0, 0.0),
			shard_center + Vector2(0.0, 13.0),
			shard_center + Vector2(-9.0, 0.0)
		])
		draw_colored_polygon(inner_pts, Color(1.0, 0.88, 0.25, 0.95))
		draw_polyline(inner_pts + PackedVector2Array([inner_pts[0]]), Color(1.0, 1.0, 0.75, 1.0), 1.6)
		# Central Pure White Spark
		draw_circle(shard_center, 3.5, Color(1.0, 1.0, 1.0, 1.0))
	else:
		# Collected State: Dim pedestal with hollow energy ring
		draw_circle(shard_center, 18.0, Color(0.20, 0.55, 0.65, 0.22))
		draw_arc(shard_center, 18.0, 0.0, TAU, 20, Color(0.25, 0.65, 0.70, 0.38), 1.5)

	# 6. High-Tech Cyber Pedestal Base (Chân bệ công nghệ)
	draw_rect(Rect2(-36.0, 10.0, 72.0, 12.0), Color(0.06, 0.10, 0.18, 0.98), true)
	draw_rect(Rect2(-36.0, 10.0, 72.0, 12.0), Color(0.25, 0.85, 1.0, 0.85 if not _collected else 0.35), false, 2.0)
	draw_rect(Rect2(-26.0, 2.0, 52.0, 8.0), Color(0.12, 0.20, 0.32, 0.98), true)
	draw_rect(Rect2(-26.0, 2.0, 52.0, 8.0), Color(0.40, 0.95, 1.0, 0.90 if not _collected else 0.30), false, 1.8)
	var led_col := Color(0.35, 1.0, 0.75, 0.95) if _collected else Color(1.0, 0.85, 0.25, 0.95 * glow_pulse)
	draw_line(Vector2(-18.0, 6.0), Vector2(18.0, 6.0), led_col, 2.5)

func _start_open_sequence(player_node: Node2D) -> void:
	if _opening or _collected:
		return
	_opening = true
	_refresh_caption()
	var gm_open := get_node_or_null("/root/GameManager")
	if gm_open != null and gm_open.has_method("play_sfx"):
		if _is_precious_relic() or is_secret_bonus_chest:
			gm_open.call("play_sfx", "secret_glass_shatter", 0.03)
		gm_open.call("play_sfx", "open_chest", 0.04)

	_lid_open_ratio = 1.0
	_on_chip_absorbed_into_sam(player_node)

func _on_chip_absorbed_into_sam(player_node: Node2D) -> void:
	_collected = true
	_opening = false
	if has_node("Visual"):
		$Visual.modulate = Color(0.55, 0.65, 0.75, 0.42)
	_refresh_caption()
	queue_redraw()

	_play_collect_sound()

	if is_instance_valid(player_node):
		var receipt := preload("res://scenes/vfx/environment/pickup_receipt.gd").new()
		receipt.source_position = global_position + Vector2(0,-24)
		receipt.reward_kind = reward_type
		player_node.add_child(receipt)

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta("collected_" + data_id, true)
		if "gold" in gm:
			gm.gold += gold_reward
			if gm.has_signal("gold_changed"):
				gm.emit_signal("gold_changed", gm.gold)

		if reward_type == "experimental_gloves":
			if gm.has_method("unlock_experimental_gloves"):
				gm.call("unlock_experimental_gloves")
			if gm.has_signal("notice"):
				gm.emit_signal("notice", "🥊 ĐÃ NHẬN BẢO VẬT: GĂNG TAY THỬ NGHIỆM (+20% Sát thương Đấm & +0.3 Ô Tầm Đấm)!")
			_show_dossier_popup(0)
		elif is_secret_bonus_chest or reward_type == "gold_chest":
			if gm.has_signal("notice"):
				gm.emit_signal("notice", Loc.t("ĐÃ MỞ RƯƠNG BÍ MẬT (+%d VÀNG)!") % gold_reward)
			_show_dossier_popup(0)
		else:
			var count: int = 1
			if gm.has_method("register_research_data"):
				count = int(gm.call("register_research_data", box_index, _get_default_title(), _get_default_content()))
			else:
				count = clampi(int(gm.get_meta("hanoi_data_count", 0)) + 1, 1, 2)
				gm.set_meta("hanoi_data_count", count)
			if gm.has_signal("notice"):
				gm.emit_signal("notice", Loc.t("Đã thu dữ liệu nghiên cứu (+%d Vàng)") % gold_reward)
			_show_dossier_popup(count)

func _play_collect_sound() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if "audio_enabled" in gm and not bool(gm.get("audio_enabled")):
			return
		if gm.has_method("play_sfx"):
			if _is_precious_relic() or is_secret_bonus_chest:
				gm.call("play_sfx", "secret_relic_fanfare", 0.02)
			gm.call("play_sfx", "pickup_item", 0.04)

func _show_dossier_popup(_current_count: int = 0) -> void:
	var accent := Color(0.28, 0.95, 1.0, 1.0)
	var type_id := "research_data"
	var lines := PackedStringArray([_get_default_content()])
	if reward_type == "experimental_gloves":
		accent = Color(0.28, 1.0, 0.72, 1.0)
		type_id = "experimental_gloves"
		lines.append("CÁCH DÙNG: Bấm [J / C] tấn công để cảm nhận tầm đánh xa hơn và sát thương +20%!")
	elif is_secret_bonus_chest or reward_type == "gold_chest":
		accent = Color(1.0, 0.82, 0.25, 1.0)
		type_id = "gold_chest"
		lines = PackedStringArray([
			Loc.t("Sam đã mở Rương Tiếp Tế Bí Mật và nhận được +%d Vàng!") % gold_reward
		])
	PickupShowcase.show_pickup(
		get_tree(),
		type_id,
		_get_default_title(),
		lines,
		global_position + Vector2(0.0, -24.0),
		accent
	)


class DossierFlashTicker extends Node:
	var _layer: CanvasLayer
	var _card: PanelContainer
	var _sb: StyleBoxFlat
	var _banner: Label
	var _body_lbl: Label
	var _hint_lbl: Label
	var _full_text: String = ""
	var _base_hint: String = ""
	var _is_relic: bool = false
	var _elapsed: float = 0.0
	var _duration: float = 10.0
	var _tick_timer: float = 0.0
	var _closing: bool = false

	func setup_popup(layer: CanvasLayer, card: PanelContainer, sb: StyleBoxFlat, banner: Label, body_lbl: Label, hint_lbl: Label, full_text: String, base_hint: String, is_relic: bool) -> void:
		_layer = layer
		_card = card
		_sb = sb
		_banner = banner
		_body_lbl = body_lbl
		_hint_lbl = hint_lbl
		_full_text = full_text
		_base_hint = base_hint
		_is_relic = is_relic

	func _process(dt: float) -> void:
		if _closing or not is_instance_valid(_layer):
			return
		_elapsed += dt
		var left: float = maxf(0.0, _duration - _elapsed)

		# 1. Flashing / strobing border & header light to grab curiosity and attention!
		var flash_wave: float = 0.5 + 0.5 * sin(_elapsed * 14.0)
		if _sb != null:
			if _is_relic:
				_sb.border_color = Color(1.0, 0.82, 0.22, 1.0).lerp(Color(0.45, 1.0, 0.95, 1.0), flash_wave)
			else:
				_sb.border_color = Color(0.28, 0.94, 1.0, 1.0).lerp(Color(1.0, 0.96, 0.48, 1.0), flash_wave)
		if is_instance_valid(_banner):
			_banner.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(1.25, 1.25, 0.85, 1.0), flash_wave)

		# 2. Typewriter decoding reveal + continuous "tích... tích... tích..." sound!
		var reveal_dur: float = 3.6
		if _elapsed <= reveal_dur:
			var ratio: float = clampf(_elapsed / reveal_dur, 0.0, 1.0)
			var char_count: int = int(ceil(float(_full_text.length()) * ratio))
			if is_instance_valid(_body_lbl):
				_body_lbl.text = _full_text.substr(0, char_count) + (" █" if int(_elapsed * 12.0) % 2 == 0 else "")
		elif is_instance_valid(_body_lbl):
			_body_lbl.text = _full_text

		_tick_timer -= dt
		if _tick_timer <= 0.0:
			# Fast continuous "tích... tích... tích..." while decoding, then steady pulse ticks during reading
			_tick_timer = 0.085 if _elapsed <= reveal_dur else 0.42
			var gm := get_node_or_null("/root/GameManager")
			if gm != null and gm.has_method("play_sfx"):
				gm.call("play_sfx", "data_tick", 0.07)

		if is_instance_valid(_hint_lbl):
			_hint_lbl.text = Loc.t("%s  ·  [ Tự tắt sau %.1fs ]") % [Loc.t(_base_hint), left]

		if _elapsed >= _duration:
			_close_popup()

	func _close_popup() -> void:
		if _closing or not is_instance_valid(_layer):
			return
		_closing = true
		if is_instance_valid(_card):
			var tw := _card.create_tween()
			tw.tween_property(_card, "modulate:a", 0.0, 0.4)
			tw.tween_callback(_layer.queue_free)
		else:
			_layer.queue_free()


class FlyingDataChipEffect extends Node2D:
	signal chip_absorbed
	var start_pos := Vector2.ZERO
	var target_player: Node2D = null
	var reward_kind: String = "research_data"
	var is_gold_only := false
	var _t := 0.0
	var _duration := 0.72
	var _trail: Array[Vector2] = []

	func _ready() -> void:
		top_level = true
		z_index = 60
		global_position = start_pos
		if reward_kind == "experimental_gloves":
			_duration = 1.08

	func _process(dt: float) -> void:
		_t += dt
		var u := clampf(_t / _duration, 0.0, 1.0)
		var dest := start_pos + Vector2(0, -48)
		if is_instance_valid(target_player):
			dest = target_player.global_position + Vector2(0, -18)
		if reward_kind == "experimental_gloves" and u < 0.52:
			# Showcase phase: rise majestically above chest and radiate golden sunburst rays!
			var rise_u := u / 0.52
			global_position = start_pos.lerp(start_pos + Vector2(0, -78.0), 1.0 - pow(1.0 - rise_u, 2.5))
		else:
			var move_u := u if reward_kind != "experimental_gloves" else (u - 0.52) / 0.48
			var origin := start_pos + Vector2(0, -78.0) if reward_kind == "experimental_gloves" else start_pos
			var peak := origin.lerp(dest, 0.35) + Vector2(0, -56.0)
			var p1 := origin.lerp(peak, move_u)
			var p2 := peak.lerp(dest, move_u)
			global_position = p1.lerp(p2, move_u)
		_trail.push_front(global_position)
		if _trail.size() > 10:
			_trail.pop_back()
		queue_redraw()
		if u >= 1.0:
			chip_absorbed.emit()
			queue_free()

	func _draw() -> void:
		var is_relic := reward_kind == "experimental_gloves"
		var col := Color(0.28, 0.95, 1.0, 0.95)
		if reward_kind == "experimental_gloves":
			col = Color(0.28, 1.0, 0.76, 0.98)
		elif is_gold_only:
			col = Color(1.0, 0.85, 0.25, 0.95)

		for i in range(1, _trail.size()):
			var a := to_local(_trail[i - 1])
			var b := to_local(_trail[i])
			var alpha := (1.0 - float(i) / float(_trail.size())) * 0.85
			VFX_ART.draw_energy_beam(self, a, b, lerpf(16.0 if is_relic else 12.0, 4.0, float(i) / float(_trail.size())), col, alpha)

		if is_relic:
			# Painted Nine Sols Star-Flare & EMP Sunburst Halo for Precious Relics
			VFX_ART.draw_soft_light(self, Vector2.ZERO, Vector2(115.0, 115.0), col, 0.55)
			VFX_ART.draw_parry_star(self, Vector2.ZERO, 92.0, _t * 2.8, Color(1.0, 0.94, 0.48), 0.92)
			VFX_ART.draw_emp_ring(self, Vector2.ZERO, 32.0, -_t * 3.4, col.lightened(0.3), 0.72)
			# Draw glowing Prototype Cybernetic Gauntlet Icon
			draw_rect(Rect2(-12, -10, 24, 20), Color(0.10, 0.24, 0.36, 0.98), true)
			draw_rect(Rect2(-12, -10, 24, 20), col, false, 2.6)
			return

		# Standard Research Data Microchip body + Radiant Halo
		VFX_ART.draw_soft_light(self, Vector2.ZERO, Vector2(78.0, 78.0), col, 0.48)
		VFX_ART.draw_parry_star(self, Vector2.ZERO, 52.0, _t * 3.2, col.lightened(0.45), 0.78)
		draw_rect(Rect2(-9, -9, 18, 18), Color(0.06, 0.16, 0.28, 0.98), true)
		draw_rect(Rect2(-9, -9, 18, 18), col, false, 2.2)
		draw_rect(Rect2(-5, -5, 10, 10), Color(1.0, 0.96, 0.65, 0.98), true)


class SamAuraRingEffect extends Node2D:
	var is_precious_relic := false
	var _t := 0.0
	var _duration := 1.25

	func _ready() -> void:
		z_index = 45
		position = Vector2(0, -16)
		material = VFX_ART.additive_material()
		VFX_ART.spawn_spark_burst(self, global_position, Vector2.UP, 20 if is_precious_relic else 14, Color(1.0, 0.88, 0.36) if is_precious_relic else Color(0.38, 0.96, 1.0), 1.25 if is_precious_relic else 0.95)

	func _process(dt: float) -> void:
		_t += dt
		if _t >= _duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u := clampf(_t / _duration, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.12, 1.0, u)
		var max_r := 124.0 if is_precious_relic else 84.0
		var r1 := lerpf(16.0, max_r, 1.0 - pow(1.0 - u, 2.4))
		var r2 := lerpf(10.0, max_r * 0.70, u)
		var primary := Color(1.0, 0.90, 0.38) if is_precious_relic else Color(0.34, 0.96, 1.0)
		var secondary := Color(0.42, 1.0, 0.82) if is_precious_relic else Color(1.0, 0.92, 0.45)

		VFX_ART.draw_soft_light(self, Vector2.ZERO, Vector2(r1 * 2.4, r1 * 2.4), primary, fade * 0.42)
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, r1, u * 2.8, primary, fade * 0.92)
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, r2, -u * 3.4, secondary, fade * 0.78)
		VFX_ART.draw_parry_star(self, Vector2.ZERO, lerpf(64.0, 168.0 if is_precious_relic else 118.0, u), u * 1.1, Color(0.96, 1.0, 0.90), fade * 0.88)
		# Rising twin energy restoration ribbons flanking Sam
		var frame := mini(3, int(u * 4.0))
		VFX_ART.draw_motion_frame(self, Vector2(-26.0, lerpf(36.0, -56.0, u)), Vector2.UP, 88.0, 38.0, 2 if is_precious_relic else 1, frame, primary, fade * 0.72)
		VFX_ART.draw_motion_frame(self, Vector2(26.0, lerpf(42.0, -52.0, u)), Vector2.UP, 82.0, 36.0, 1, frame, secondary, fade * 0.65)

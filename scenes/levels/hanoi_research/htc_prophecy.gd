extends Node

const PickupShowcase = preload("res://scenes/ui/hud/item_pickup_showcase.gd")

@export var boss_path: NodePath
@export var boss_node_path: NodePath
@export var boss_id: String = "r03_htc_one_m7"
@export_multiline var prophecy_line: String = "⚠️ HTC ONE M7 [NHIỄM DỮ LIỆU MÔ PHỎNG 'S' RÒ RỈ]:\n\"Rè... rè... Ngươi tưởng mình là mẫu thử duy nhất sao?! Trong luồng dữ liệu rò rỉ của cái viện chết tiệt này... ta đã nhìn thấy kết cục rồi... KẺ CẦM CÂY BÚT PHÁT SÁNG... SẼ NGÃ XUỐNG! ...Rè...\""

var _triggered: bool = false
var _had_valid_boss: bool = false
var _last_boss_pos: Vector2 = Vector2(980.0, 170.0)

func _get_boss_node() -> Node:
	if not boss_path.is_empty():
		var n := get_node_or_null(boss_path)
		if is_instance_valid(n):
			return n
	if not boss_node_path.is_empty():
		var n2 := get_node_or_null(boss_node_path)
		if is_instance_valid(n2):
			return n2
	return null

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var gm := get_node_or_null("/root/GameManager")
	var b := _get_boss_node()
	if gm != null and gm.defeated_bosses.get(boss_id, false):
		_triggered = true
		if is_instance_valid(b):
			if b is Node2D:
				_last_boss_pos = (b as Node2D).global_position
			b.queue_free()
		# If boss was defeated previously in this session but memory core wasn't picked up yet, spawn it
		var mem_collected: bool = (("htc_memory_collected" in gm) and bool(gm.get("htc_memory_collected"))) or bool(gm.get_meta("htc_memory_collected", false))
		if not mem_collected:
			call_deferred("_spawn_memory_core_pickup", _last_boss_pos)
		return
	if is_instance_valid(b):
		_had_valid_boss = true
		if b.has_signal("defeated"):
			b.connect("defeated", _trigger_prophecy)

func _process(_dt: float) -> void:
	if _triggered or Engine.is_editor_hint() or not is_inside_tree():
		return
	if get_parent() != null and get_parent().is_queued_for_deletion():
		return
	var b := _get_boss_node()
	if is_instance_valid(b):
		_had_valid_boss = true
		if b is Node2D:
			_last_boss_pos = (b as Node2D).global_position
		if ("health" in b and int(b.get("health")) <= 0) or ("current_health" in b and int(b.get("current_health")) <= 0):
			_trigger_prophecy()
	elif _had_valid_boss:
		_trigger_prophecy()

func _trigger_prophecy() -> void:
	if _triggered:
		return
	_triggered = true
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.defeated_bosses[boss_id] = true
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "htc_prophecy", 0.02)
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "HTC One M7 gục xuống, phát nhiễu sóng dữ liệu lỗi và phun ra lời tiên tri rờn rợn...")

	_show_pre_collapse_prophecy_banner(_last_boss_pos)

func _show_pre_collapse_prophecy_banner(drop_pos: Vector2) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "popup_flash", 0.03)

	var layer := CanvasLayer.new()
	layer.layer = 91
	layer.add_to_group("gameplay_modal")

	var screen_flash := ColorRect.new()
	screen_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_flash.color = Color(1.0, 0.35, 0.45, 0.42)
	layer.add_child(screen_flash)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card.offset_left = -395.0
	card.offset_top = 54.0
	card.offset_right = 395.0
	card.offset_bottom = 212.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.03, 0.06, 0.97)
	sb.border_color = Color(1.0, 0.36, 0.42, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var header := Label.new()
	header.text = "⚡ LỜI NGUYỀN CỦA KẺ BẠI TRẬN — MINI-BOSS HTC ONE M7 ⚡"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_color_override("font_color", Color(1.0, 0.48, 0.52, 1.0))
	header.add_theme_font_size_override("font_size", 17)
	vbox.add_child(header)

	var quote := Label.new()
	quote.text = prophecy_line
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.add_theme_color_override("font_color", Color(0.96, 0.94, 0.98, 1.0))
	quote.add_theme_font_size_override("font_size", 15)
	vbox.add_child(quote)

	var sam_react := Label.new()
	sam_react.text = "(Sam khựng lại nghe câu nói nửa thách thức nửa dữ liệu lỗi · Lời nguyền tự tắt sau 8.0s hoặc bấm nút tiếp tục)"
	sam_react.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sam_react.add_theme_color_override("font_color", Color(0.62, 0.92, 1.0, 0.95))
	sam_react.add_theme_font_size_override("font_size", 13)
	vbox.add_child(sam_react)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var close_btn := Button.new()
	close_btn.text = "TIẾP TỤC"
	close_btn.custom_minimum_size = Vector2(240, 34)
	close_btn.add_theme_font_size_override("font_size", 13)
	btn_row.add_child(close_btn)
	vbox.add_child(btn_row)

	layer.add_child(card)

	# Spawn the Silver-Aluminum Memory Core pickup at HTC's defeat position with curse shield active
	var pickup := _spawn_memory_core_pickup(drop_pos)

	var ticker := ProphecyTickerNode.new()
	ticker.setup_banner(layer, card, sb, header, quote, sam_react, prophecy_line, 8.0, pickup)
	close_btn.pressed.connect(ticker.dismiss)
	layer.add_child(ticker)
	get_tree().root.add_child(layer)

	var fl_tw := screen_flash.create_tween()
	fl_tw.tween_property(screen_flash, "modulate:a", 0.0, 0.42).from(1.0)
	fl_tw.tween_callback(screen_flash.queue_free)

	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.2).from(0.0)


class ProphecyTickerNode extends Node:
	var _layer: CanvasLayer
	var _card: PanelContainer
	var _sb: StyleBoxFlat
	var _header: Label
	var _quote: Label
	var _footer: Label
	var _full_text: String = ""
	var _duration: float = 8.0
	var _elapsed: float = 0.0
	var _tick_timer: float = 0.0
	var _closing: bool = false
	var _pickup: Node2D = null

	func setup_banner(layer: CanvasLayer, card: PanelContainer, sb: StyleBoxFlat, header: Label, quote: Label, footer: Label, full_text: String, duration: float, pickup: Node2D = null) -> void:
		_layer = layer
		_card = card
		_sb = sb
		_header = header
		_quote = quote
		_footer = footer
		_full_text = full_text
		_duration = duration
		_pickup = pickup

	func _unhandled_input(event: InputEvent) -> void:
		if _closing:
			return
		if _elapsed > 1.0 and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("attack")):
			dismiss()

	func dismiss() -> void:
		if _closing:
			return
		_closing = true
		if is_instance_valid(_pickup) and _pickup.has_method("on_prophecy_banner_closed"):
			_pickup.call("on_prophecy_banner_closed")
		if is_instance_valid(_card):
			var tw := _card.create_tween()
			tw.tween_property(_card, "modulate:a", 0.0, 0.35)
			tw.tween_callback(_layer.queue_free)
		else:
			_layer.queue_free()

	func _process(dt: float) -> void:
		if _closing or not is_instance_valid(_layer):
			return
		_elapsed += dt
		var left: float = maxf(0.0, _duration - _elapsed)
		var flash_w: float = 0.5 + 0.5 * sin(_elapsed * 15.0)
		if _sb != null:
			_sb.border_color = Color(1.0, 0.32, 0.42, 1.0).lerp(Color(0.38, 0.96, 1.0, 1.0), flash_w)
		if is_instance_valid(_header):
			_header.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(1.25, 0.92, 0.55, 1.0), flash_w)
		var reveal_dur: float = 3.8
		if _elapsed <= reveal_dur and is_instance_valid(_quote):
			var c_cnt: int = int(ceil(float(_full_text.length()) * clampf(_elapsed / reveal_dur, 0.0, 1.0)))
			_quote.text = _full_text.substr(0, c_cnt) + (" █" if int(_elapsed * 12.0) % 2 == 0 else "")
		elif is_instance_valid(_quote):
			_quote.text = _full_text
		_tick_timer -= dt
		if _tick_timer <= 0.0:
			_tick_timer = 0.085 if _elapsed <= reveal_dur else 0.42
			var gm := get_node_or_null("/root/GameManager")
			if gm != null and gm.has_method("play_sfx"):
				gm.call("play_sfx", "data_tick", 0.08)
		if is_instance_valid(_footer):
			_footer.text = "(Lời nguyền tự tắt sau %.1fs · Bấm [E / SPACE] để bỏ qua và đếm ngược tiêu tán)" % left
		if _elapsed >= _duration:
			dismiss()

func _spawn_memory_core_pickup(world_pos: Vector2) -> HTCMemoryCorePickup:
	var host: Node = get_parent() if get_parent() != null else get_tree().current_scene
	if host == null:
		return null
	var pickup := HTCMemoryCorePickup.new()
	pickup.global_position = world_pos + Vector2(0.0, -24.0)
	host.add_child(pickup)
	return pickup


class HTCMemoryCorePickup extends Node2D:
	var _t: float = 0.0
	var _absorbing: bool = false
	var _absorb_t: float = 0.0
	var _start_absorb_pos: Vector2 = Vector2.ZERO
	var _target_player: Node2D = null
	var _trail: Array[Vector2] = []
	var _caption: Label = null

	var curse_active: bool = true
	var curse_dissipating: bool = false
	var curse_timer: float = 3.0
	var _warn_cd: float = 0.0

	func on_prophecy_banner_closed() -> void:
		curse_dissipating = true
		curse_timer = 3.0
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_signal("notice"):
			gm.emit_signal("notice", "⚠️ LỜI NGUYỀN HTC ĐANG TAN BIẾN... Đợi sau 3 giây để thu nhận Lõi Ký Ức!")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "terminal_activate", 0.03)

	func _ready() -> void:
		top_level = true
		z_index = 58
		_caption = Label.new()
		_caption.text = "🔒 LỜI NGUYỀN ĐANG KHÓA LÕI KÝ ỨC HTC ONE M7!\n[ Đang phát lời nguyền... Chưa thể nhặt ]"
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.position = Vector2(-220.0, -82.0)
		_caption.size = Vector2(440.0, 52.0)
		_caption.add_theme_color_override("font_color", Color(1.0, 0.42, 0.48, 1.0))
		_caption.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.12, 0.98))
		_caption.add_theme_constant_override("outline_size", 4)
		_caption.add_theme_font_size_override("font_size", 13)
		add_child(_caption)

	func _process(dt: float) -> void:
		_t += dt
		if _warn_cd > 0.0:
			_warn_cd = maxf(0.0, _warn_cd - dt)

		var player := get_tree().get_first_node_in_group("player") as Node2D

		# 3-second curse countdown logic
		if curse_active:
			if curse_dissipating:
				curse_timer = maxf(0.0, curse_timer - dt)
				if is_instance_valid(_caption):
					_caption.text = "⚠️ LỜI NGUYỀN ĐANG TIÊU TÁN (còn %.1fs)...\n[ Mảnh Lõi Bạc Nhôm Unibody · Chưa thể nhặt ]" % curse_timer
					_caption.add_theme_color_override("font_color", Color(1.0, 0.52, 0.45, 1.0))
				if curse_timer <= 0.0:
					curse_active = false
					curse_dissipating = false
					if is_instance_valid(_caption):
						_caption.text = "💿 KÝ ỨC BOSS: HTC ONE M7\n[ Mảnh Lõi Bạc Nhôm Unibody · Chạm hoặc bấm E/J để thu nhận ]"
						_caption.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0, 0.98))
					var gm_c := get_node_or_null("/root/GameManager")
					if gm_c != null:
						if gm_c.has_signal("notice"):
							gm_c.emit_signal("notice", "✨ LỜI NGUYỀN HTC ĐÃ TIÊU TÁN HOÀN TOÀN! Sam có thể thu nhận Lõi Ký Ức!")
						if gm_c.has_method("play_sfx"):
							gm_c.call("play_sfx", "secret_glass_shatter", 0.03)
							gm_c.call("play_sfx", "secret_relic_fanfare", 0.02)
			else:
				if is_instance_valid(_caption):
					_caption.text = "🔒 LỜI NGUYỀN ĐANG KHÓA LÕI KÝ ỨC HTC ONE M7!\n[ Đang phát lời nguyền... Chưa thể nhặt ]"

			# Warn player if attempting to pick up early
			if is_instance_valid(player):
				var dist: float = player.global_position.distance_to(global_position)
				if dist < 65.0 or (dist < 120.0 and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("attack"))):
					if _warn_cd <= 0.0:
						_warn_cd = 1.0
						var gm_w := get_node_or_null("/root/GameManager")
						if gm_w != null and gm_w.has_signal("notice"):
							if curse_dissipating:
								gm_w.emit_signal("notice", "⚡ Lời nguyền HTC chưa tiêu tán hết (còn %.1f giây)! Chưa thể nhặt!" % curse_timer)
							else:
								gm_w.emit_signal("notice", "🔒 Lời nguyền HTC đang bao phủ lõi! Hãy lắng nghe lời nguyền trước!")
			queue_redraw()
			return

		if not _absorbing:
			if is_instance_valid(player):
				var dist: float = player.global_position.distance_to(global_position)
				if dist < 58.0 or (dist < 110.0 and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("attack"))):
					_begin_absorb(player)
			queue_redraw()
			return

		# Flying arc into Sam's chest (unified visual language with the 2 Research Data chips!)
		_absorb_t += dt
		var dur: float = 0.95
		var u: float = clampf(_absorb_t / dur, 0.0, 1.0)
		var dest: Vector2 = _start_absorb_pos + Vector2(0.0, -40.0)
		if is_instance_valid(_target_player):
			dest = _target_player.global_position + Vector2(0.0, -18.0)
		var peak: Vector2 = _start_absorb_pos.lerp(dest, 0.35) + Vector2(0.0, -76.0)
		var p1: Vector2 = _start_absorb_pos.lerp(peak, u)
		var p2: Vector2 = peak.lerp(dest, u)
		global_position = p1.lerp(p2, u)
		_trail.push_front(global_position)
		if _trail.size() > 10:
			_trail.pop_back()
		queue_redraw()
		if u >= 1.0:
			_on_absorbed_into_sam()
			queue_free()

	func _begin_absorb(player: Node2D) -> void:
		_absorbing = true
		_absorb_t = 0.0
		_start_absorb_pos = global_position
		_target_player = player
		if is_instance_valid(_caption):
			_caption.visible = false
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "open_chest", 0.03)

	func _on_absorbed_into_sam() -> void:
		var gm := get_node_or_null("/root/GameManager")
		if is_instance_valid(_target_player):
			# 1. Full HP Restore!
			if _target_player.has_method("heal"):
				_target_player.call("heal", 999)
			# Spawn Silver-Cyan Boss Memory Aura Ring around Sam
			var aura := SilverMemoryAuraEffect.new()
			_target_player.add_child(aura)

		if gm != null:
			gm.set_meta("htc_memory_collected", true)
			if "htc_memory_collected" in gm:
				gm.set("htc_memory_collected", true)
			# 2. Full Ultimate Energy & Full Qi Restore!
			if gm.has_method("register_htc_memory"):
				gm.call("register_htc_memory")
			if gm.has_method("fill_ultimate_full"):
				gm.call("fill_ultimate_full")
			if gm.has_method("add_qi"):
				gm.call("add_qi", 5.0)
			if gm.has_method("play_sfx"):
				gm.call("play_sfx", "heal_complete", 0.02)
			if gm.has_signal("notice"):
				gm.emit_signal("notice", "💿 ĐÃ NHẶT KÝ ỨC BOSS (HTC ONE M7): HỒI ĐẦY 100% HP & NẠP ĐẦY NĂNG LƯỢNG ULTIMATE!")

		# 3. Showcase item pickup at center before opening the HTC One M7 Flashback Modal!
		var tree := get_tree()
		PickupShowcase.show_pickup(
			tree,
			"htc_memory",
			"💿 ĐÃ NHẶT LÕI KÝ ỨC: HTC ONE M7",
			PackedStringArray([
				"Mảnh vỏ Nhôm Nguyên Khối (Unibody) của HTC One M7 đã được Sam thu nhận!",
				"Hồi phục 100% HP, nạp đầy Khí Qi & Năng lượng Ultimate. Đang giải mã dòng hồi tưởng..."
			]),
			_start_absorb_pos,
			Color(0.65, 0.92, 1.0, 1.0),
			null,
			func():
				if tree != null and tree.root != null:
					HTCMemoryFlashbackModal.show_modal(tree.root)
		)

	func _draw() -> void:
		var hover_y: float = sin(_t * 3.8) * 5.0 if not _absorbing else 0.0
		var center := Vector2(0.0, hover_y)
		var pulse: float = 0.72 + 0.28 * sin(_t * 5.2)
		var silver_bright := Color(0.88, 0.93, 0.98, 0.98)
		var silver_mid := Color(0.64, 0.72, 0.80, 0.96)
		var cyan_glow := Color(0.35, 0.92, 1.0, 0.78 * pulse)

		for i in range(_trail.size()):
			var local_pt := to_local(_trail[i])
			var ratio: float = 1.0 - float(i) / float(_trail.size())
			draw_circle(local_pt, 10.0 * ratio, Color(0.78, 0.92, 1.0, 0.48 * ratio))

		# Outer silver-cyan halo & rotating memory rings
		draw_circle(center, 30.0 + pulse * 4.0, Color(0.65, 0.88, 1.0, 0.22 * pulse))
		draw_arc(center, 26.0, _t * 2.0, _t * 2.0 + PI * 1.35, 24, cyan_glow, 2.2, true)
		draw_arc(center, 22.0, -_t * 1.6, -_t * 1.6 + PI * 1.2, 24, silver_bright, 1.8, true)

		# If curse is still active (or dissipating over 3 seconds)
		if curse_active:
			var c_ratio := clampf(curse_timer / 3.0, 0.0, 1.0) if curse_dissipating else 1.0
			var curse_col := Color(1.0, 0.25, 0.38, 0.85 * c_ratio)
			var curse_pulse := 0.75 + 0.25 * sin(_t * 14.0)
			# Pulsing dark crimson barrier ring
			draw_arc(center, 34.0 + curse_pulse * 4.0, 0.0, TAU, 32, curse_col, 3.2, true)
			draw_circle(center, 34.0, Color(0.8, 0.05, 0.15, 0.22 * c_ratio))
			# Crackling curse lightning spikes
			for i in range(8):
				var ang: float = _t * 5.0 + i * (TAU / 8.0)
				var ray_len: float = 38.0 + sin(_t * 22.0 + i * 2.1) * 8.0
				var p := center + Vector2(cos(ang), sin(ang)) * ray_len
				draw_line(center, p, Color(1.0, 0.45, 0.55, 0.75 * c_ratio), 2.0)

		# Unibody Brushed Silver-Aluminum Core Body (HTC One M7 signature silhouette)
		var body_rect := Rect2(center.x - 13.0, center.y - 18.0, 26.0, 36.0)
		draw_rect(body_rect, silver_mid, true)
		draw_rect(Rect2(center.x - 11.0, center.y - 14.0, 22.0, 28.0), Color(0.14, 0.20, 0.28, 0.95), true)
		draw_rect(body_rect, silver_bright, false, 2.4)
		# Top & Bottom BoomSound Dual Speaker micro-grilles
		for gx in [-7.0, -3.5, 0.0, 3.5, 7.0]:
			draw_circle(center + Vector2(gx, -16.0), 1.0, Color(0.12, 0.16, 0.22, 0.95))
			draw_circle(center + Vector2(gx, 16.0), 1.0, Color(0.12, 0.16, 0.22, 0.95))
		# Glowing memory data crystal inside aluminum core
		draw_circle(center, 6.5, cyan_glow)
		draw_circle(center, 3.2, Color(1.0, 1.0, 1.0, 0.98))


class SilverMemoryAuraEffect extends Node2D:
	var _t: float = 0.0
	var _dur: float = 1.25

	func _ready() -> void:
		z_index = 48
		position = Vector2(0.0, -18.0)

	func _process(dt: float) -> void:
		_t += dt
		if _t >= _dur:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var u: float = clampf(_t / _dur, 0.0, 1.0)
		var fade: float = 1.0 - u
		var r1: float = lerpf(16.0, 112.0, 1.0 - pow(1.0 - u, 2.3))
		var r2: float = lerpf(10.0, 74.0, u)
		draw_circle(Vector2.ZERO, r2 * 0.85, Color(0.78, 0.92, 1.0, fade * 0.25))
		draw_arc(Vector2.ZERO, r1, 0.0, TAU, 40, Color(0.88, 0.94, 1.0, fade * 0.95), 4.8 * fade + 1.2, true)
		draw_arc(Vector2.ZERO, r2, 0.0, TAU, 36, Color(0.32, 0.95, 1.0, fade * 0.90), 3.4 * fade + 1.0, true)


class HTCMemoryFlashbackModal extends CanvasLayer:
	var _elapsed: float = 0.0
	var _duration: float = 10.0
	var _tick_timer: float = 0.0
	var _closing: bool = false
	var _card: PanelContainer
	var _sb: StyleBoxFlat
	var _title_lbl: Label
	var _story_lbl: Label
	var _reward_lbl: Label
	var _full_story: String = ""

	static func show_modal(parent_node: Node) -> void:
		if parent_node == null:
			return
		var existing := parent_node.get_node_or_null("HTCMemoryFlashbackModal")
		if is_instance_valid(existing):
			existing.queue_free()
		var modal := HTCMemoryFlashbackModal.new()
		modal.name = "HTCMemoryFlashbackModal"
		parent_node.add_child(modal)

	func _ready() -> void:
		layer = 96
		add_to_group("gameplay_modal")
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "popup_flash", 0.03)

		var screen_flash := ColorRect.new()
		screen_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		screen_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen_flash.color = Color(0.65, 0.95, 1.0, 0.48)
		add_child(screen_flash)
		var fl_tw := screen_flash.create_tween()
		fl_tw.tween_property(screen_flash, "modulate:a", 0.0, 0.45).from(1.0)
		fl_tw.tween_callback(screen_flash.queue_free)

		_card = PanelContainer.new()
		_card.set_anchors_preset(Control.PRESET_CENTER)
		_card.offset_left = -410.0
		_card.offset_top = -255.0
		_card.offset_right = 410.0
		_card.offset_bottom = 255.0

		_sb = StyleBoxFlat.new()
		_sb.bg_color = Color(0.04, 0.07, 0.13, 0.97)
		_sb.border_color = Color(0.82, 0.90, 0.98, 0.98)
		_sb.set_border_width_all(3)
		_sb.set_corner_radius_all(10)
		_sb.content_margin_left = 24.0
		_sb.content_margin_right = 24.0
		_sb.content_margin_top = 18.0
		_sb.content_margin_bottom = 18.0
		_card.add_theme_stylebox_override("panel", _sb)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 10)
		_card.add_child(vbox)

		var badge := Label.new()
		badge.text = "💿 KÝ ỨC BOSS PHỤ (1/1 MAP 1) — TÍNH VÀO 100% HOÀN THÀNH & ĐIỀU KIỆN PHỤ HAPPY ENDING"
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_color_override("font_color", Color(0.62, 0.95, 1.0, 1.0))
		badge.add_theme_font_size_override("font_size", 13)
		vbox.add_child(badge)

		_title_lbl = Label.new()
		_title_lbl.text = "✨ HỒI TƯỞNG: THỜI HOÀNG KIM ĐÃ MẤT CỦA HTC ONE M7 ✨"
		_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.48, 1.0))
		_title_lbl.add_theme_font_size_override("font_size", 20)
		vbox.add_child(_title_lbl)

		_full_story = "Dòng ký ức từ mảnh vỏ nhôm nguyên khối lạnh lẽo ùa vào tâm trí Sam...\n\nTừng có một thời, HTC One M7 đứng trên đỉnh cao rực rỡ nhất của thế giới công nghệ: lớp vỏ Nhôm Nguyên Khối (Unibody) được chế tác hoàn mỹ đến từng đường cắt kim cương, cặp loa kép BoomSound hướng thẳng về phía trước vang vọng đầy kiêu hãnh. Cả thế giới từng ngước nhìn và ca ngợi nó là chiếc điện thoại đẹp nhất thời đại.\n\nThế rồi thời gian trôi qua, ánh hào quang tắt dần. Nó bị đưa vào Phòng Thiết Bị Đối Thủ của Viện Nghiên Cứu — bị giam cầm và lãng quên trong bóng tối suốt nhiều năm ròng. Khoảnh khắc nó điên cuồng lao vào tấn công Sam không phải vì bản chất tà ác... mà chỉ vì nỗi tuyệt vọng của một huyền thoại sợ bị xóa sổ: nó muốn được công nhận, muốn có người nhớ tới tên mình thêm một lần cuối."
		_story_lbl = Label.new()
		_story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_story_lbl.add_theme_color_override("font_color", Color(0.88, 0.93, 0.98, 0.98))
		_story_lbl.add_theme_font_size_override("font_size", 15)
		_story_lbl.text = _full_story
		vbox.add_child(_story_lbl)

		# Second Seeding Layer: Glitch Frame of the Swordsman with the Glowing Stylus falling!
		var glitch_title := Label.new()
		glitch_title.text = "⚠️ [CHỚP HÌNH DỮ LIỆU RÒ RỈ CUỐI KÝ ỨC — MẢNH GHÉP ĐẦU TIÊN CHUỖI KÝ ỨC S26]:"
		glitch_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35, 1.0))
		glitch_title.add_theme_font_size_override("font_size", 14)
		vbox.add_child(glitch_title)

		var vision_holder := Control.new()
		vision_holder.custom_minimum_size = Vector2(740.0, 125.0)
		var vision_canvas := SwordsmanStylusGlitchCanvas.new()
		vision_canvas.position = Vector2(370.0, 62.0)
		vision_holder.add_child(vision_canvas)
		vbox.add_child(vision_holder)

		_reward_lbl = Label.new()
		_reward_lbl.text = "💚 PHẦN THƯỞNG: Đã Hồi Đầy 100% HP & Đầy Ultimate! (Xem lại trong [Tab] · Tự tắt sau 10.0s)"
		_reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_reward_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.72, 0.98))
		_reward_lbl.add_theme_font_size_override("font_size", 13)
		vbox.add_child(_reward_lbl)

		add_child(_card)

	func _process(dt: float) -> void:
		if _closing:
			return
		_elapsed += dt
		var left: float = maxf(0.0, _duration - _elapsed)
		var flash_w: float = 0.5 + 0.5 * sin(_elapsed * 14.0)
		if _sb != null:
			_sb.border_color = Color(0.42, 0.96, 1.0, 1.0).lerp(Color(1.0, 0.92, 0.42, 1.0), flash_w)
		if is_instance_valid(_title_lbl):
			_title_lbl.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(1.2, 1.2, 0.82, 1.0), flash_w)
		var reveal_dur: float = 4.2
		if _elapsed <= reveal_dur and is_instance_valid(_story_lbl):
			var c_cnt: int = int(ceil(float(_full_story.length()) * clampf(_elapsed / reveal_dur, 0.0, 1.0)))
			_story_lbl.text = _full_story.substr(0, c_cnt) + (" █" if int(_elapsed * 12.0) % 2 == 0 else "")
		elif is_instance_valid(_story_lbl):
			_story_lbl.text = _full_story
		_tick_timer -= dt
		if _tick_timer <= 0.0:
			_tick_timer = 0.085 if _elapsed <= reveal_dur else 0.42
			var gm := get_node_or_null("/root/GameManager")
			if gm != null and gm.has_method("play_sfx"):
				gm.call("play_sfx", "data_tick", 0.07)
		if is_instance_valid(_reward_lbl):
			_reward_lbl.text = "💚 Đã Hồi Đầy 100%% HP & Đầy Ultimate! (Xem lại trong [Tab] · Bấm [E/Space] đóng sớm · Tự tắt sau %.1fs)" % left
		if _elapsed >= _duration:
			_closing = true
			if is_instance_valid(_card):
				var tw := _card.create_tween()
				tw.tween_property(_card, "modulate:a", 0.0, 0.4)
				tw.tween_callback(queue_free)
			else:
				queue_free()

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_E, KEY_J, KEY_SPACE, KEY_ENTER, KEY_ESCAPE, KEY_TAB]:
				get_viewport().set_input_as_handled()
				queue_free()


class SwordsmanStylusGlitchCanvas extends Node2D:
	var _t: float = 0.0

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var w: float = 730.0
		var h: float = 118.0
		var rect := Rect2(-w * 0.5, -h * 0.5, w, h)
		draw_rect(rect, Color(0.02, 0.04, 0.09, 0.98), true)

		# Glitch scanlines
		var pulse: float = 0.65 + 0.35 * sin(_t * 14.0)
		for i in range(-4, 5):
			var sy: float = float(i) * 12.0 + fmod(_t * 40.0, 12.0) - 6.0
			draw_line(Vector2(-w * 0.48, sy), Vector2(w * 0.48, sy), Color(0.25, 0.85, 1.0, 0.10), 1.0)

		# Left illustration: The Swordsman kneeling/falling while gripping the Glowing S-Pen Spear/Stylus
		var sx: float = -195.0
		var sy_base: float = 34.0
		# Ground data grid & red glitch cracks
		draw_line(Vector2(sx - 95.0, sy_base), Vector2(sx + 95.0, sy_base), Color(1.0, 0.32, 0.42, 0.75), 2.2)
		# Glowing Stylus (Cây Bút Phát Sáng) planted diagonally, radiating cyan-gold light
		var pen_tip := Vector2(sx + 28.0, sy_base)
		var pen_top := Vector2(sx + 58.0, sy_base - 82.0)
		draw_line(pen_tip, pen_top, Color(0.32, 0.96, 1.0, 0.38 * pulse), 10.0, true)
		draw_line(pen_tip, pen_top, Color(1.0, 0.96, 0.55, 0.98), 3.6, true)
		draw_circle(pen_tip, 7.0 * pulse, Color(0.38, 0.98, 1.0, 0.92))
		# Fallen Swordsman silhouette (kneeling, head bowed, tattered cape, holding the glowing stylus)
		draw_circle(Vector2(sx - 4.0, sy_base - 46.0), 9.5, Color(0.82, 0.90, 0.98, 0.95)) # Head
		# Tattered crimson-cyan cloak
		var cloak := PackedVector2Array([
			Vector2(sx - 10.0, sy_base - 36.0),
			Vector2(sx - 58.0, sy_base - 8.0),
			Vector2(sx - 34.0, sy_base),
			Vector2(sx + 4.0, sy_base - 14.0)
		])
		draw_colored_polygon(cloak, Color(0.78, 0.22, 0.32, 0.85))
		# Torso & arm reaching for the glowing stylus
		draw_line(Vector2(sx - 4.0, sy_base - 36.0), Vector2(sx + 2.0, sy_base - 12.0), Color(0.88, 0.94, 1.0, 0.96), 5.0)
		draw_line(Vector2(sx + 2.0, sy_base - 12.0), Vector2(sx - 16.0, sy_base), Color(0.75, 0.84, 0.96, 0.95), 4.2)
		draw_line(Vector2(sx - 2.0, sy_base - 28.0), Vector2(sx + 38.0, sy_base - 32.0), Color(0.92, 0.96, 1.0, 0.95), 3.5)

		# Right explanation text inside the glitch frame
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(-65.0, -26.0), "[DỮ LIỆU MÔ PHỎNG THÍ NGHIỆM 'S' BỊ RÒ RỈ TRONG HỆ THỐNG VIỆN]", HORIZONTAL_ALIGNMENT_LEFT, 410.0, 13, Color(1.0, 0.48, 0.52, 0.98))
		draw_string(font, Vector2(-65.0, -4.0), "• Khung hình chớp lên bóng một kiếm sĩ cầm CÂY BÚT PHÁT SÁNG ngã xuống.", HORIZONTAL_ALIGNMENT_LEFT, 410.0, 13, Color(0.94, 0.98, 1.0, 0.98))
		draw_string(font, Vector2(-65.0, 16.0), "• HTC One M7 đã bị nhiễm mảnh dữ liệu rò rỉ này trong thời gian bị giam.", HORIZONTAL_ALIGNMENT_LEFT, 410.0, 13, Color(0.72, 0.92, 1.0, 0.95))
		draw_string(font, Vector2(-65.0, 36.0), "• Đây chính là mảnh ghép đầu tiên mở ra chuỗi ký ức S26 về sau...", HORIZONTAL_ALIGNMENT_LEFT, 410.0, 13, Color(1.0, 0.90, 0.42, 0.95))

		draw_rect(rect, Color(0.38, 0.92, 1.0, 0.85), false, 2.0)

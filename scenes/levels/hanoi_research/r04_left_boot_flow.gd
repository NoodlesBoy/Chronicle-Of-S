@tool
extends Node2D

const TEX_LEFT_BOOT: Texture2D = preload("res://assets/items/left_boot.png")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const PLASMA_BARRIER_SHADER: Shader = preload("res://scenes/vfx/map1_ultra/shaders/plasma_barrier_shield.gdshader")
const LEFT_BOOT_IMG_RES := "res://assets/items/left_boot.png"
const LEFT_BOOT_IMG_PATH := "C:/Users/Trainer R1/.gemini/antigravity/brain/f882820a-dd12-4a86-ba3e-b33a4b46d619/.user_uploaded/media_1794120632111_87edf828.png"

static func get_left_boot_texture() -> Texture2D:
	return TEX_LEFT_BOOT

var _time: float = 0.0
var _kcc_talked: bool = false
var _boot_collected: bool = false
var _gate_open_ratio: float = 0.0
var _case_open_ratio: float = 0.0
var _nearby_player: Node2D = null
var _gate_body: StaticBody2D = null
var _gate_col: CollisionShape2D = null
var _pickup_area: Area2D = null
var _lock_notice_cd: float = 0.0
var _barrier_fx: ColorRect = null
var _barrier_mat: ShaderMaterial = null

const PICKUP_POS := Vector2(3755.0, -900.0)
const GATE_X: float = 4185.0
const GATE_TOP_Y: float = -1645.0
const GATE_BOT_Y: float = -900.0

func _ready() -> void:
	z_index = 5
	if not Engine.is_editor_hint():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null:
			_kcc_talked = bool(gm.get_meta("r04_kcc_unlocked_left_boot", false))
			_boot_collected = bool(gm.get_meta("r04_has_left_boot", false)) or (gm.has_method("has_skill") and bool(gm.call("has_skill", "double_jump")))
			if _boot_collected:
				_kcc_talked = true
				_gate_open_ratio = 1.0
				_case_open_ratio = 1.0
		_setup_physics_nodes()
	queue_redraw()

func _setup_physics_nodes() -> void:
	# 1. Energy Barrier Gate at x = 4185 blocking access to the Double Jump Quiz until Left Boot is picked up
	_gate_body = StaticBody2D.new()
	_gate_body.name = "R04_LeftBootBarrierBody"
	var gate_h: float = GATE_BOT_Y - GATE_TOP_Y
	_gate_body.position = Vector2(GATE_X, (GATE_TOP_Y + GATE_BOT_Y) * 0.5)
	_gate_col = CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(34.0, gate_h)
	_gate_col.shape = rect_shape
	_gate_col.disabled = _boot_collected
	_gate_body.add_child(_gate_col)
	add_child(_gate_body)

	# 1b. Multi-octave Plasma Barrier Shader overlay for the R04 Inspection Gate
	_barrier_fx = ColorRect.new()
	_barrier_fx.name = "BootGateBarrierFX"
	_barrier_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barrier_fx.position = Vector2(GATE_X - 24.0, GATE_TOP_Y)
	_barrier_fx.size = Vector2(48.0, gate_h)
	_barrier_fx.z_index = 1
	_barrier_mat = ShaderMaterial.new()
	_barrier_mat.shader = PLASMA_BARRIER_SHADER
	_barrier_mat.set_shader_parameter("noise_tex", VFX_ART.noise_multi())
	_barrier_mat.set_shader_parameter("shield_color", Color(1.0, 0.44, 0.16, 1.0))
	_barrier_mat.set_shader_parameter("core_color", Color(1.0, 0.90, 0.50, 1.0))
	_barrier_mat.set_shader_parameter("damage_ratio", 0.25)
	_barrier_mat.set_shader_parameter("gain", 0.94)
	_barrier_fx.material = _barrier_mat
	_barrier_fx.visible = _gate_open_ratio < 0.99
	add_child(_barrier_fx)

	# 2. Pickup Area2D at PICKUP_POS (4045, -900)
	_pickup_area = Area2D.new()
	_pickup_area.name = "R04_LeftBootPickupArea"
	_pickup_area.collision_layer = 0
	_pickup_area.collision_mask = 2
	_pickup_area.monitoring = true
	_pickup_area.position = PICKUP_POS + Vector2(0.0, -48.0)
	var pick_col := CollisionShape2D.new()
	var pick_shape := RectangleShape2D.new()
	pick_shape.size = Vector2(115.0, 110.0)
	pick_col.shape = pick_shape
	_pickup_area.add_child(pick_col)
	_pickup_area.body_entered.connect(_on_pickup_body_entered)
	_pickup_area.body_exited.connect(_on_pickup_body_exited)
	add_child(_pickup_area)

func _on_pickup_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_nearby_player = body
	if _boot_collected:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get_meta("r04_kcc_unlocked_left_boot", false)):
		_kcc_talked = true
	if _kcc_talked:
		_collect_left_boot(body)
	else:
		if gm != null and gm.has_signal("notice"):
			gm.emit_signal("notice", "🔒 TỦ KÍNH CHIẾC GIÀY TRÁI ĐANG KHÓA! Hãy trò chuyện với KCC (Kiến Cũn Cỡn) ngay bên trái trước!")

func _on_pickup_body_exited(body: Node2D) -> void:
	if body == _nearby_player:
		_nearby_player = null

func _process(dt: float) -> void:
	_time += dt
	if _lock_notice_cd > 0.0:
		_lock_notice_cd = maxf(0.0, _lock_notice_cd - dt)
	if not Engine.is_editor_hint():
		# Khoảng cách dự phòng: không phụ thuộc layer va chạm của Area2D
		var pl := get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(pl) and not _boot_collected:
			var d: Vector2 = pl.global_position - PICKUP_POS
			var near: bool = absf(d.x) < 75.0 and d.y > -170.0 and d.y < 50.0
			if near:
				_nearby_player = pl
				var gm_n := get_node_or_null("/root/GameManager")
				if gm_n != null and bool(gm_n.get_meta("r04_kcc_unlocked_left_boot", false)):
					_kcc_talked = true
					_collect_left_boot(pl)
				elif _lock_notice_cd <= 0.0 and gm_n != null and gm_n.has_signal("notice"):
					_lock_notice_cd = 3.0
					gm_n.emit_signal("notice", "🔒 TỦ KÍNH CHIẾC GIÀY TRÁI ĐANG KHÓA! Hãy trò chuyện với KCC (Kiên Cún Con) ngay bên trái trước!")
			elif _nearby_player == pl:
				_nearby_player = null
	if not Engine.is_editor_hint():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null:
			var unlocked_now: bool = bool(gm.get_meta("r04_kcc_unlocked_left_boot", false))
			if unlocked_now and not _kcc_talked:
				_kcc_talked = true
				if gm.has_method("play_sfx"):
					gm.call("play_sfx", "terminal_activate", 0.04)
				if is_instance_valid(_nearby_player) and not _boot_collected:
					_collect_left_boot(_nearby_player)
			if not _boot_collected and gm.has_method("has_skill") and bool(gm.call("has_skill", "double_jump")):
				_boot_collected = true
				if is_instance_valid(_gate_col):
					_gate_col.set_deferred("disabled", true)
		if _boot_collected:
			_gate_open_ratio = move_toward(_gate_open_ratio, 1.0, dt * 2.2)
			_case_open_ratio = move_toward(_case_open_ratio, 1.0, dt * 2.8)
		elif _kcc_talked:
			_case_open_ratio = move_toward(_case_open_ratio, 0.35, dt * 1.8)
		if is_instance_valid(_nearby_player) and not _boot_collected and _kcc_talked:
			if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("attack"):
				_collect_left_boot(_nearby_player)
		if is_instance_valid(_barrier_fx) and _barrier_mat != null:
			var cur_bot_fx: float = lerpf(GATE_BOT_Y, GATE_TOP_Y + 24.0, _gate_open_ratio)
			var gh_fx: float = maxf(0.0, cur_bot_fx - GATE_TOP_Y)
			_barrier_fx.visible = _gate_open_ratio < 0.99 and gh_fx > 4.0
			_barrier_fx.size = Vector2(48.0, gh_fx)
			if _kcc_talked:
				_barrier_mat.set_shader_parameter("shield_color", Color(0.22, 0.88, 1.0, 1.0))
				_barrier_mat.set_shader_parameter("core_color", Color(0.75, 1.0, 1.0, 1.0))
				_barrier_mat.set_shader_parameter("damage_ratio", 0.05)
			else:
				_barrier_mat.set_shader_parameter("shield_color", Color(1.0, 0.44, 0.16, 1.0))
				_barrier_mat.set_shader_parameter("core_color", Color(1.0, 0.90, 0.50, 1.0))
				_barrier_mat.set_shader_parameter("damage_ratio", 0.25)
			_barrier_mat.set_shader_parameter("gain", (1.0 - _gate_open_ratio * 0.85) * 0.94)
	queue_redraw()

func _collect_left_boot(player_node: Node2D) -> void:
	if _boot_collected:
		return
	_boot_collected = true
	if is_instance_valid(_gate_col):
		_gate_col.set_deferred("disabled", true)

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta("r04_has_left_boot", true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "secret_glass_shatter", 0.03)
			gm.call("play_sfx", "secret_relic_fanfare", 0.02)
			gm.call("play_sfx", "gate_open", 0.04)
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "👟 ĐÃ NHẬN: CHIẾC GIÀY TRÁI KCD (Giày số 1)! Cổng chắn đã mở — hãy tiến tới Trạm Câu Hỏi để mở khóa DOUBLE JUMP! (Chiếc giày phải sẽ có ở một map khác)")

	var fly_fx := LeftBootEquipEffect.new()
	fly_fx.start_pos = PICKUP_POS + Vector2(0.0, -42.0)
	fly_fx.target_player = player_node
	fly_fx.boot_texture = get_left_boot_texture()
	get_tree().current_scene.add_child(fly_fx)
	_show_left_boot_popup()

func _show_left_boot_popup() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "popup_flash", 0.03)

	var layer := CanvasLayer.new()
	layer.layer = 94
	layer.add_to_group("gameplay_modal")

	var flash := ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(0.35, 0.98, 1.0, 0.42)
	layer.add_child(flash)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	card.offset_left = -360.0
	card.offset_top = 62.0
	card.offset_right = 360.0
	card.offset_bottom = 278.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.07, 0.15, 0.97)
	sb.border_color = Color(0.38, 0.98, 1.0, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 14.0
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var banner := Label.new()
	banner.text = "👟 ⚡ ĐÃ NHẬN VẬT PHẨM TỪ KCC: CHIẾC GIÀY TRÁI (KCD) ⚡ 👟"
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35, 1.0))
	banner.add_theme_font_size_override("font_size", 18)
	vbox.add_child(banner)

	var btex_pop := get_left_boot_texture()
	if btex_pop != null:
		var c_box := CenterContainer.new()
		c_box.custom_minimum_size = Vector2(90, 100)
		var img_rect := TextureRect.new()
		img_rect.texture = btex_pop
		img_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img_rect.custom_minimum_size = Vector2(85, 95)
		img_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c_box.add_child(img_rect)
		vbox.add_child(c_box)

	var body_lbl := Label.new()
	body_lbl.text = "Kiên Cún Con trao cho Sam GIÀY SỐ 1: CHIẾC GIÀY TRÁI Phản Lực KCD!\nChỉ cần chiếc giày trái là đủ để mở khóa DOUBLE JUMP. Cổng chắn đã mở — hãy vượt bẫy điện, lên Trạm Câu Hỏi trả lời để học kỹ năng. Còn chiếc giày phải... Sam sẽ tìm thấy ở một map khác."
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0, 1.0))
	body_lbl.add_theme_font_size_override("font_size", 15)
	vbox.add_child(body_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "Tiếp theo: Đi sang phải vượt bẫy điện -> Trạm Câu Hỏi -> Học Double Jump"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.82, 0.98))
	hint_lbl.add_theme_font_size_override("font_size", 13)
	vbox.add_child(hint_lbl)

	layer.add_child(card)
	get_tree().root.add_child(layer)

	var fl_tw := flash.create_tween()
	fl_tw.tween_property(flash, "modulate:a", 0.0, 0.40)
	fl_tw.tween_callback(flash.queue_free)

	var tw := card.create_tween()
	for _i in range(8):
		tw.tween_callback(func():
			var gm_t := get_node_or_null("/root/GameManager")
			if gm_t != null and gm_t.has_method("play_sfx"):
				gm_t.call("play_sfx", "data_tick", 0.06)
		)
		tw.tween_interval(0.12)
	tw.tween_interval(4.5)
	tw.tween_property(card, "modulate:a", 0.0, 0.35)
	tw.tween_callback(layer.queue_free)

func _draw() -> void:
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)
	var boot_accent := Color(0.32, 0.96, 1.0, 0.96) if _kcc_talked else Color(1.0, 0.65, 0.25, 0.92)
	if _boot_collected:
		boot_accent = Color(0.38, 0.88, 0.68, 0.45)

	# 1. Draw the High-Tech Glass Display Case for "Chiếc Giày Trái KCD" at PICKUP_POS
	var p := PICKUP_POS
	# Armored Pedestal Base
	draw_rect(Rect2(p.x - 42.0, p.y - 12.0, 84.0, 12.0), Color(0.08, 0.14, 0.22, 0.98), true)
	draw_rect(Rect2(p.x - 42.0, p.y - 12.0, 84.0, 12.0), boot_accent, false, 2.0)

	var case_lift: float = _case_open_ratio * 22.0
	var case_alpha: float = 1.0 - _gate_open_ratio * 0.6
	var c_top: float = p.y - 84.0 - case_lift
	var c_h: float = 72.0
	var c_w: float = 72.0

	# Side struts
	draw_rect(Rect2(p.x - c_w * 0.5 - 4.0, p.y - 84.0, 4.0, 72.0), Color(0.16, 0.24, 0.36, 0.92), true)
	draw_rect(Rect2(p.x + c_w * 0.5, p.y - 84.0, 4.0, 72.0), Color(0.16, 0.24, 0.36, 0.92), true)

	if not _boot_collected:
		# Volumetric pedestal beacon + textured EMP halo + optical flare behind the Left Boot
		var boot_center := p + Vector2(0.0, -46.0)
		VFX_ART.draw_energy_beam(self, p + Vector2(0.0, -12.0), p + Vector2(0.0, -90.0), 42.0, boot_accent, 0.28 * pulse)
		VFX_ART.draw_soft_light(self, boot_center, Vector2(148.0, 148.0), boot_accent, 0.36 * pulse)
		VFX_ART.draw_emp_ring(self, boot_center, 34.0 + pulse * 3.0, _time * 1.4, boot_accent, 0.48 * pulse)
		VFX_ART.draw_optical_flare(self, p + Vector2(0.0, -12.0), Vector2(88.0, 20.0), 0.0, boot_accent, 0.54 * pulse)

		# Draw the Iconic Cybernetic "Chiếc Giày Trái (Left Jet-Boot)" floating inside the glass case!
		var by: float = p.y - 46.0 + sin(_time * 3.5) * 4.0
		var bx: float = p.x
		var btex := get_left_boot_texture()
		if btex != null:
			var b_h := 54.0
			var b_s := b_h / float(btex.get_height())
			var b_w := float(btex.get_width()) * b_s
			draw_texture_rect(btex, Rect2(bx - b_w * 0.5, by - b_h * 0.5, b_w, b_h), false)
		else:
			# Boot cuff & shin guard fallback
			var boot_shaft := PackedVector2Array([
				Vector2(bx - 12.0, by - 22.0),
				Vector2(bx + 8.0, by - 22.0),
				Vector2(bx + 10.0, by + 6.0),
				Vector2(bx - 14.0, by + 6.0)
			])
			draw_colored_polygon(boot_shaft, Color(0.14, 0.26, 0.42, 0.98))
			draw_polyline(boot_shaft, Color(0.42, 0.98, 1.0, 0.98), 2.0)
			var boot_foot := PackedVector2Array([
				Vector2(bx - 14.0, by + 2.0),
				Vector2(bx + 12.0, by + 2.0),
				Vector2(bx + 24.0, by + 12.0),
				Vector2(bx + 22.0, by + 18.0),
				Vector2(bx - 16.0, by + 18.0)
			])
			draw_colored_polygon(boot_foot, Color(0.18, 0.34, 0.54, 0.98))
			draw_polyline(boot_foot, Color(1.0, 0.88, 0.28, 0.98), 2.2)
			draw_rect(Rect2(bx - 15.0, by + 16.0, 36.0, 5.0), Color(0.28, 0.98, 1.0, 0.98), true)
			draw_circle(Vector2(bx - 4.0, by - 8.0), 5.0, Color(1.0, 0.88, 0.28, 0.96))

	# Glass Enclosure & Top Lid
	draw_rect(Rect2(p.x - c_w * 0.5, c_top, c_w, c_h), Color(0.25, 0.86, 1.0, 0.16 * case_alpha), true)
	draw_rect(Rect2(p.x - c_w * 0.5, c_top, c_w, c_h), Color(boot_accent.r, boot_accent.g, boot_accent.b, 0.82 * case_alpha), false, 2.2)
	draw_line(Vector2(p.x - 24.0, c_top + 6.0), Vector2(p.x - 24.0, c_top + c_h - 6.0), Color(0.92, 0.99, 1.0, 0.42 * case_alpha), 3.0)
	draw_rect(Rect2(p.x - 40.0, c_top - 10.0, 80.0, 10.0), Color(0.12, 0.20, 0.32, 0.98), true)
	draw_rect(Rect2(p.x - 40.0, c_top - 10.0, 80.0, 10.0), boot_accent, false, 2.0)

	var font := ThemeDB.fallback_font
	if font != null:
		var cap_txt: String = "Chiếc giày trái" + (" [ĐÃ LẤY]" if _boot_collected else "")
		var cap_col := Color(0.45, 1.0, 0.78, 0.90) if _boot_collected else (Color(0.42, 0.98, 1.0, 1.0) if _kcc_talked else Color(1.0, 0.78, 0.35, 0.96))
		draw_string(font, Vector2(p.x - 100.0, c_top - 20.0), cap_txt, HORIZONTAL_ALIGNMENT_CENTER, 200.0, 12, cap_col)

	# 2. Draw the Energy Barrier Gate at GATE_X (blocks path to Double Jump Station until Left Boot is collected)
	if _gate_open_ratio < 0.99:
		var cur_bot: float = lerpf(GATE_BOT_Y, GATE_TOP_Y + 24.0, _gate_open_ratio)
		var gh: float = maxf(0.0, cur_bot - GATE_TOP_Y)
		var g_rim := Color(1.0, 0.56, 0.24, 0.96) if not _kcc_talked else Color(0.34, 0.96, 1.0, 0.96)
		var g_core := Color(1.0, 0.92, 0.65, 1.0) if not _kcc_talked else Color(0.84, 1.0, 1.0, 1.0)
		var arc_f := int(_time * 18.0)
		if Engine.is_editor_hint():
			VFX_ART.draw_energy_beam(self, Vector2(GATE_X, GATE_TOP_Y), Vector2(GATE_X, cur_bot), 32.0, g_rim, 0.45 * pulse)
		# Electrode housings + crackling 48-frame plasma arcs spanning the inspection barrier
		draw_rect(Rect2(GATE_X - 20.0, GATE_TOP_Y - 8.0, 40.0, 12.0), Color(0.10, 0.16, 0.24, 0.98), true)
		draw_rect(Rect2(GATE_X - 20.0, cur_bot - 4.0, 40.0, 12.0), Color(0.10, 0.16, 0.24, 0.98), true)
		VFX_ART.draw_lightning_arc(self, Vector2(GATE_X, GATE_TOP_Y + 6.0), Vector2(GATE_X, cur_bot - 6.0), 46.0, g_rim, 0.58 * pulse, arc_f, false)
		VFX_ART.draw_lightning_arc(self, Vector2(GATE_X, GATE_TOP_Y + 6.0), Vector2(GATE_X, cur_bot - 6.0), 22.0, g_core, 0.46 * pulse, arc_f + 13, true)
		VFX_ART.draw_optical_flare(self, Vector2(GATE_X, GATE_TOP_Y + 6.0), Vector2(72.0, 22.0), 0.0, g_rim, 0.72 * pulse)
		VFX_ART.draw_optical_flare(self, Vector2(GATE_X, cur_bot - 6.0), Vector2(72.0, 22.0), 0.0, g_rim, 0.72 * pulse)
		VFX_ART.draw_parry_star(self, Vector2(GATE_X, GATE_TOP_Y + gh * 0.5), 42.0 + pulse * 10.0, _time * 1.6, g_core, 0.44 * pulse)
		if font != null:
			draw_string(font, Vector2(GATE_X - 150.0, GATE_BOT_Y - 195.0), "CỔNG KIỂM ĐỊNH (CẦN CHIẾC GIÀY TRÁI TỪ KCC)", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 13, g_rim)


class LeftBootEquipEffect extends Node2D:
	const _VFX := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
	var start_pos := Vector2.ZERO
	var target_player: Node2D = null
	var boot_texture: Texture2D = null
	var _t: float = 0.0
	var _dur: float = 0.68
	var _trail: PackedVector2Array = PackedVector2Array()

	func _ready() -> void:
		top_level = true
		z_index = 65
		global_position = start_pos

	func _process(dt: float) -> void:
		_t += dt
		var u: float = clampf(_t / _dur, 0.0, 1.0)
		var dest := start_pos + Vector2(0.0, -30.0)
		if is_instance_valid(target_player):
			dest = target_player.global_position + Vector2(0.0, -8.0)
		var peak := start_pos.lerp(dest, 0.45) + Vector2(0.0, -64.0)
		global_position = start_pos.lerp(peak, u).lerp(peak.lerp(dest, u), u)
		_trail.append(global_position)
		if _trail.size() > 7:
			_trail.remove_at(0)
		queue_redraw()
		if u >= 1.0:
			if get_parent() != null:
				_VFX.spawn_spark_burst(get_parent(), global_position, Vector2.UP, 14, Color(0.38, 0.98, 1.0, 1.0), 1.1)
			queue_free()

	func _draw() -> void:
		var accent := Color(0.32, 0.96, 1.0, 1.0)
		if _trail.size() >= 2:
			for i in range(_trail.size() - 1):
				var frac := float(i + 1) / float(_trail.size())
				var a := _trail[i] - global_position
				var b := _trail[i + 1] - global_position
				_VFX.draw_energy_beam(self, a, b, lerpf(6.0, 22.0, frac), accent, 0.65 * frac)
		_VFX.draw_soft_light(self, Vector2.ZERO, Vector2(96.0, 96.0), accent, 0.48)
		_VFX.draw_parry_star(self, Vector2.ZERO, 54.0, _t * 6.0, Color(1.0, 0.94, 0.62, 1.0), 0.72)
		var btex := boot_texture
		if btex != null:
			var u: float = clampf(_t / _dur, 0.0, 1.0)
			var cur_h := lerpf(48.0, 18.0, u)
			var s := cur_h / float(btex.get_height())
			var w := float(btex.get_width()) * s
			draw_texture_rect(btex, Rect2(-w * 0.5, -cur_h * 0.5, w, cur_h), false)
		else:
			draw_rect(Rect2(-12.0, -10.0, 24.0, 20.0), Color(0.22, 0.85, 1.0, 0.96), true)
			draw_rect(Rect2(-12.0, -10.0, 24.0, 20.0), Color(1.0, 0.92, 0.32, 1.0), false, 2.2)

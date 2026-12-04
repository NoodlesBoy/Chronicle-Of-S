@tool
extends Area2D

const PickupShowcase = preload("res://scenes/ui/hud/item_pickup_showcase.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const TEX_KEYCARD_RED: Texture2D = preload("res://assets/items/keycards/keycard_red.png")
const TEX_KEYCARD_BLUE: Texture2D = preload("res://assets/items/keycards/keycard_blue.png")
const TEX_KEYCARD_YELLOW: Texture2D = preload("res://assets/items/keycards/keycard_yellow.png")

@export var terminal_index := 1:
	set(value):
		terminal_index = clampi(value, 1, 3)
		if is_node_ready():
			_update_visual()
		queue_redraw()
@export var guard_paths: Array[NodePath] = []
@export var spawn_wave_on_activate := true
@export_group("💬 Textbox Nhặt Đồ (Chỉnh trong Inspector)")
@export var custom_pickup_title: String = ""
@export_multiline var custom_pickup_lines: PackedStringArray = []
@export_multiline var quick_pickup_text: String = ""

var _activated := false
var _time := 0.0
var _redraw_accum := 0.0
var _player_ref: Node2D = null

static func get_keycard_texture(idx: int) -> Texture2D:
	match clampi(idx, 1, 3):
		1:
			return TEX_KEYCARD_RED
		2:
			return TEX_KEYCARD_BLUE
		_:
			return TEX_KEYCARD_YELLOW

static func get_keycard_color(idx: int) -> Color:
	match clampi(idx, 1, 3):
		1:
			return Color(1.0, 0.28, 0.36, 1.0) # Đỏ
		2:
			return Color(0.20, 0.76, 1.0, 1.0) # Xanh
		_:
			return Color(1.0, 0.84, 0.20, 1.0) # Vàng

static func get_keycard_name(idx: int) -> String:
	match clampi(idx, 1, 3):
		1:
			return "Keycard Đỏ"
		2:
			return "Keycard Xanh"
		_:
			return "Keycard Vàng"

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for old_name in ["Gear", "Core"]:
		var old_n := get_node_or_null(old_name)
		if old_n != null and old_n is CanvasItem:
			(old_n as CanvasItem).visible = false
	_update_visual()
	queue_redraw()
	if Engine.is_editor_hint():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get_meta("r03_term_%d" % terminal_index, false)):
		_activated = true
		_update_visual()
		_check_all_unlocked(false)
		return
	for gp in guard_paths:
		var g := get_node_or_null(gp)
		if is_instance_valid(g) and "ai_enabled" in g:
			g.set("ai_enabled", false)
	body_entered.connect(func(b: Node2D):
		if b.is_in_group("player"):
			activate_terminal()
	)

func _process(dt: float) -> void:
	if _activated and not Engine.is_editor_hint():
		set_process(false)
		return
	_time += dt
	_redraw_accum += dt
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()
	if has_node("KeycardSprite"):
		var spr := $KeycardSprite as Sprite2D
		spr.position.y = sin(_time * 3.8) * 4.5 if not _activated else 0.0
	if Engine.is_editor_hint():
		return
	if not _activated:
		if not is_instance_valid(_player_ref):
			_player_ref = get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(_player_ref) and global_position.distance_squared_to(_player_ref.global_position) <= 68.0 * 68.0:
			activate_terminal()

func receive_hit(_damage: int = 1, _direction: Vector2 = Vector2.ZERO, _point: Vector2 = Vector2.ZERO) -> bool:
	if _activated:
		return false
	activate_terminal()
	return true

func activate_terminal() -> void:
	if _activated:
		return
	_activated = true
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta("r03_term_%d" % terminal_index, true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "pickup_item", 0.02)
			gm.call("play_sfx", "terminal_activate", 0.02)
	_update_visual()
	queue_redraw()
	if not Engine.is_editor_hint() and get_parent() != null:
		VFX_ART.spawn_spark_burst(get_parent(), global_position, Vector2.UP, 14, get_keycard_color(terminal_index), 1.05)
	for gp in guard_paths:
		var g := get_node_or_null(gp)
		if is_instance_valid(g):
			if "ai_enabled" in g:
				g.set("ai_enabled", true)
			if g is CanvasItem:
				(g as CanvasItem).visible = true
	_check_all_unlocked(true)

func _check_all_unlocked(announce: bool) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	var count := 0
	for i in range(1, 4):
		if bool(gm.get_meta("r03_term_%d" % i, false)):
			count += 1
	var card_name := get_keycard_name(terminal_index).to_upper()
	var col := get_keycard_color(terminal_index)
	var tex := get_keycard_texture(terminal_index)
	var override_lines := custom_pickup_lines
	if not quick_pickup_text.strip_edges().is_empty():
		override_lines = PackedStringArray()
		for raw in quick_pickup_text.split("\n"):
			if not raw.strip_edges().is_empty():
				override_lines.append(raw.strip_edges())
	if count >= 3:
		var defeated: Dictionary = gm.get("defeated_bosses")
		defeated["r03_all_terminals"] = true
		gm.set_meta("r03_all_terminals", true)
		if announce:
			if gm.has_signal("notice"):
				gm.emit_signal("notice", "🔓 ĐÃ NHẶT ĐỦ 3/3 KEYCARD (ĐỎ · XANH · VÀNG)! CỔNG KHÓA LÊN R04 ĐÃ MỞ!")
			var ttl := custom_pickup_title if not custom_pickup_title.strip_edges().is_empty() else ("💳 ĐÃ NHẶT %s (3/3)" % card_name)
			var lns := override_lines if not override_lines.is_empty() else PackedStringArray([
				"Đã thu thập đủ cả 3 thẻ từ bảo mật: Keycard Đỏ, Keycard Xanh và Keycard Vàng!",
				"🔓 Cổng Khóa An Ninh dẫn lên Khu Thử Nghiệm R04 đã chính thức mở khóa!"
			])
			PickupShowcase.show_pickup(
				get_tree(),
				"keycard",
				ttl,
				lns,
				global_position,
				col,
				tex
			)
	elif announce:
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "💳 ĐÃ NHẶT %s (%d/3) · Khe thẻ %s trên Cổng Khóa đã sáng lên!" % [card_name, count, card_name])
		var ttl := custom_pickup_title if not custom_pickup_title.strip_edges().is_empty() else ("💳 ĐÃ NHẶT %s (%d/3)" % [card_name, count])
		var lns := override_lines if not override_lines.is_empty() else PackedStringArray([
			"Khe nhận diện %s trên Cổng Khóa An Ninh R03 đã sáng đèn." % get_keycard_name(terminal_index),
			"Hãy thu thập đủ 3/3 Keycard (hiện có %d/3) để mở đường lên Khu Thử Nghiệm R04." % count
		])
		PickupShowcase.show_pickup(
			get_tree(),
			"keycard",
			ttl,
			lns,
			global_position,
			col,
			tex
		)

func _update_visual() -> void:
	if has_node("KeycardSprite"):
		var spr := $KeycardSprite as Sprite2D
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.texture = get_keycard_texture(terminal_index)
		spr.scale = Vector2(2.2, 2.2)
		spr.visible = not _activated
	if has_node("Caption"):
		$Caption.visible = false

func _draw() -> void:
	var col := get_keycard_color(terminal_index)
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)
	var bob_y: float = sin(_time * 3.8) * 4.5 if not _activated else 0.0

	# Đế bệ đỡ hologram nhỏ bên dưới thẻ từ
	draw_rect(Rect2(-24.0, 20.0, 48.0, 6.0), Color(0.08, 0.14, 0.22, 0.95), true)
	draw_rect(Rect2(-24.0, 20.0, 48.0, 6.0), Color(col.r, col.g, col.b, 0.45 if _activated else 0.90), false, 1.5)

	if not _activated:
		# Holographic pedestal beam + textured aura + rotating EMP ring behind the Keycard
		VFX_ART.draw_energy_beam(self, Vector2(0.0, 20.0), Vector2(0.0, bob_y - 24.0), 30.0, col, 0.30 * pulse)
		VFX_ART.draw_soft_light(self, Vector2(0.0, bob_y), Vector2(118.0, 118.0), col, 0.34 * pulse)
		VFX_ART.draw_emp_ring(self, Vector2(0.0, bob_y), 25.0 + pulse * 2.5, _time * 1.15, col, 0.42 * pulse)
		VFX_ART.draw_optical_flare(self, Vector2(0.0, 20.0), Vector2(72.0, 18.0), 0.0, col, 0.56 * pulse)
		# Nếu node KeycardSprite chưa kịp tạo trong cảnh cũ, vẽ trực tiếp pixel art texture
		if not has_node("KeycardSprite"):
			var tex := get_keycard_texture(terminal_index)
			if tex != null:
				draw_texture_rect(tex, Rect2(-26.0, bob_y - 18.0, 52.0, 36.0), false)
	else:
		# Đế hologram mờ dịu báo hiệu thẻ đã được nhặt
		VFX_ART.draw_soft_light(self, Vector2(0.0, 14.0), Vector2(68.0, 34.0), col, 0.16)
		VFX_ART.draw_optical_flare(self, Vector2(0.0, 20.0), Vector2(44.0, 12.0), 0.0, col, 0.24)

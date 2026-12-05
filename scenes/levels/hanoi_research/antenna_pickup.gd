@tool
extends Area2D

const LOC := preload("res://systems/localization/loc.gd")
const PickupShowcase = preload("res://scenes/ui/hud/item_pickup_showcase.gd")
const S1_EVOLVED_ANTENNA_TEX: Texture2D = preload("res://assets/items/s1_antenna_pixel.png")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export var antenna_id := "s1_antenna"
@export var title_text := "📱 GALAXY S1 · MỞ MÀU THẾ GIỚI"
@export_group("💬 Textbox Nhặt Đồ (Chỉnh trong Inspector)")
@export var pickup_title := "📱 ĐÃ NHẶT GALAXY S1 · KHỞI NGUỒN SẮC MÀU"
@export_multiline var pickup_lines := PackedStringArray([
	"Chiếc điện thoại huyền thoại Galaxy S1 (Super AMOLED) đã dung hợp vào lõi của Sam!",
	"Từ vùng hào quang vàng kim của Galaxy S1, toàn bộ sắc màu rực rỡ bắt đầu lan tỏa khắp thế giới đơn sắc!"
])
@export_multiline var quick_pickup_text: String = ""
@export var pickup_accent_color := Color(1.0, 0.86, 0.22, 1.0)

var _collected := false
var _time := 0.0
var _redraw_accum := 0.0
var _art_node: AntennaArtCanvas = null

func _ready() -> void:
	if has_node("Label"):
		$Label.text = LOC.t(title_text)
		$Label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.28, 0.98))
	if has_node("Visual/Glow"):
		$Visual/Glow.visible = false
	if has_node("Visual/Diamond"):
		$Visual/Diamond.visible = false
	if has_node("Visual/AntennaRod"):
		$Visual/AntennaRod.visible = false
	_ensure_art_node()
	if Engine.is_editor_hint():
		set_process(true)
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get_meta("s1_color_unlocked", false)):
		_collected = true
		hide()
		return
	body_entered.connect(_on_body_entered)

func _ensure_art_node() -> void:
	var parent_node: Node2D = get_node_or_null("Visual") as Node2D
	if parent_node == null:
		parent_node = self
	var existing := parent_node.get_node_or_null("AntennaArtCanvas") as AntennaArtCanvas
	if existing != null:
		_art_node = existing
		return
	_art_node = AntennaArtCanvas.new()
	_art_node.name = "AntennaArtCanvas"
	parent_node.add_child(_art_node)

func _process(dt: float) -> void:
	if _collected:
		set_process(false)
		return
	_time += dt
	if has_node("Visual"):
		$Visual.position.y = sin(_time * 3.2) * 5.0
		$Visual.rotation = sin(_time * 1.8) * 0.04
	if is_instance_valid(_art_node):
		_art_node.anim_time = _time
		_redraw_accum += dt
		if _redraw_accum >= 0.05:
			_redraw_accum = 0.0
			_art_node.queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	var pickup_pos := global_position
	hide()
	set_deferred("monitoring", false)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta("s1_color_unlocked", true)
	var lines := pickup_lines
	if not quick_pickup_text.strip_edges().is_empty():
		lines = PackedStringArray()
		for raw in quick_pickup_text.split("\n"):
			if not raw.strip_edges().is_empty():
				lines.append(raw.strip_edges())
	PickupShowcase.show_pickup(
		get_tree(),
		"antenna",
		pickup_title,
		lines,
		pickup_pos,
		pickup_accent_color,
		null,
		func():
			var room := get_tree().current_scene
			var world := get_tree().get_first_node_in_group("world_controller")
			if world != null and is_instance_valid(world.get("current_room")):
				room = world.get("current_room")
			if is_instance_valid(room) and room.has_method("unlock_world_color"):
				room.call("unlock_world_color", pickup_pos),
		null,
		"",
		S1_EVOLVED_ANTENNA_TEX,
		1
	)


class AntennaArtCanvas extends Node2D:
	var anim_time: float = 0.0

	func _draw() -> void:
		var pulse: float = 0.78 + 0.22 * sin(anim_time * 4.6)
		var px_scale: float = 2.8

		# 1. Vùng Hào Quang Vàng Kim (Soft Textured Golden Aura + Painted Shock Ring — zero raw draw_circle/draw_arc)
		VFX_ART.draw_soft_light(self, Vector2.ZERO, Vector2(190.0, 190.0) * pulse, Color(1.0, 0.84, 0.22), 0.36)
		VFX_ART.draw_optical_flare(self, Vector2.ZERO, Vector2(148.0, 62.0) * pulse, 0.0, Color(1.0, 0.92, 0.42), 0.55)
		for w_idx in range(2):
			var phase: float = fmod(anim_time * 0.85 + float(w_idx) * 0.5, 1.0)
			var ring_r: float = lerpf(10.0, 30.0, phase) * px_scale
			var ring_a: float = (1.0 - phase) * 0.52
			VFX_ART.draw_emp_ring(self, Vector2.ZERO, ring_r, anim_time * 0.9 + float(w_idx), Color(1.0, 0.90, 0.32), ring_a)

		# Các hạt bụi sáng Pixel (Golden Pixel Sparks) bay quanh vùng Aura
		for i in range(8):
			var ang: float = anim_time * 1.4 + float(i) * TAU / 8.0
			var rad: float = (13.0 + 4.5 * sin(anim_time * 2.6 + float(i) * 1.3)) * px_scale
			var sp := Vector2(cos(ang), sin(ang) * 0.85) * rad
			var p_sz: float = px_scale * (1.2 if i % 2 == 0 else 0.9)
			var p_col := Color(1.0, 0.94, 0.38, 0.92) if i % 2 == 0 else Color(0.32, 0.96, 1.0, 0.88)
			draw_rect(Rect2((sp - Vector2.ONE * p_sz * 0.5).snapped(Vector2.ONE * (px_scale * 0.5)), Vector2.ONE * p_sz), p_col, true)

		# 2. Thân máy Galaxy S1 (i9000) phong cách Pixel Art màu vàng (13x23 pixel grid)
		var p: float = px_scale
		var c_outline := Color("#4a2c00")       # Viền pixel nâu vàng đậm
		var c_gold_dark := Color("#d48b08")     # Vàng hổ phách đổ bóng cạnh dưới/phải
		var c_gold_main := Color("#ffcc14")     # Vàng kim rực rỡ thân máy Galaxy S1
		var c_gold_light := Color("#fff394")    # Vàng kem phản quang góc trên/trái
		var c_screen_bg := Color("#0a1526")     # Nền màn hình Super AMOLED đen sâu

		# Viền ngoài bo góc Pixel Art (13x23: x từ -6.5 đến +6.5, y từ -11.5 đến +11.5)
		draw_rect(Rect2(-4.5 * p, -11.5 * p, 9.0 * p, 23.0 * p), c_outline, true)
		draw_rect(Rect2(-5.5 * p, -10.5 * p, 11.0 * p, 21.0 * p), c_outline, true)
		draw_rect(Rect2(-6.5 * p, -9.5 * p, 13.0 * p, 19.0 * p), c_outline, true)

		# Lớp vỏ vàng kim loại (Metallic Gold Bezel)
		draw_rect(Rect2(-4.5 * p, -10.5 * p, 9.0 * p, 21.0 * p), c_gold_main, true)
		draw_rect(Rect2(-5.5 * p, -9.5 * p, 11.0 * p, 19.0 * p), c_gold_main, true)

		# Highlight pixel cạnh trái & đỉnh máy
		draw_rect(Rect2(-4.5 * p, -10.5 * p, 8.0 * p, 1.0 * p), c_gold_light, true)
		draw_rect(Rect2(-5.5 * p, -9.5 * p, 1.0 * p, 17.0 * p), c_gold_light, true)

		# Đổ bóng pixel cạnh phải & đáy máy
		draw_rect(Rect2(4.5 * p, -9.5 * p, 1.0 * p, 19.0 * p), c_gold_dark, true)
		draw_rect(Rect2(-4.5 * p, 9.5 * p, 9.0 * p, 1.0 * p), c_gold_dark, true)

		# Loa thoại phía trên (Earpiece grille) & cảm biến
		draw_rect(Rect2(-2.0 * p, -9.5 * p, 4.0 * p, 1.0 * p), c_outline, true)
		draw_rect(Rect2(3.0 * p, -9.5 * p, 1.0 * p, 1.0 * p), Color("#28e8ff"), true)

		# 3. Màn hình Super AMOLED (9x14 pixels: x từ -4.5 đến +4.5, y từ -7.5 đến +6.5)
		draw_rect(Rect2(-4.5 * p, -7.5 * p, 9.0 * p, 14.0 * p), c_screen_bg, true)

		# Dải màu quang phổ Super AMOLED rực rỡ trên màn hình (RGB + Vàng)
		draw_rect(Rect2(-3.5 * p, -6.5 * p, 7.0 * p, 3.0 * p), Color("#18b8ff"), true)
		draw_rect(Rect2(-3.5 * p, -3.5 * p, 7.0 * p, 3.0 * p), Color("#30f098"), true)
		draw_rect(Rect2(-3.5 * p, -0.5 * p, 7.0 * p, 3.0 * p), Color("#ffcf24"), true)
		draw_rect(Rect2(-3.5 * p, 2.5 * p, 7.0 * p, 3.0 * p), Color("#ff4668"), true)

		# Chữ "S1" sáng trắng giữa màn hình
		draw_rect(Rect2(-1.5 * p, -2.5 * p, 3.0 * p, 1.0 * p), Color.WHITE, true)
		draw_rect(Rect2(-1.5 * p, -1.5 * p, 1.0 * p, 1.0 * p), Color.WHITE, true)
		draw_rect(Rect2(-1.5 * p, -0.5 * p, 3.0 * p, 1.0 * p), Color.WHITE, true)
		draw_rect(Rect2(0.5 * p, 0.5 * p, 1.0 * p, 1.0 * p), Color.WHITE, true)
		draw_rect(Rect2(-1.5 * p, 1.5 * p, 3.0 * p, 1.0 * p), Color.WHITE, true)

		# Vệt sáng chéo mặt kính (Pixel Screen Glare)
		draw_rect(Rect2(-3.5 * p, -6.5 * p, 2.0 * p, 1.0 * p), Color(1, 1, 1, 0.75), true)
		draw_rect(Rect2(-3.5 * p, -5.5 * p, 1.0 * p, 2.0 * p), Color(1, 1, 1, 0.75), true)

		# 4. Nút Home vật lý vuông chính giữa & 2 phím cảm ứng Menu/Back đặc trưng của Galaxy S1
		draw_rect(Rect2(-1.5 * p, 7.2 * p, 3.0 * p, 2.0 * p), c_outline, true)
		draw_rect(Rect2(-1.0 * p, 7.5 * p, 2.0 * p, 1.4 * p), c_gold_light, true)
		draw_rect(Rect2(-3.5 * p, 7.7 * p, 1.0 * p, 1.0 * p), Color.WHITE, true)
		draw_rect(Rect2(2.5 * p, 7.7 * p, 1.0 * p, 1.0 * p), Color.WHITE, true)

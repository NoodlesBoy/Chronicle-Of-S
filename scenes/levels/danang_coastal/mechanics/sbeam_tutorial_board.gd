@tool
extends Area2D
class_name SBeamTutorialBoard

## Bảng hướng dẫn sử dụng Gươm S-Beam đặt ngay sau rương ở cuối R01.
## Chạm vào bảng (sau khi đã nhặt Gươm S-Beam) sẽ mở bảng chỉ dẫn combo 3 đòn chi tiết.

var _has_auto_shown := false
var _player_inside: Node2D = null
var _modal_open := false
var _time := 0.0

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	queue_redraw()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	_time += delta
	if Engine.is_editor_hint():
		return
	queue_redraw()

func _ensure_r07_ultimate_ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	if bool(gm.get_meta("has_s_beam", false)) and not bool(gm.get_meta("r07_soft_barrier_cut", false)):
		gm.has_ultimate_core = true
		gm.max_ultimate_cells = maxi(1, int(gm.max_ultimate_cells))
		gm.set_meta("has_ultimate_core", true)
		if float(gm.ultimate_charge) < 100.0 and gm.has_method("fill_ultimate_full"):
			gm.call("fill_ultimate_full")

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = body
	var gm := get_node_or_null("/root/GameManager")
	var has_sword := gm != null and bool(gm.get_meta("has_s_beam", false))
	if has_sword:
		_ensure_r07_ultimate_ready()
	if not _has_auto_shown and has_sword:
		_has_auto_shown = true
		open_tutorial_board()
	elif not has_sword and gm != null:
		gm.notice.emit("ℹ️ Bảng Hướng Dẫn Vũ Khí: Hãy quay lại bên phải thang nói chuyện Cướp Biển & mở Rương lấy Gươm S-Beam trước!")

func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside:
		_player_inside = null

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _modal_open or not is_instance_valid(_player_inside):
		return
	if event.is_action_pressed("interact"):
		open_tutorial_board()

func open_tutorial_board() -> void:
	if _modal_open:
		return
	_ensure_r07_ultimate_ready()
	_modal_open = true
	var modal := _TutorialModal.new()
	get_tree().root.add_child(modal)
	modal.closed.connect(func():
		_modal_open = false
	)
	modal.open(_player_inside)

func _draw() -> void:
	# Cột trụ công nghệ + màn hình hologram hướng dẫn Gươm S-Beam sáng xanh ngọc
	var glow := 0.7 + 0.3 * sin(_time * 4.0)
	draw_rect(Rect2(-6, -42, 12, 42), Color(0.18, 0.22, 0.28), true)
	draw_rect(Rect2(-28, -96, 56, 54), Color(0.04, 0.14, 0.16, 0.92), true)
	draw_rect(Rect2(-28, -96, 56, 54), Color(0.22, 0.96, 0.74, glow), false, 2.0)

	# Icon thanh gươm phát sáng xanh ngọc trên màn hình bảng
	draw_line(Vector2(-12, -54), Vector2(12, -84), Color(0.22, 0.98, 0.74, glow), 3.6)
	draw_line(Vector2(-10, -56), Vector2(10, -82), Color(0.92, 1.0, 0.96, glow), 1.5)
	draw_line(Vector2(-14, -62), Vector2(-4, -52), Color(0.95, 0.8, 0.25), 2.5)

	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, Vector2(-55, -104), "[E] BẢNG DẠY GƯƠM", HORIZONTAL_ALIGNMENT_CENTER, 110, 10, Color(0.35, 0.98, 0.78))

class _TutorialModal extends CanvasLayer:
	signal closed
	var _prev_pause := false
	var _player: Node = null

	func _init() -> void:
		layer = 28
		process_mode = Node.PROCESS_MODE_ALWAYS

	func open(target_player: Node) -> void:
		_player = target_player
		add_to_group("gameplay_modal")
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			gm.upgrade_dialog_open = true
			if gm.has_method("isolate_menu_input"):
				gm.isolate_menu_input(_player)
		_prev_pause = get_tree().paused
		get_tree().paused = true

		var shade := ColorRect.new()
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.color = Color(0.01, 0.03, 0.06, 0.65)
		add_child(shade)

		var panel := PanelContainer.new()
		panel.set_anchors_preset(Control.PRESET_CENTER)
		panel.offset_left = -360
		panel.offset_right = 360
		panel.offset_top = -190
		panel.offset_bottom = 190
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.09, 0.16, 0.97)
		sb.border_color = Color(0.32, 0.92, 1.0, 1.0)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 26
		sb.content_margin_right = 26
		sb.content_margin_top = 20
		sb.content_margin_bottom = 20
		panel.add_theme_stylebox_override("panel", sb)
		shade.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 12)
		panel.add_child(vbox)

		var title := Label.new()
		title.text = "⚔️ DẠY GƯƠM TẠI CHỖ: GƯƠM S-BEAM"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 21)
		title.modulate = Color(0.28, 0.98, 0.76)
		vbox.add_child(title)

		var body := Label.new()
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 16)
		body.text = (
			"1. COMBO CHÉM 3 ĐÒN (Nhấn J / C liên tiếp 3 lần):\n" +
			"   • Đòn 1 & 2: 0,22 giây  —  Sát thương: 10\n" +
			"   • Đòn 3 (Chém Mạnh): 0,32 giây  —  Sát thương: 16 (Phá khiên Cua Máy!)\n\n" +
			"2. VÒNG CUNG S-BEAM & PHÁ CỔNG SẮT VÀO TRẠM LƯU:\n" +
			"   • Khi thanh Ultimate ĐẦY: Chém Đòn 3 (J-J-J) phóng VÒNG CUNG XANH lóe sáng sát thương cao (24 dmg, không tốn Ultimate)!\n" +
			"   • Dùng phím [R] / [U] vẫn kích hoạt TUYỆT KỸ ULTIMATE riêng như cũ.\n" +
			"   • Hãy thực hành COMBO 3 ĐÒN (J-J-J) phóng Vòng Cung Xanh để phá Cổng Sắt vào Trạm Lưu & mở Mảnh Ký Ức S3!"
		)
		vbox.add_child(body)

		var btn := Button.new()
		btn.text = "ĐÃ HIỂU · THỰC HÀNH CHÉM LƯỚI THÉP & CUA KHIÊN (Space / J)"
		btn.custom_minimum_size = Vector2(0, 42)
		btn.pressed.connect(close)
		vbox.add_child(btn)
		btn.grab_focus()

	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("attack") or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close()

	func close() -> void:
		remove_from_group("gameplay_modal")
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			if gm.has_method("isolate_menu_input"):
				gm.isolate_menu_input(_player)
			gm.upgrade_dialog_open = false
		get_viewport().gui_release_focus()
		get_tree().paused = _prev_pause
		closed.emit()
		queue_free()

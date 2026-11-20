extends CanvasLayer
class_name DanangItemPickupShowcase

## Hiệu ứng nhận vật phẩm toàn cục:
## Toàn màn hình tối lại để focus, vật phẩm bay lên giữa màn hình, phóng to & tỏa sáng rực rỡ,
## hiển thị Tên vật phẩm + Thông tin vật phẩm trước khi tiếp tục.

signal finished

var item_title: String = ""
var item_info: String = ""
var accent_color: Color = Color(0.35, 0.92, 1.0)
var item_texture: Texture2D = null
var icon_kind: String = "shard"
var auto_close_sec: float = 2.6

var _t: float = 0.0
var _closing: bool = false
var _prev_pause: bool = false
var _backdrop: _ShowcaseCanvas = null

static func show_pickup(
	tree: SceneTree,
	title_txt: String,
	info_txt: String,
	accent: Color = Color(0.35, 0.92, 1.0),
	tex: Texture2D = null,
	kind: String = "shard",
	duration_sec: float = 2.6
) -> CanvasLayer:
	var modal := new()
	modal.item_title = title_txt
	modal.item_info = info_txt
	modal.accent_color = accent
	modal.item_texture = tex
	modal.icon_kind = kind
	modal.auto_close_sec = duration_sec
	tree.root.add_child(modal)
	return modal

func _init() -> void:
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	add_to_group("gameplay_modal")
	var tree := get_tree()
	_prev_pause = tree.paused
	tree.paused = true

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		if "upgrade_dialog_open" in gm:
			gm.upgrade_dialog_open = true
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "popup_flash", 0.04)
		if gm.has_method("record_story_quote") and not item_title.is_empty():
			gm.call("record_story_quote", item_title, item_info, "Vật phẩm & Cốt truyện")

	_backdrop = _ShowcaseCanvas.new()
	_backdrop.owner_modal = self
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

func _process(dt: float) -> void:
	_t += dt
	if is_instance_valid(_backdrop):
		_backdrop.queue_redraw()
	if not _closing and auto_close_sec > 0.0 and _t >= auto_close_sec:
		close()

func _input(event: InputEvent) -> void:
	if _closing:
		return
	if _t < 0.25:
		return
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		close()
		return
	if (
		event.is_action_pressed("attack")
		or event.is_action_pressed("jump")
		or event.is_action_pressed("interact")
		or event.is_action_pressed("ui_accept")
		or event.is_action_pressed("ui_cancel")
	):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if _closing:
		return
	_closing = true
	remove_from_group("gameplay_modal")
	var gm := get_node_or_null("/root/GameManager")
	if gm and "upgrade_dialog_open" in gm:
		gm.upgrade_dialog_open = false
	if is_inside_tree():
		get_tree().paused = _prev_pause
	finished.emit()
	queue_free()

func _exit_tree() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if is_instance_valid(gm) and "upgrade_dialog_open" in gm:
		gm.upgrade_dialog_open = false
	if is_inside_tree() and not _closing:
		get_tree().paused = _prev_pause


class _ShowcaseCanvas extends Control:
	var owner_modal = null

	func _draw() -> void:
		if owner_modal == null:
			return
		var vp: Vector2 = get_viewport_rect().size
		if vp.x <= 0.0 or vp.y <= 0.0:
			vp = Vector2(1280.0, 720.0)
		var t: float = owner_modal._t
		var enter_u: float = clampf(t / 0.45, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - enter_u, 3.0)
		var bounce: float = ease_out + sin(enter_u * PI) * 0.16

		# 1. Toàn màn hình tối lại để focus vào vật phẩm đang phát sáng
		var bg_alpha: float = lerpf(0.0, 0.86, clampf(t / 0.18, 0.0, 1.0))
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.02, 0.05, bg_alpha), true)

		var target_center := Vector2(vp.x * 0.5, vp.y * 0.39)
		var start_center := Vector2(vp.x * 0.5, vp.y * 0.62)
		var pos := start_center.lerp(target_center, ease_out)
		var accent: Color = owner_modal.accent_color
		var pulse := 0.88 + 0.12 * sin(t * 7.5)

		# 2. Tia sáng xoay & vòng hào quang rực rỡ phía sau vật phẩm
		var ray_len := lerpf(40.0, 210.0, ease_out) * pulse
		for i in range(8):
			var ang := t * 0.65 + float(i) * (TAU / 8.0)
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x) * (18.0 if i % 2 == 0 else 10.0)
			var ray_col := Color(accent.r, accent.g, accent.b, (0.20 if i % 2 == 0 else 0.11) * ease_out)
			draw_colored_polygon(PackedVector2Array([pos, pos + dir * ray_len - perp, pos + dir * ray_len + perp]), ray_col)

		draw_circle(pos, 118.0 * ease_out * pulse, Color(accent.r, accent.g, accent.b, 0.18 * ease_out))
		draw_circle(pos, 72.0 * ease_out * pulse, Color(1.0, 0.96, 0.72, 0.28 * ease_out))
		draw_circle(pos, 42.0 * ease_out, Color(1.0, 1.0, 1.0, 0.35 * ease_out))
		draw_arc(pos, lerpf(24.0, 96.0, ease_out), t * 1.4, t * 1.4 + TAU * 0.82, 48, Color(accent.r, accent.g, accent.b, 0.85 * ease_out), 2.8, true)
		draw_arc(pos, lerpf(16.0, 68.0, ease_out), -t * 1.9, -t * 1.9 + TAU * 0.75, 36, Color(1.0, 0.92, 0.45, 0.80 * ease_out), 2.2, true)

		# Hạt sáng lấp lánh quanh vật phẩm
		for s in range(10):
			var sp := fmod(t * 0.9 + float(s) * 0.19, 1.0)
			var sx := pos.x + sin(float(s) * 2.1 + t * 2.4) * (54.0 + float(s % 3) * 24.0)
			var sy := pos.y + 42.0 - sp * 110.0
			draw_circle(Vector2(sx, sy), 2.2 + float(s % 2), Color(1.0, 0.96, 0.65, sin(sp * PI) * 0.9 * ease_out))

		# 3. Vật phẩm phóng to lên tỏa sáng
		var item_scl := lerpf(0.55, 1.85, bounce)
		if owner_modal.item_texture != null:
			var tsz: Vector2 = owner_modal.item_texture.get_size()
			var max_dim := maxf(1.0, maxf(tsz.x, tsz.y))
			var norm_sz: Vector2 = tsz * (64.0 / max_dim) * item_scl
			draw_texture_rect(owner_modal.item_texture, Rect2(pos - norm_sz * 0.5, norm_sz), false, Color(1, 1, 1, ease_out))
		else:
			_draw_fallback_icon(pos, item_scl, accent, ease_out)

		# 4. Tên vật phẩm + hộp thông tin bên dưới
		var font := ThemeDB.fallback_font
		if font:
			var text_alpha := clampf((t - 0.18) / 0.25, 0.0, 1.0)
			var title_y := pos.y + 112.0
			var box_w := minf(680.0, vp.x - 96.0)
			var box_x := (vp.x - box_w) * 0.5
			var box_rect := Rect2(box_x, title_y - 30.0, box_w, 152.0)
			draw_rect(box_rect, Color(0.03, 0.06, 0.12, 0.88 * text_alpha), true)
			draw_rect(box_rect, Color(accent.r, accent.g, accent.b, 0.85 * text_alpha), false, 2.0)

			draw_string(font, Vector2(box_x + 16.0, title_y), owner_modal.item_title, HORIZONTAL_ALIGNMENT_CENTER, box_w - 32.0, 22, Color(1.0, 0.94, 0.58, text_alpha))
			draw_line(Vector2(box_x + 48.0, title_y + 12.0), Vector2(box_x + box_w - 48.0, title_y + 12.0), Color(accent.r, accent.g, accent.b, 0.45 * text_alpha), 1.5)

			var info_lines := _wrap_lines(font, owner_modal.item_info, 15, box_w - 48.0)
			for li in range(mini(3, info_lines.size())):
				draw_string(font, Vector2(box_x + 24.0, title_y + 40.0 + float(li) * 23.0), info_lines[li], HORIZONTAL_ALIGNMENT_CENTER, box_w - 48.0, 15, Color(0.92, 0.97, 1.0, text_alpha))

			draw_string(font, Vector2(box_x + 16.0, box_rect.end.y - 12.0), "[Space / J / Click] Tiếp tục", HORIZONTAL_ALIGNMENT_CENTER, box_w - 32.0, 13, Color(0.62, 0.84, 0.96, 0.85 * text_alpha))

	func _wrap_lines(font: Font, text: String, font_size: int, max_w: float) -> PackedStringArray:
		var out := PackedStringArray()
		for para in text.split("\n"):
			var words := para.split(" ")
			var cur := ""
			for w in words:
				var cand := w if cur.is_empty() else (cur + " " + w)
				if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
					cur = cand
				else:
					if not cur.is_empty():
						out.append(cur)
					cur = w
			if not cur.is_empty():
				out.append(cur)
		return out

	func _draw_fallback_icon(pos: Vector2, scl: float, accent: Color, alpha: float) -> void:
		draw_set_transform(pos, 0.0, Vector2(scl, scl))
		match owner_modal.icon_kind:
			"energy":
				draw_rect(Rect2(-18, -22, 36, 44), Color(0.10, 0.24, 0.20, alpha), true)
				draw_rect(Rect2(-18, -22, 36, 44), Color(0.32, 1.0, 0.62, alpha), false, 2.2)
				draw_colored_polygon(PackedVector2Array([Vector2(3, -14), Vector2(-7, 2), Vector2(0, 2), Vector2(-4, 15), Vector2(8, -2), Vector2(1, -2)]), Color(0.45, 1.0, 0.65, alpha))
			"core":
				draw_circle(Vector2.ZERO, 22.0, Color(1.0, 0.85, 0.22, alpha))
				draw_circle(Vector2.ZERO, 13.0, Color(0.45, 0.98, 1.0, alpha))
				draw_circle(Vector2.ZERO, 6.0, Color(1.0, 1.0, 1.0, alpha))
			"iphone":
				draw_rect(Rect2(-16, -28, 32, 56), Color(0.16, 0.20, 0.28, alpha), true)
				draw_rect(Rect2(-16, -28, 32, 56), Color(0.85, 0.92, 1.0, alpha), false, 2.0)
				draw_rect(Rect2(-12, -21, 24, 38), Color(0.05, 0.08, 0.14, alpha), true)
				draw_circle(Vector2(0, 22), 3.2, Color(0.75, 0.85, 0.95, alpha))
			"glove":
				# Găng tay trái / Găng ma sát (Tay 1)
				draw_rect(Rect2(-15, -6, 26, 26), Color(0.14, 0.28, 0.46, alpha), true)
				draw_rect(Rect2(-15, -6, 26, 26), Color(0.38, 0.96, 1.0, alpha), false, 2.2)
				for fi in range(4):
					var fx := -13.0 + float(fi) * 6.4
					draw_rect(Rect2(fx, -22, 5.2, 16), Color(0.18, 0.36, 0.56, alpha), true)
					draw_rect(Rect2(fx, -22, 5.2, 6), Color(1.0, 0.86, 0.25, alpha), true)
				draw_rect(Rect2(11, -2, 8, 12), Color(0.18, 0.36, 0.56, alpha), true)
				draw_circle(Vector2(-2, 6), 6.5, Color(0.35, 0.98, 1.0, alpha))
			_:
				draw_colored_polygon(PackedVector2Array([Vector2(0, -24), Vector2(18, 0), Vector2(0, 24), Vector2(-18, 0)]), Color(accent.r, accent.g, accent.b, alpha))
				draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(10, 0), Vector2(0, 14), Vector2(-10, 0)]), Color(1.0, 0.92, 0.35, alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

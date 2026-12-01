extends CanvasLayer
class_name DanangItemPickupShowcase

## Hiệu ứng nhận vật phẩm toàn cục:
## Toàn màn hình tối lại để focus, vật phẩm bay lên giữa màn hình, phóng to & tỏa sáng rực rỡ,
## hiển thị Tên vật phẩm + Thông tin vật phẩm trước khi tiếp tục.

signal finished

const STORY_EVOLUTION_KINDS := ["shard", "sword", "armor", "warden_chest", "iphone"]
const S3_EVOLVED_CHIP_TEX: Texture2D = preload("res://assets/items/s3_chip_pixel.png")
static var _shared_silhouette_shader_ref: WeakRef = null

var item_title: String = ""
var item_info: String = ""
var accent_color: Color = Color(0.35, 0.92, 1.0)
var item_texture: Texture2D = null
var evolved_texture: Texture2D = null
var enable_evolution: bool = false
var icon_kind: String = "shard"
var auto_close_sec: float = 2.6

var _t: float = 0.0
var _closing: bool = false
var _skipped_evo: bool = false
var _prev_pause: bool = false
var _backdrop: _ShowcaseCanvas = null

static func _get_silhouette_shader() -> Shader:
	var sh: Shader = _shared_silhouette_shader_ref.get_ref() as Shader if _shared_silhouette_shader_ref != null else null
	if sh == null:
		sh = Shader.new()
		sh.code = """
shader_type canvas_item;
uniform float white_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec3 rgb = mix(tex.rgb, tint_color.rgb, white_mix);
	COLOR = vec4(rgb, tex.a);
}
"""
		_shared_silhouette_shader_ref = weakref(sh)
	return sh

static func show_pickup(
	tree: SceneTree,
	title_txt: String,
	info_txt: String,
	accent: Color = Color(0.35, 0.92, 1.0),
	tex: Texture2D = null,
	kind: String = "shard",
	duration_sec: float = 2.6,
	evolved_tex: Texture2D = null
) -> CanvasLayer:
	var modal := new()
	modal.item_title = title_txt
	modal.item_info = info_txt
	modal.accent_color = accent
	modal.item_texture = tex
	modal.icon_kind = kind
	modal.enable_evolution = kind in STORY_EVOLUTION_KINDS or evolved_tex != null
	if evolved_tex != null:
		modal.evolved_texture = evolved_tex
	elif title_txt.contains("S3"):
		modal.evolved_texture = S3_EVOLVED_CHIP_TEX
	modal.auto_close_sec = duration_sec + (3.2 if modal.enable_evolution else 0.0)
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
	_backdrop.setup_sprite()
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
	if _t < 0.22:
		return
	var triggered: bool = (event is InputEventMouseButton and bool(event.pressed)) or (
		event.is_action_pressed("attack")
		or event.is_action_pressed("jump")
		or event.is_action_pressed("interact")
		or event.is_action_pressed("ui_accept")
		or event.is_action_pressed("ui_cancel")
	)
	if triggered:
		get_viewport().set_input_as_handled()
		if enable_evolution and not _skipped_evo and _t < 3.45:
			_skipped_evo = true
			_t = 3.45
			if is_instance_valid(_backdrop):
				_backdrop.queue_redraw()
			return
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
	var _sprite: Sprite2D
	var _sil_mat: ShaderMaterial
	var _flash_played := false

	func setup_sprite() -> void:
		if _sprite != null:
			return
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sil_mat = ShaderMaterial.new()
		_sil_mat.shader = DanangItemPickupShowcase._get_silhouette_shader()
		_sprite.material = _sil_mat
		_sprite.visible = false
		add_child(_sprite)

	func _draw() -> void:
		if owner_modal == null:
			return
		var vp: Vector2 = get_viewport_rect().size
		if vp.x <= 0.0 or vp.y <= 0.0:
			vp = Vector2(1280.0, 720.0)
		var t: float = owner_modal._t
		var evo: bool = owner_modal.enable_evolution
		var enter_u: float = clampf(t / (1.15 if evo else 0.45), 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - enter_u, 3.0)
		var bounce: float = ease_out + sin(enter_u * PI) * 0.16

		# Option C Evolution timings: 0..1.15 gather -> 1.15..3.45 flicker -> 3.45..4.20 flash/reveal
		var evo_u: float = clampf((t - 1.15) / 2.30, 0.0, 1.0) if evo else 0.0
		var shock_u: float = clampf((t - 3.45) / 0.75, 0.0, 1.0) if evo else 0.0
		var white_mix: float = 0.0
		var show_evolved: bool = false
		var flash_alpha: float = 0.0
		if evo:
			if t >= 1.15 and t < 3.45:
				white_mix = clampf((t - 1.15) / 0.22, 0.0, 1.0)
				var wave := sin(pow(evo_u, 2.0) * 34.0)
				show_evolved = (wave > 0.0) or evo_u > 0.93
				bounce = 1.0 + wave * 0.18 * (0.30 + 0.70 * evo_u)
			elif t >= 3.45:
				show_evolved = true
				white_mix = 1.0 - clampf(shock_u / 0.45, 0.0, 1.0)
				flash_alpha = maxf(0.0, 0.85 * (1.0 - shock_u * 1.45))
				bounce = lerpf(1.28, 1.0, 1.0 - pow(1.0 - shock_u, 3.0))
				if not _flash_played:
					_flash_played = true
					var gm: Node = owner_modal.get_node_or_null("/root/GameManager")
					if gm != null and gm.has_method("play_sfx"):
						gm.call("play_sfx", "secret_relic_fanfare", 0.04)

		# 1. Toàn màn hình tối lại để focus vào vật phẩm đang phát sáng
		var bg_alpha: float = lerpf(0.0, 0.88, clampf(t / 0.18, 0.0, 1.0))
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.02, 0.05, bg_alpha), true)

		var target_center := Vector2(vp.x * 0.5, vp.y * 0.39)
		var start_center := Vector2(vp.x * 0.5, vp.y * 0.62)
		var pos := start_center.lerp(target_center, ease_out)
		var accent: Color = owner_modal.accent_color
		var pulse := 0.88 + 0.12 * sin(t * 7.5)

		# 2. Tia sáng xoay & vòng hào quang rực rỡ phía sau vật phẩm
		var ray_len := lerpf(40.0, 210.0, ease_out) * pulse * (1.0 + 0.25 * evo_u)
		for i in range(8):
			var ang := t * (0.65 + evo_u * 1.35) + float(i) * (TAU / 8.0)
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x) * (18.0 if i % 2 == 0 else 10.0)
			var ray_col := Color(accent.r, accent.g, accent.b, (0.20 if i % 2 == 0 else 0.11) * ease_out)
			draw_colored_polygon(PackedVector2Array([pos, pos + dir * ray_len - perp, pos + dir * ray_len + perp]), ray_col)

		draw_circle(pos, 118.0 * ease_out * pulse, Color(accent.r, accent.g, accent.b, 0.18 * ease_out))
		draw_circle(pos, 72.0 * ease_out * pulse, Color(1.0, 0.96, 0.72, 0.28 * ease_out))
		draw_circle(pos, 42.0 * ease_out, Color(1.0, 1.0, 1.0, 0.35 * ease_out))
		draw_arc(pos, lerpf(24.0, 96.0, ease_out), t * 1.4, t * 1.4 + TAU * 0.82, 48, Color(accent.r, accent.g, accent.b, 0.85 * ease_out), 2.8, true)
		draw_arc(pos, lerpf(16.0, 68.0, ease_out), -t * 1.9, -t * 1.9 + TAU * 0.75, 36, Color(1.0, 0.92, 0.45, 0.80 * ease_out), 2.2, true)

		# Hạt năng lượng tụ vào tâm khi đang tiến hóa
		if evo and t < 3.55:
			var ga := (1.0 - shock_u * 4.0) * ease_out
			for m in range(12):
				var mp := fmod(t * 1.5 + float(m) / 12.0, 1.0)
				var ma := float(m) * TAU / 12.0 + t * 3.2 - mp * 2.1
				var mr := lerpf(118.0, 12.0, mp)
				var mc := Color.WHITE if m % 3 == 0 else accent
				mc.a = sin(mp * PI) * 0.9 * maxf(0.0, ga)
				draw_rect(Rect2(pos + Vector2(cos(ma), sin(ma)) * mr - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), mc, true)
		else:
			for s in range(10):
				var sp := fmod(t * 0.9 + float(s) * 0.19, 1.0)
				var sx := pos.x + sin(float(s) * 2.1 + t * 2.4) * (54.0 + float(s % 3) * 24.0)
				var sy := pos.y + 42.0 - sp * 110.0
				draw_circle(Vector2(sx, sy), 2.2 + float(s % 2), Color(1.0, 0.96, 0.65, sin(sp * PI) * 0.9 * ease_out))

		# Sóng xung kích khi hiện hình mới
		if evo and shock_u > 0.005 and shock_u < 1.0:
			var sf := 1.0 - shock_u
			var sr := lerpf(20.0, 180.0, 1.0 - pow(sf, 2.0))
			draw_arc(pos, sr, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, sf * 0.9), lerpf(6.0, 1.5, shock_u), true)
			draw_arc(pos, sr * 0.78, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, sf * 0.8), 2.5, true)

		# 3. Vật phẩm phóng to lên tỏa sáng (hỗ trợ morphing)
		var item_scl := lerpf(0.55, 1.85, bounce)
		var active_tex: Texture2D = owner_modal.item_texture
		if evo and show_evolved and owner_modal.evolved_texture != null:
			active_tex = owner_modal.evolved_texture
		if active_tex != null:
			if _sprite != null:
				_sprite.visible = true
				_sprite.position = pos
				_sprite.texture = active_tex
				var tsz: Vector2 = active_tex.get_size()
				var max_dim := maxf(1.0, maxf(tsz.x, tsz.y))
				var norm_scl: float = (64.0 / max_dim) * item_scl
				_sprite.scale = Vector2(norm_scl, norm_scl)
				_sprite.modulate = Color(1, 1, 1, ease_out)
				if _sil_mat != null:
					_sil_mat.set_shader_parameter("white_mix", white_mix)
					_sil_mat.set_shader_parameter("tint_color", Color.WHITE.lerp(accent.lightened(0.55), 0.22))
			else:
				var tsz: Vector2 = active_tex.get_size()
				var max_dim := maxf(1.0, maxf(tsz.x, tsz.y))
				var norm_sz: Vector2 = tsz * (64.0 / max_dim) * item_scl
				draw_texture_rect(active_tex, Rect2(pos - norm_sz * 0.5, norm_sz), false, Color(1, 1, 1, ease_out))
		else:
			if _sprite != null:
				_sprite.visible = false
			_draw_fallback_icon(pos, item_scl, accent, ease_out)

		# 4. Tên vật phẩm + hộp thông tin bên dưới (chỉ hiện sau khi tiến hóa xong nếu evo=true)
		var font := ThemeDB.fallback_font
		var text_start := 3.55 if evo else 0.18
		if font and t >= text_start:
			var text_alpha := clampf((t - text_start) / 0.25, 0.0, 1.0)
			var title_y := pos.y + 112.0
			var box_w := minf(680.0, vp.x - 96.0)
			var box_x := (vp.x - box_w) * 0.5
			var box_rect := Rect2(box_x, title_y - 30.0, box_w, 152.0)
			draw_rect(box_rect, Color(0.03, 0.07, 0.13, 0.97 * text_alpha), true)
			draw_rect(box_rect, Color(0.28, 0.86, 0.96, 1.0 * text_alpha), false, 2.0)

			draw_string(font, Vector2(box_x + 16.0, title_y), owner_modal.item_title, HORIZONTAL_ALIGNMENT_CENTER, box_w - 32.0, 20, Color(0.45, 0.95, 1.0, text_alpha))
			draw_line(Vector2(box_x + 48.0, title_y + 12.0), Vector2(box_x + box_w - 48.0, title_y + 12.0), Color(0.28, 0.86, 0.96, 0.45 * text_alpha), 1.5)

			var info_lines := _wrap_lines(font, owner_modal.item_info, 16, box_w - 48.0)
			for li in range(mini(3, info_lines.size())):
				draw_string(font, Vector2(box_x + 24.0, title_y + 40.0 + float(li) * 23.0), info_lines[li], HORIZONTAL_ALIGNMENT_CENTER, box_w - 48.0, 16, Color(0.95, 0.98, 1.0, text_alpha))

			draw_string(font, Vector2(box_x + 16.0, box_rect.end.y - 12.0), "[Space / J / Click] Tiếp tục", HORIZONTAL_ALIGNMENT_CENTER, box_w - 32.0, 13, Color(0.62, 0.84, 0.96, 0.85 * text_alpha))

		if flash_alpha > 0.005:
			var fc := Color.WHITE.lerp(accent.lightened(0.45), 0.25)
			fc.a = flash_alpha
			draw_rect(Rect2(Vector2.ZERO, vp), fc, true)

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

extends CanvasLayer
## Hiệu ứng hiển thị tên Khu Vực Lớn (Major Region Banner) phong cách Cyberpunk Circuit.
## Chu kỳ chuẩn 6.0 giây:
## - 0.0s .. 2.0s: Mạch điện tử dẫn truyền & Text từ từ hiện ra, hội tụ rõ nét (Fade-in 2s)
## - 2.0s .. 4.0s: Hiển thị rõ nét & mạch phát sáng xung nhịp (Hold 2s)
## - 4.0s .. 6.0s: Từ từ tắt xung & mờ dần biến mất (Fade-out 2s)

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const FADE_IN_TIME := 2.0
const HOLD_TIME := 2.0
const FADE_OUT_TIME := 2.0
const TOTAL_TIME := FADE_IN_TIME + HOLD_TIME + FADE_OUT_TIME

var _canvas: Control
var _title_text := ""
var _main_title := ""
var _sub_title := ""
var _has_sub := false
var _half_text_w := 175.0
var _elapsed := 0.0
var _redraw_accum := 0.0
var _active := false
static var _cached_secret_chime: AudioStreamWAV = null

func _ready() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_canvas = Control.new()
	_canvas.name = "BannerCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_banner)
	add_child(_canvas)
	visible = false
	set_process(false)

func show_region_title(title: String, play_secret_chime: bool = false) -> void:
	if title.strip_edges().is_empty():
		return
	var raw_title := title.strip_edges()
	_title_text = Loc.t(raw_title)
	var parts := _title_text.split("\n", false, 1)
	_main_title = parts[0] if parts.size() > 0 else _title_text
	_sub_title = parts[1] if parts.size() > 1 else ""
	_has_sub = not _sub_title.is_empty()
	var font: Font = ThemeDB.fallback_font
	var font_size := 36 if _has_sub else 40
	var text_size := font.get_string_size(_main_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var sub_size := font.get_string_size(_sub_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21) if _has_sub else Vector2.ZERO
	_half_text_w = maxf(175.0, maxf(text_size.x, sub_size.x) * 0.5)
	# Start at alpha ~0.005 (visually invisible) so FreeType outline glyphs warm on frame 0
	# during room entry rather than causing a mid-gameplay 16ms stall several frames later.
	_elapsed = 0.08
	_redraw_accum = 0.0
	_active = true
	visible = true
	set_process(true)
	if play_secret_chime:
		_play_secret_discovery_chime()
	elif "Viện" in raw_title or "HÀ NỘI" in raw_title.to_upper():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "map_reveal_lab", 0.0)
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()

func _play_secret_discovery_chime() -> void:
	if _cached_secret_chime == null:
		var rate := 22050
		var dur := 0.42
		var samples := int(rate * dur)
		var data := PackedByteArray()
		data.resize(samples * 2)
		for i in range(samples):
			var t := float(i) / float(rate)
			var freq := 880.0 if t < 0.14 else 1318.5
			var local_t := t if t < 0.14 else (t - 0.14)
			var env := exp(-local_t * 9.5) * minf(1.0, local_t * 90.0)
			var sig := (sin(TAU * freq * t) * 0.6 + sin(TAU * freq * 2.0 * t) * 0.25) * env
			data.encode_s16(i * 2, int(round(clampf(sig, -0.9, 0.9) * 32767.0)))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.stereo = false
		wav.data = data
		_cached_secret_chime = wav
	var p := AudioStreamPlayer.new()
	p.stream = _cached_secret_chime
	p.volume_db = -9.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func _process(dt: float) -> void:
	if not _active:
		set_process(false)
		return
	if get_tree().paused:
		return
	_elapsed += dt
	if _elapsed >= TOTAL_TIME:
		_active = false
		visible = false
		set_process(false)
		return
	_redraw_accum += dt
	if _redraw_accum >= 0.016 and is_instance_valid(_canvas):
		_redraw_accum = 0.0
		_canvas.queue_redraw()

func _compute_alpha_and_focus() -> Vector2:
	if _elapsed < FADE_IN_TIME:
		var u := clampf(_elapsed / FADE_IN_TIME, 0.0, 1.0)
		var alpha := u * u * (3.0 - 2.0 * u)
		var blur_px := (1.0 - alpha) * 5.5
		return Vector2(alpha, blur_px)
	elif _elapsed < FADE_IN_TIME + HOLD_TIME:
		return Vector2(1.0, 0.0)
	else:
		var u := clampf((_elapsed - (FADE_IN_TIME + HOLD_TIME)) / FADE_OUT_TIME, 0.0, 1.0)
		var fade := 1.0 - (u * u * (3.0 - 2.0 * u))
		var blur_px := (1.0 - fade) * 3.5
		return Vector2(fade, blur_px)

func _draw_glow_polyline(pts: PackedVector2Array, core_col: Color, glow_col: Color, core_w: float = 2.0, glow_w: float = 7.0) -> void:
	if pts.size() < 2:
		return
	_canvas.draw_polyline(pts, Color(glow_col.r, glow_col.g, glow_col.b, glow_col.a * 0.32), glow_w * 1.6, true)
	_canvas.draw_polyline(pts, glow_col, glow_w, true)
	_canvas.draw_polyline(pts, core_col, core_w, true)

func _draw_via_node(pos: Vector2, radius: float, core_col: Color, glow_col: Color, hollow: bool = true) -> void:
	VFX_ART.draw_optical_flare(_canvas, pos, Vector2(radius * 7.5, radius * 2.8), 0.0, glow_col, glow_col.a * 0.85)
	if hollow:
		_canvas.draw_circle(pos, radius, Color(0.02, 0.06, 0.12, core_col.a * 0.95))
		_canvas.draw_arc(pos, radius, 0.0, TAU, 16, core_col, 1.8, true)
		_canvas.draw_circle(pos, radius * 0.42, core_col)
	else:
		_canvas.draw_circle(pos, radius * 0.85, core_col)

func _draw_circuit_pulse_along(pts: PackedVector2Array, phase: float, core_col: Color, glow_col: Color) -> void:
	if pts.size() < 2:
		return
	var total_len := 0.0
	var seg_lens: Array[float] = []
	for i in range(pts.size() - 1):
		var d := pts[i].distance_to(pts[i + 1])
		seg_lens.append(d)
		total_len += d
	if total_len <= 1.0:
		return
	var target_d := clampf(phase, 0.0, 1.0) * total_len
	var accum := 0.0
	for i in range(seg_lens.size()):
		var sl := seg_lens[i]
		if accum + sl >= target_d or i == seg_lens.size() - 1:
			var local_t := clampf((target_d - accum) / maxf(0.001, sl), 0.0, 1.0)
			var p := pts[i].lerp(pts[i + 1], local_t)
			var dir := (pts[i + 1] - pts[i]).normalized()
			VFX_ART.draw_optical_flare(_canvas, p, Vector2(36.0, 14.0), dir.angle(), core_col, core_col.a * 0.92)
			VFX_ART.draw_parry_star(_canvas, p, 20.0, _elapsed * 4.5, glow_col, core_col.a * 0.78)
			return
		accum += sl

func _draw_banner() -> void:
	if not _active or _title_text.is_empty() or not is_instance_valid(_canvas):
		return
	var af := _compute_alpha_and_focus()
	var alpha := af.x
	var blur_px := af.y
	if alpha <= 0.002:
		return

	var vp_size := _canvas.size
	if vp_size.x <= 10.0:
		vp_size = Vector2(1280.0, 720.0)
	var center_x := vp_size.x * 0.5
	var center_y := vp_size.y * 0.24

	var font: Font = ThemeDB.fallback_font
	var main_title: String = _main_title
	var sub_title: String = _sub_title
	var has_sub := _has_sub

	var font_size := 36 if has_sub else 40
	var sub_font_size := 21
	var half_text_w := _half_text_w

	var pulse := 0.78 + 0.22 * sin(_elapsed * 5.2)
	var cyan_core := Color(0.82, 0.99, 1.0, alpha)
	var cyan_glow := Color(0.08, 0.88, 1.0, 0.55 * alpha * pulse)
	var gold_core := Color(1.0, 0.92, 0.42, alpha)
	var gold_glow := Color(1.0, 0.72, 0.12, 0.52 * alpha * pulse)

	# 1. Tấm nền Cyber HUD vát góc lục giác (Chamfered Tech Plate)
	var reach := (half_text_w + 105.0) * lerpf(0.55, 1.0, alpha)
	var plate_w := reach + 55.0
	var plate_h := 56.0 if has_sub else 46.0
	var cut := 26.0
	var plate_pts := PackedVector2Array([
		Vector2(center_x - plate_w, center_y),
		Vector2(center_x - plate_w + cut, center_y - plate_h),
		Vector2(center_x + plate_w - cut, center_y - plate_h),
		Vector2(center_x + plate_w, center_y),
		Vector2(center_x + plate_w - cut, center_y + plate_h),
		Vector2(center_x - plate_w + cut, center_y + plate_h),
	])
	_canvas.draw_colored_polygon(plate_pts, Color(0.015, 0.045, 0.095, 0.68 * alpha))
	VFX_ART.draw_soft_light(_canvas, Vector2(center_x, center_y), Vector2(plate_w * 2.25, plate_h * 3.1), Color(0.18, 0.88, 1.0, 1.0), 0.22 * alpha * pulse)
	if _elapsed < FADE_IN_TIME + 0.6:
		var sweep_u := clampf(_elapsed / (FADE_IN_TIME + 0.6), 0.0, 1.0)
		var sweep_x := lerpf(center_x - plate_w * 0.9, center_x + plate_w * 0.9, sweep_u)
		var sweep_a := sin(sweep_u * PI) * alpha
		VFX_ART.draw_energy_beam(_canvas, Vector2(sweep_x, center_y - plate_h), Vector2(sweep_x, center_y + plate_h), 26.0, Color(0.45, 0.98, 1.0, 1.0), 0.42 * sweep_a)
		VFX_ART.draw_optical_flare(_canvas, Vector2(sweep_x, center_y), Vector2(120.0, 34.0), 0.0, gold_core, 0.62 * sweep_a)

	# Lưới vi mạch mờ nền (Subtle Cyber Grid lines inside the plate)
	var grid_col := Color(0.12, 0.75, 0.95, 0.08 * alpha)
	var gx := -plate_w + 40.0
	while gx < plate_w - 30.0:
		_canvas.draw_line(Vector2(center_x + gx, center_y - plate_h + 6.0), Vector2(center_x + gx, center_y + plate_h - 6.0), grid_col, 1.0)
		gx += 32.0

	# 2. Hệ thống Đường Mạch Cyberpunk (Interconnected Glowing PCB Circuit Traces)
	var top_y := center_y - (42.0 if has_sub else 34.0)
	var bot_y := center_y + (42.0 if has_sub else 34.0)
	var pulse_phase := fmod(_elapsed * 0.65, 1.0)

	# 2a. Lõi Chip Trung Tâm phía dưới & phía trên (Central Cyber IC Nodes)
	var chip_r := 8.5 * lerpf(0.6, 1.0, alpha)
	var bot_chip := PackedVector2Array([
		Vector2(center_x - chip_r * 1.4, bot_y),
		Vector2(center_x - chip_r * 0.6, bot_y - chip_r),
		Vector2(center_x + chip_r * 0.6, bot_y - chip_r),
		Vector2(center_x + chip_r * 1.4, bot_y),
		Vector2(center_x + chip_r * 0.6, bot_y + chip_r),
		Vector2(center_x - chip_r * 0.6, bot_y + chip_r),
	])
	_canvas.draw_colored_polygon(bot_chip, Color(0.03, 0.10, 0.18, 0.95 * alpha))
	_draw_glow_polyline(bot_chip + PackedVector2Array([bot_chip[0]]), gold_core, gold_glow, 2.0, 6.5)
	VFX_ART.draw_parry_star(_canvas, Vector2(center_x, bot_y), 34.0 * lerpf(0.6, 1.0, alpha), _elapsed * 1.4, gold_core, 0.85 * alpha * pulse)
	VFX_ART.draw_optical_flare(_canvas, Vector2(center_x, bot_y), Vector2(88.0, 20.0), 0.0, gold_core, 0.72 * alpha * pulse)

	# Node thu phát nhỏ ở chính giữa đường mạch trên
	_draw_via_node(Vector2(center_x, top_y), 4.5, gold_core, gold_glow, true)

	# 2b. Vẽ các nhánh mạch đối xứng 2 bên trái/phải (s = -1.0 và +1.0)
	for side in [-1.0, 1.0]:
		var s := float(side)

		# --- ĐƯỜNG MẠCH CHÍNH PHÍA DƯỚI (Bottom Main Bus + 45° Step + Branching Via Nodes) ---
		var b_p0 := Vector2(center_x + s * (chip_r * 1.4 + 4.0), bot_y)
		var b_p1 := Vector2(center_x + s * (reach * 0.42), bot_y)
		var b_p2 := Vector2(center_x + s * (reach * 0.42 + 12.0), bot_y + 12.0)
		var b_p3 := Vector2(center_x + s * (reach * 0.78), bot_y + 12.0)
		var b_p4 := Vector2(center_x + s * (reach * 0.78 + 12.0), bot_y)
		var b_p5 := Vector2(center_x + s * reach, bot_y)
		var bot_main_trace := PackedVector2Array([b_p0, b_p1, b_p2, b_p3, b_p4, b_p5])
		_draw_glow_polyline(bot_main_trace, cyan_core, cyan_glow, 2.2, 7.5)
		_draw_circuit_pulse_along(bot_main_trace, pulse_phase, gold_core, cyan_glow)

		# Nhánh mạch phụ song song phía dưới (Sub-trace rẽ nhánh từ b_p1 và b_p3)
		var b_sub1 := PackedVector2Array([
			Vector2(center_x + s * (reach * 0.18), bot_y),
			Vector2(center_x + s * (reach * 0.18 + 9.0), bot_y - 9.0),
			Vector2(center_x + s * (reach * 0.56), bot_y - 9.0)
		])
		_draw_glow_polyline(b_sub1, Color(cyan_core.r, cyan_core.g, cyan_core.b, alpha * 0.85), cyan_glow, 1.5, 5.0)

		var b_sub2 := PackedVector2Array([
			b_p3,
			Vector2(center_x + s * (reach * 0.83), bot_y + 21.0),
			Vector2(center_x + s * (reach * 0.94), bot_y + 21.0)
		])
		_draw_glow_polyline(b_sub2, gold_core, gold_glow, 1.6, 5.5)

		# Các điểm hàn Via Pads phát sáng trên mạch dưới
		_draw_via_node(b_p1, 3.2, cyan_core, cyan_glow, false)
		_draw_via_node(b_p3, 3.5, cyan_core, cyan_glow, false)
		_draw_via_node(b_p5, 5.0, cyan_core, cyan_glow, true)
		_draw_via_node(b_sub1[2], 3.8, gold_core, gold_glow, true)
		_draw_via_node(b_sub2[2], 4.2, gold_core, gold_glow, true)

		# --- ĐƯỜNG MẠCH PHÍA TRÊN (Top Circuit Bus + Stepped Trace + Via Nodes) ---
		var t_p0 := Vector2(center_x + s * 8.0, top_y)
		var t_p1 := Vector2(center_x + s * (reach * 0.34), top_y)
		var t_p2 := Vector2(center_x + s * (reach * 0.34 + 10.0), top_y - 10.0)
		var t_p3 := Vector2(center_x + s * (reach * 0.68), top_y - 10.0)
		var t_p4 := Vector2(center_x + s * (reach * 0.68 + 10.0), top_y)
		var t_p5 := Vector2(center_x + s * (reach * 0.88), top_y)
		var top_main_trace := PackedVector2Array([t_p0, t_p1, t_p2, t_p3, t_p4, t_p5])
		_draw_glow_polyline(top_main_trace, cyan_core, cyan_glow, 2.0, 6.8)
		_draw_circuit_pulse_along(top_main_trace, fmod(pulse_phase + 0.45, 1.0), gold_core, cyan_glow)

		# Nhánh rẽ phía trên
		var t_sub := PackedVector2Array([
			t_p2,
			Vector2(center_x + s * (reach * 0.34 + 18.0), top_y - 18.0),
			Vector2(center_x + s * (reach * 0.52), top_y - 18.0)
		])
		_draw_glow_polyline(t_sub, gold_core, gold_glow, 1.5, 5.0)

		_draw_via_node(t_p1, 3.0, cyan_core, cyan_glow, false)
		_draw_via_node(t_p5, 4.6, cyan_core, cyan_glow, true)
		_draw_via_node(t_sub[2], 3.8, gold_core, gold_glow, true)

		# --- MẠCH NỐI DỌC KẾT NỐI MẠCH TRÊN & MẠCH DƯỚI Ở 2 ĐẦU (Side Interconnect Bracket) ---
		var side_x := center_x + s * (reach + 22.0)
		var bracket := PackedVector2Array([
			Vector2(center_x + s * (reach * 0.88), top_y),
			Vector2(side_x - s * 10.0, top_y),
			Vector2(side_x, top_y + 10.0),
			Vector2(side_x, bot_y - 10.0),
			Vector2(side_x - s * 10.0, bot_y),
			b_p5
		])
		_draw_glow_polyline(bracket, Color(cyan_core.r, cyan_core.g, cyan_core.b, alpha * 0.9), cyan_glow, 1.8, 6.0)
		_draw_via_node(Vector2(side_x, center_y), 4.0, gold_core, gold_glow, true)

	# 3. Text tên khu vực (Hiệu ứng hội tụ Cyber Hologram trong 2s đầu)
	var baseline_y := (center_y + 2.0) if has_sub else (center_y + font_size * 0.34)
	var draw_w := vp_size.x
	var text_x := 0.0

	if blur_px > 0.15:
		var ghost_cyan := Color(0.15, 0.92, 1.0, 0.28 * alpha)
		var ghost_gold := Color(1.0, 0.85, 0.25, 0.22 * alpha)
		_canvas.draw_string(font, Vector2(text_x - blur_px, baseline_y), main_title, HORIZONTAL_ALIGNMENT_CENTER, draw_w, font_size, ghost_cyan)
		_canvas.draw_string(font, Vector2(text_x + blur_px, baseline_y), main_title, HORIZONTAL_ALIGNMENT_CENTER, draw_w, font_size, ghost_gold)
		_canvas.draw_string(font, Vector2(text_x, baseline_y - blur_px * 0.5), main_title, HORIZONTAL_ALIGNMENT_CENTER, draw_w, font_size, ghost_cyan)

	# Hào quang neon cyan ôm quanh chữ + Viền tối + Chữ chính sáng sắc nét
	_canvas.draw_string_outline(
		font,
		Vector2(text_x, baseline_y),
		main_title,
		HORIZONTAL_ALIGNMENT_CENTER,
		draw_w,
		font_size,
		14,
		Color(0.05, 0.78, 1.0, 0.26 * alpha * pulse)
	)
	_canvas.draw_string_outline(
		font,
		Vector2(text_x, baseline_y),
		main_title,
		HORIZONTAL_ALIGNMENT_CENTER,
		draw_w,
		font_size,
		7,
		Color(0.02, 0.05, 0.11, 0.95 * alpha)
	)
	_canvas.draw_string(
		font,
		Vector2(text_x, baseline_y),
		main_title,
		HORIZONTAL_ALIGNMENT_CENTER,
		draw_w,
		font_size,
		Color(0.95, 0.99, 1.0, alpha)
	)

	if has_sub:
		var sub_y := center_y + 30.0
		_canvas.draw_string_outline(
			font,
			Vector2(text_x, sub_y),
			sub_title,
			HORIZONTAL_ALIGNMENT_CENTER,
			draw_w,
			sub_font_size,
			10,
			Color(0.75, 0.25, 1.0, 0.35 * alpha * pulse)
		)
		_canvas.draw_string_outline(
			font,
			Vector2(text_x, sub_y),
			sub_title,
			HORIZONTAL_ALIGNMENT_CENTER,
			draw_w,
			sub_font_size,
			5,
			Color(0.02, 0.01, 0.06, 0.95 * alpha)
		)
		_canvas.draw_string(
			font,
			Vector2(text_x, sub_y),
			sub_title,
			HORIZONTAL_ALIGNMENT_CENTER,
			draw_w,
			sub_font_size,
			Color(0.95, 0.52, 1.0, alpha)
		)

extends Control

## Sam-themed sci-fi Health & Mana/Qi HUD panel.
## Signal-driven: only redraws continuously while damage trail or full-mana pulse is active.

const GOLD_ICON: Texture2D = preload("res://assets/ui/branding/gold_chip.svg")

var current_hp: int = 5
var max_hp: int = 5
var _trail_hp: float = 5.0
var _trail_delay: float = 0.0

var current_qi: float = 0.0
var max_qi: float = 5.0
var gold_total: int = 0

var _pulse_time: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(310, 84)
	size = Vector2(310, 84)
	set_process(false)
	queue_redraw()

func set_health_data(hp_val: int, max_val: int) -> void:
	var prev_hp := current_hp
	current_hp = clampi(hp_val, 0, maxi(max_val, 1))
	max_hp = maxi(max_val, 1)
	if current_hp < prev_hp:
		_trail_hp = maxf(_trail_hp, float(prev_hp))
		_trail_delay = 0.40
		set_process(true)
	elif current_hp >= int(_trail_hp):
		_trail_hp = float(current_hp)
		_trail_delay = 0.0
	queue_redraw()

func set_mana_data(qi_val: float, max_val: float) -> void:
	current_qi = clampf(qi_val, 0.0, maxf(max_val, 1.0))
	max_qi = maxf(max_val, 1.0)
	if current_qi >= max_qi - 0.01:
		set_process(true)
	queue_redraw()

func set_gold_data(total: int) -> void:
	if gold_total == total:
		return
	gold_total = total
	queue_redraw()

func _process(dt: float) -> void:
	var keep_running := false
	if _trail_hp > float(current_hp) + 0.01:
		keep_running = true
		if _trail_delay > 0.0:
			_trail_delay = maxf(0.0, _trail_delay - dt)
		else:
			_trail_hp = move_toward(_trail_hp, float(current_hp), dt * 6.5)
	if current_qi >= max_qi - 0.01:
		keep_running = true
		_pulse_time += dt
	queue_redraw()
	if not keep_running:
		set_process(false)

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var full_mana := current_qi >= max_qi - 0.01
	var pulse := 0.72 + 0.28 * sin(_pulse_time * 5.0) if full_mana else 1.0

	# 1. Sleek sci-fi angled backing plate (matching Sam's dark-navy & silver-cyan armor)
	var plate := PackedVector2Array([
		Vector2(22, 6),
		Vector2(292, 6),
		Vector2(304, 18),
		Vector2(296, 62),
		Vector2(282, 74),
		Vector2(22, 74),
		Vector2(8, 58),
		Vector2(8, 20),
	])
	draw_colored_polygon(plate, Color(0.04, 0.075, 0.14, 0.88))
	draw_polyline(plate + PackedVector2Array([plate[0]]), Color(0.28, 0.72, 0.96, 0.82), 1.8, true)

	# 2. Sam Wing-Core Emblem (Left side — inspired by Sam's winged cyan headpiece)
	var cx := 34.0
	var cy := 38.0
	# Wing accent behind core
	var wing := PackedVector2Array([
		Vector2(cx - 18, cy - 18),
		Vector2(cx + 2, cy - 26),
		Vector2(cx + 12, cy - 12),
		Vector2(cx - 8, cy - 6),
	])
	draw_colored_polygon(wing, Color(0.92, 0.96, 1.0, 0.96))
	draw_polyline(wing + PackedVector2Array([wing[0]]), Color(0.18, 0.56, 0.88, 0.95), 1.5, true)
	# Core ring + glowing cyan center
	draw_circle(Vector2(cx, cy), 17.0, Color(0.92, 0.96, 1.0, 0.98))
	draw_arc(Vector2(cx, cy), 17.0, 0.0, TAU, 24, Color(0.16, 0.54, 0.86, 1.0), 2.2, true)
	draw_circle(Vector2(cx, cy), 11.5, Color(0.06, 0.14, 0.24, 1.0))
	draw_circle(Vector2(cx, cy), 7.8, Color(0.22, 0.84, 1.0, 0.92 * pulse))
	draw_circle(Vector2(cx - 2.0, cy - 2.0), 3.0, Color(0.88, 0.98, 1.0, 0.95))

	# 3. HEALTH BAR (Thanh Máu — coral-red segmented bar with damage trail)
	var bar_x := 62.0
	var hp_y := 15.0
	var bar_w := 188.0
	var hp_h := 18.0
	_draw_angled_bar_bg(Rect2(bar_x, hp_y, bar_w, hp_h), Color(0.07, 0.04, 0.09, 0.95), Color(0.82, 0.92, 1.0, 0.85))

	var hp_ratio := clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
	var trail_ratio := clampf(_trail_hp / float(max_hp), 0.0, 1.0)
	if trail_ratio > hp_ratio + 0.005:
		draw_rect(Rect2(bar_x + 2.0, hp_y + 2.0, (bar_w - 4.0) * trail_ratio, hp_h - 4.0), Color(1.0, 0.86, 0.52, 0.88), true)
	if hp_ratio > 0.0:
		var fill_w := (bar_w - 4.0) * hp_ratio
		draw_rect(Rect2(bar_x + 2.0, hp_y + 2.0, fill_w, hp_h - 4.0), Color(0.96, 0.24, 0.40, 0.98), true)
		# Crisp top highlight sheen
		draw_rect(Rect2(bar_x + 2.0, hp_y + 2.0, fill_w, 4.0), Color(1.0, 0.62, 0.70, 0.75), true)

	# Segment notches matching max_hp hearts
	for i in range(1, max_hp):
		var sx := bar_x + bar_w * (float(i) / float(max_hp))
		draw_line(Vector2(sx, hp_y + 1.0), Vector2(sx, hp_y + hp_h - 1.0), Color(0.05, 0.08, 0.14, 0.85), 2.0)

	if font != null:
		draw_string(font, Vector2(bar_x + bar_w + 8.0, hp_y + 14.0), "%d/%d" % [current_hp, max_hp], HORIZONTAL_ALIGNMENT_LEFT, 48.0, 13, Color(1.0, 0.88, 0.92, 0.98))

	# 4. MANA / QI BAR (Thanh Mana — electric sky-cyan 5-cell energy bar)
	var mp_y := 38.0
	var mp_h := 12.0
	var mp_border := Color(0.55, 0.96, 1.0, 0.98) if full_mana else Color(0.32, 0.74, 0.96, 0.88)
	_draw_angled_bar_bg(Rect2(bar_x, mp_y, bar_w, mp_h), Color(0.03, 0.07, 0.16, 0.95), mp_border)

	var mp_ratio := clampf(current_qi / max_qi, 0.0, 1.0)
	if mp_ratio > 0.0:
		var mfill_w := (bar_w - 4.0) * mp_ratio
		var mp_col := Color(0.35, 0.92, 1.0, 0.98) if full_mana else Color(0.14, 0.68, 0.98, 0.96)
		draw_rect(Rect2(bar_x + 2.0, mp_y + 2.0, mfill_w, mp_h - 4.0), mp_col, true)
		draw_rect(Rect2(bar_x + 2.0, mp_y + 2.0, mfill_w, 3.0), Color(0.78, 0.97, 1.0, 0.82 * pulse), true)

	for i in range(1, int(max_qi)):
		var mx := bar_x + bar_w * (float(i) / max_qi)
		draw_line(Vector2(mx, mp_y + 1.0), Vector2(mx, mp_y + mp_h - 1.0), Color(0.04, 0.09, 0.18, 0.90), 1.8)

	if font != null:
		var mp_txt := "MAX" if full_mana else "%.0f/%.0f" % [floorf(current_qi + 0.001), max_qi]
		var mp_txt_col := Color(0.65, 0.98, 1.0, 1.0) if full_mana else Color(0.74, 0.90, 1.0, 0.92)
		draw_string(font, Vector2(bar_x + bar_w + 8.0, mp_y + 11.0), mp_txt, HORIZONTAL_ALIGNMENT_LEFT, 48.0, 12, mp_txt_col)

	# 5. Gold Chip readout tucked neatly under Mana bar
	var gy := 54.0
	if GOLD_ICON != null:
		draw_texture_rect(GOLD_ICON, Rect2(bar_x, gy, 16.0, 16.0), false)
	if font != null:
		draw_string(font, Vector2(bar_x + 22.0, gy + 13.0), str(gold_total), HORIZONTAL_ALIGNMENT_LEFT, 90.0, 13, Color(1.0, 0.93, 0.58, 0.98))
		if full_mana:
			draw_string(font, Vector2(bar_x + 92.0, gy + 13.0), Loc.t("[F] HỒI MÁU"), HORIZONTAL_ALIGNMENT_LEFT, 120.0, 11, Color(0.50, 0.96, 1.0, 0.95 * pulse))

func _draw_angled_bar_bg(rect: Rect2, fill: Color, border: Color) -> void:
	draw_rect(rect, fill, true)
	draw_rect(rect, border, false, 1.6)

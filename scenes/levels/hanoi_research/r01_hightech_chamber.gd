@tool
extends Node2D

## High-Tech Awakening Chamber at the far right of R01 (x = 6860, y = 1140).
## Uses a crisp pixel-art stasis pod base sprite with an animated cryo-glass canopy
## and cyan orb-impact energy pulse during the opening cutscene.

const CHAMBER_TEXTURE := preload("res://assets/Background/R01/R01_Awakening_Chamber.png")

@export_range(0.0, 1.0, 0.01) var canopy_open: float = 0.0:
	set(value):
		canopy_open = clampf(value, 0.0, 1.0)
		queue_redraw()
		if is_instance_valid(_canopy_overlay):
			_canopy_overlay.queue_redraw()

@export_range(0.0, 1.0, 0.01) var energy_pulse: float = 0.0:
	set(value):
		energy_pulse = clampf(value, 0.0, 1.0)
		queue_redraw()
		if is_instance_valid(_canopy_overlay):
			_canopy_overlay.queue_redraw()

@export var corridor_guides_enabled: bool = true:
	set(value):
		corridor_guides_enabled = value
		queue_redraw()

var _time: float = 0.0
var _redraw_accum: float = 0.0
var _canopy_overlay: Node2D
var _pod_sprite: Sprite2D


class _CanopyOverlay extends Node2D:
	var owner_chamber: Node2D

	func _draw() -> void:
		if not is_instance_valid(owner_chamber):
			return
		var open_t: float = float(owner_chamber.get("canopy_open"))
		var pulse_t: float = float(owner_chamber.get("energy_pulse"))
		var time_t: float = float(owner_chamber.get("_time"))

		# Translucent cryo-glass shield fitted neatly inside the pixel-art arch
		if open_t < 0.99:
			var slide_h: float = lerpf(86.0, 10.0, open_t)
			var top_y: float = -148.0
			var bot_y: float = top_y + slide_h
			var fade: float = 1.0 - open_t * 0.85
			var glass_alpha: float = (0.30 + pulse_t * 0.24) * fade

			var pts := PackedVector2Array([
				Vector2(-86.0, bot_y),
				Vector2(-86.0, top_y + 18.0),
				Vector2(-70.0, top_y),
				Vector2(70.0, top_y),
				Vector2(86.0, top_y + 18.0),
				Vector2(86.0, bot_y),
			])
			draw_colored_polygon(pts, Color(0.28, 0.80, 0.98, glass_alpha))

			# Crisp cyan-white glass rim & lower seal bar
			var rim_col := Color(0.55, 0.94, 1.0, (0.72 + pulse_t * 0.22) * fade)
			draw_polyline(pts, rim_col, 2.0, false)
			draw_line(Vector2(-86.0, bot_y), Vector2(86.0, bot_y), Color(0.84, 0.97, 1.0, 0.82 * fade), 2.5)

			# Diagonal specular glass reflection streaks
			if slide_h > 30.0:
				var refl_col := Color(1.0, 1.0, 1.0, (0.24 + pulse_t * 0.22) * fade)
				draw_line(Vector2(-68.0, top_y + 12.0), Vector2(-34.0, minf(bot_y - 6.0, top_y + 46.0)), refl_col, 4.0)
				draw_line(Vector2(-52.0, top_y + 10.0), Vector2(-28.0, minf(bot_y - 8.0, top_y + 34.0)), refl_col, 2.0)

			# Subtle cyan holographic scanline sweeping horizontally when sealed
			if open_t < 0.75:
				var scan_x := sin(time_t * 1.8) * 68.0
				draw_line(
					Vector2(scan_x, top_y + 4.0),
					Vector2(scan_x, bot_y - 2.0),
					Color(0.45, 0.94, 1.0, (0.30 + pulse_t * 0.35) * (1.0 - open_t)),
					2.0
				)

		# Impact energy glow wave when the blue orb touches Sam
		if pulse_t > 0.01:
			var r := lerpf(18.0, 148.0, 1.0 - pulse_t)
			draw_arc(Vector2(0.0, -76.0), r, 0.0, TAU, 36, Color(0.28, 0.86, 1.0, pulse_t * 0.72), 3.0)
			draw_circle(Vector2(0.0, -76.0), 34.0 * pulse_t, Color(0.45, 0.92, 1.0, pulse_t * 0.42))


func _ready() -> void:
	z_index = -2
	_pod_sprite = Sprite2D.new()
	_pod_sprite.name = "ChamberPodSprite"
	_pod_sprite.texture = CHAMBER_TEXTURE
	_pod_sprite.centered = false
	_pod_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if CHAMBER_TEXTURE != null:
		var sz := CHAMBER_TEXTURE.get_size()
		_pod_sprite.position = Vector2(-sz.x * 0.5, -sz.y)
	add_child(_pod_sprite)

	_canopy_overlay = _CanopyOverlay.new()
	_canopy_overlay.name = "CanopyOverlay"
	_canopy_overlay.z_index = 4
	_canopy_overlay.owner_chamber = self
	add_child(_canopy_overlay)
	queue_redraw()


func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += dt
	var active_anim := energy_pulse > 0.01 or (canopy_open > 0.01 and canopy_open < 0.99)
	if not active_anim:
		_redraw_accum += dt
		var step := 0.12 if OS.has_feature("web") else 0.08
		if _redraw_accum < step:
			return
		_redraw_accum = 0.0
	queue_redraw()
	if is_instance_valid(_canopy_overlay):
		_canopy_overlay.queue_redraw()


func _draw() -> void:
	var glow_breath := 0.78 + 0.22 * sin(_time * 2.4)

	# 1. Subtle overhead skylight shaft beam coming from ceiling opening (y = -740..-160)
	var shaft_col := Color(0.42, 0.82, 0.98, 0.08 + energy_pulse * 0.16)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-62.0, -740.0),
		Vector2(62.0, -740.0),
		Vector2(98.0, -162.0),
		Vector2(-98.0, -162.0),
	]), shaft_col)

	# Sleek white-silver ceiling emitter clamps + twin support cables down to chamber top
	var clamp_fill := Color(0.86, 0.91, 0.96, 0.98)
	var clamp_rim := Color(0.24, 0.56, 0.76, 0.92)
	for side: float in [-1.0, 1.0]:
		var cx: float = side * 66.0
		draw_rect(Rect2(cx - 9.0, -744.0, 18.0, 24.0), clamp_fill, true)
		draw_rect(Rect2(cx - 9.0, -744.0, 18.0, 24.0), clamp_rim, false, 1.5)
		draw_line(Vector2(cx, -720.0), Vector2(cx, -168.0), Color(0.32, 0.54, 0.70, 0.65), 2.5)

	# 2. Subtle floor guide LEDs leading left toward Kien Cun Con
	if corridor_guides_enabled:
		var guide_col := Color(0.18, 0.68, 0.92, 0.52 * glow_breath)
		for step_i in range(1, 5):
			var gx := -float(step_i) * 320.0
			draw_rect(Rect2(gx - 22.0, -3.0, 44.0, 3.0), Color(0.22, 0.52, 0.72, 0.45), true)
			draw_polyline(PackedVector2Array([
				Vector2(gx + 6.0, -9.0),
				Vector2(gx - 6.0, -5.0),
				Vector2(gx + 6.0, -1.0),
			]), guide_col, 1.6, true)

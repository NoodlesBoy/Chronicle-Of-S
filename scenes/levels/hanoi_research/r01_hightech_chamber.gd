@tool
extends Node2D

## High-Tech Awakening Chamber at the far right of R01 (x = 6860, y = 1140).
## Pixel-art stasis pod upgraded with multi-octave volumetric skylight godrays,
## cryogenic nitrogen vapor venting on canopy release, holographic glass scan,
## and painted EMP/star-flare soul-orb impact wave.

const CHAMBER_TEXTURE := preload("res://assets/Background/R01/R01_Awakening_Chamber.png")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const GODRAYS_SHADER := preload("res://scenes/vfx/map1_ultra/shaders/volumetric_godrays.gdshader")

@export_range(0.0, 1.0, 0.01) var canopy_open: float = 0.0:
	set(value):
		canopy_open = clampf(value, 0.0, 1.0)
		_sync_vfx_state()
		queue_redraw()
		if is_instance_valid(_canopy_overlay):
			_canopy_overlay.queue_redraw()

@export_range(0.0, 1.0, 0.01) var energy_pulse: float = 0.0:
	set(value):
		energy_pulse = clampf(value, 0.0, 1.0)
		_sync_vfx_state()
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
var _skylight_mat: ShaderMaterial
var _cryo_vent: GPUParticles2D


const HATCH_ART := preload("res://scenes/vfx/map1_ultra/hatch_art.gd")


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
			var glass_alpha := (0.79 + pulse_t * 0.15) * fade
			var cropped_glass := HATCH_ART.CANOPY
			cropped_glass.size.y *= slide_h / 86.0
			HATCH_ART.draw_part(self, cropped_glass, Rect2(-86.0, top_y, 172.0, slide_h), Color(1, 1, 1, glass_alpha))
			VFX_ART.draw_energy_beam(self, Vector2(-84.0, bot_y), Vector2(84.0, bot_y),
				6.5, Color(0.75, 0.98, 1.0), 0.48 * fade)

			# Soft holographic cyan scan beam sweeping horizontally when sealed
			if open_t < 0.75:
				var scan_x := sin(time_t * 1.8) * 68.0
				VFX_ART.draw_energy_beam(self, Vector2(scan_x, top_y + 4.0), Vector2(scan_x, bot_y - 2.0), 10.0, Color(0.45, 0.95, 1.0), (0.55 + pulse_t * 0.35) * (1.0 - open_t))
				VFX_ART.draw_optical_flare(self, Vector2(scan_x, (top_y + bot_y) * 0.5), Vector2(42.0, 18.0), PI * 0.5, Color(0.70, 0.98, 1.0), 0.45 * (1.0 - open_t))

		# Painted EMP + star-flare energy wave when the soul orb touches Sam
		if pulse_t > 0.01:
			var r := lerpf(24.0, 158.0, 1.0 - pulse_t)
			var core := Vector2(0.0, -78.0)
			VFX_ART.draw_emp_ring(self, core, r, (1.0 - pulse_t) * 2.4, Color(0.36, 0.92, 1.0), pulse_t * 0.88)
			VFX_ART.draw_parry_star(self, core, lerpf(48.0, 132.0, pulse_t), pulse_t * 1.2, Color(0.88, 0.99, 1.0), pulse_t * 0.82)
			VFX_ART.draw_soft_light(self, core, Vector2(180.0, 180.0) * (0.6 + pulse_t * 0.5), Color(0.32, 0.90, 1.0), pulse_t * 0.48)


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

	# Noise-driven volumetric skylight godray shaft (replaces flat trapezoid polygon)
	if not Engine.is_editor_hint():
		var skylight := ColorRect.new()
		skylight.name = "ChamberSkylightGodrays"
		skylight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skylight.position = Vector2(-135.0, -740.0)
		skylight.size = Vector2(270.0, 620.0)
		skylight.z_index = 1
		_skylight_mat = ShaderMaterial.new()
		_skylight_mat.shader = GODRAYS_SHADER
		_skylight_mat.set_shader_parameter("noise_tex", VFX_ART.noise_multi())
		_skylight_mat.set_shader_parameter("ray_tint", Color(0.46, 0.92, 1.0, 1.0))
		_skylight_mat.set_shader_parameter("slant", 0.0)
		_skylight_mat.set_shader_parameter("gain", 0.36)
		skylight.material = _skylight_mat
		add_child(skylight)

		# Cold nitrogen vapor spilling gently from the cryo stasis pod base
		_cryo_vent = VFX_ART.create_mist_emitter(
			18,
			Vector2(105.0, 14.0),
			Vector2(-18.0, -8.0),
			3.4,
			Color(0.72, 0.95, 1.0, 0.30),
			Vector2(0.32, 0.62),
			false
		)
		_cryo_vent.name = "ChamberCryoVent"
		_cryo_vent.position = Vector2(0.0, -14.0)
		_cryo_vent.z_index = 3
		add_child(_cryo_vent)

	_canopy_overlay = _CanopyOverlay.new()
	_canopy_overlay.name = "CanopyOverlay"
	_canopy_overlay.z_index = 4
	_canopy_overlay.owner_chamber = self
	add_child(_canopy_overlay)
	_sync_vfx_state()
	queue_redraw()


func _sync_vfx_state() -> void:
	if _skylight_mat != null:
		_skylight_mat.set_shader_parameter("gain", 0.34 + energy_pulse * 0.42 + (1.0 - canopy_open) * 0.12)
	if is_instance_valid(_cryo_vent):
		_cryo_vent.emitting = true


func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += dt
	var active_anim := energy_pulse > 0.01 or (canopy_open > 0.01 and canopy_open < 0.99)
	if not active_anim:
		_redraw_accum += dt
		var step := 0.16 if OS.has_feature("web") else 0.08
		if _redraw_accum < step:
			return
		_redraw_accum = 0.0
	queue_redraw()
	if is_instance_valid(_canopy_overlay) and (active_anim or not OS.has_feature("web")):
		_canopy_overlay.queue_redraw()


func _draw() -> void:
	var glow_breath := 0.78 + 0.22 * sin(_time * 2.4)

	# Soft cyan light spill pooling around the cryo chamber base
	VFX_ART.draw_optical_flare(self, Vector2(0.0, -6.0), Vector2(310.0, 56.0), 0.0, Color(0.42, 0.92, 1.0), (0.34 + energy_pulse * 0.45) * glow_breath)

	# Sleek white-silver ceiling emitter clamps + twin support cables down to chamber top
	var clamp_fill := Color(0.86, 0.91, 0.96, 0.98)
	var clamp_rim := Color(0.24, 0.56, 0.76, 0.92)
	for side: float in [-1.0, 1.0]:
		var cx: float = side * 66.0
		draw_rect(Rect2(cx - 9.0, -744.0, 18.0, 24.0), clamp_fill, true)
		draw_rect(Rect2(cx - 9.0, -744.0, 18.0, 24.0), clamp_rim, false, 1.5)
		draw_line(Vector2(cx, -720.0), Vector2(cx, -168.0), Color(0.32, 0.54, 0.70, 0.65), 2.5)

	# Subtle floor guide LEDs with soft optical glow leading left toward Kien Cun Con
	if corridor_guides_enabled:
		for step_i in range(1, 5):
			var gx := -float(step_i) * 320.0
			var wave := 0.55 + 0.45 * sin(_time * 3.0 + float(step_i) * 0.9)
			draw_rect(Rect2(gx - 22.0, -3.0, 44.0, 3.0), Color(0.22, 0.52, 0.72, 0.45), true)
			VFX_ART.draw_optical_flare(self, Vector2(gx, -4.0), Vector2(64.0, 18.0), 0.0, Color(0.32, 0.92, 1.0), 0.42 * wave)

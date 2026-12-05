extends CanvasLayer

signal midpoint_reached
signal finished

const DURATION_IN: float = 0.68
const DURATION_HOLD: float = 0.10
const DURATION_OUT: float = 0.58

const VORTEX_SHADER_CODE := """
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform vec2 aspect = vec2(1.7778, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV - vec2(0.5);
	vec2 p = uv * aspect;
	float r = length(p);
	float a = atan(p.y, p.x);

	// Digital quantization of radius and angle for cyber-grid vortex feel
	float r_quant = floor(r * 56.0) / 56.0;
	float swirl_speed = time_sec * 8.5;
	float twist = (1.8 + progress * 4.5) / (r + 0.065);
	float spiral_a = a + twist - swirl_speed;

	// 6 digital spiral arms + concentric data rings sucking into center
	float arms = sin(spiral_a * 6.0) * 0.5 + 0.5;
	float sub_arms = sin(spiral_a * 18.0 - time_sec * 12.0) * 0.5 + 0.5;
	float inward_wave = fract(r_quant * 9.0 + time_sec * 4.2 + sin(spiral_a * 3.0) * 0.15);
	float digital_blocks = step(0.38, hash21( vec2(floor(spiral_a * 12.0), floor(r * 36.0 + time_sec * 18.0)) ));

	// Color palette: Deep abyssal blue -> Ocean neon blue -> Electric cyan -> White-cyan singularity
	vec3 deep_bg = vec3(0.008, 0.035, 0.09);
	vec3 ocean_blue = vec3(0.02, 0.42, 0.88);
	vec3 neon_cyan = vec3(0.08, 0.92, 1.0);
	vec3 core_white = vec3(0.78, 0.99, 1.0);

	float ring_glow = smoothstep(0.15, 0.95, inward_wave) * arms;
	float grid_glow = smoothstep(0.65, 0.98, sub_arms) * digital_blocks * 0.85;
	float center_pull = exp(-r * 6.5) * (0.6 + 0.4 * sin(time_sec * 16.0));

	vec3 col = mix(deep_bg, ocean_blue, clamp(ring_glow * 1.15 + 0.2, 0.0, 1.0));
	col = mix(col, neon_cyan, clamp(grid_glow + pow(ring_glow, 2.2) * 0.85, 0.0, 1.0));
	col = mix(col, core_white, clamp(center_pull + pow(ring_glow, 4.0) * 0.6, 0.0, 1.0));

	// Scanline & digital CRT shimmer
	float scanline = 0.92 + 0.08 * sin(UV.y * 360.0 + time_sec * 20.0);
	col *= scanline;

	// Aperture mask:
	// Phase 0 (sucking in): outer edges Collapse inward toward center until full screen is covered
	// Phase 1 (releasing): the entire vortex sucks into the center singularity point (r -> 0)
	float max_r = 1.12;
	float alpha = 0.0;
	if (phase < 0.5) {
		float edge = mix(max_r, 0.0, pow(progress, 0.85));
		float rim = smoothstep(edge - 0.18, edge + 0.04, r);
		float core_burst = smoothstep(0.32 * (1.0 - progress), 0.0, r) * progress;
		alpha = clamp(rim + core_burst + pow(progress, 1.6), 0.0, 1.0);
	} else {
		// Suck the whole vortex into the center point!
		float shrink_radius = mix(max_r, 0.0, pow(1.0 - progress, 1.15));
		alpha = smoothstep(shrink_radius + 0.08, max(0.0, shrink_radius - 0.06), r);
		// Extra bright neon rim as it implodes into the center
		float implosion_rim = smoothstep(0.09, 0.0, abs(r - shrink_radius)) * progress;
		col = mix(col, core_white, clamp(implosion_rim * 1.3, 0.0, 1.0));
	}

	COLOR = vec4(col, alpha);
}
"""

var shader_rect: ColorRect
var shader_mat: ShaderMaterial
var overlay_canvas: Node2D
var elapsed: float = 0.0
var state: int = 0 # 0 = IN, 1 = HOLD, 2 = OUT
var cur_progress: float = 0.0
var cur_phase: float = 0.0
var particles: Array[Dictionary] = []

class VortexOverlay extends Node2D:
	var controller: CanvasLayer
	func _draw() -> void:
		if controller != null and controller.has_method("_draw_digital_overlay"):
			controller.call("_draw_digital_overlay", self)

func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

static var _cached_vortex_shader: Shader = null

func _ready() -> void:
	shader_rect = ColorRect.new()
	shader_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _cached_vortex_shader == null:
		_cached_vortex_shader = Shader.new()
		_cached_vortex_shader.code = VORTEX_SHADER_CODE
	shader_mat = ShaderMaterial.new()
	shader_mat.shader = _cached_vortex_shader
	shader_rect.material = shader_mat
	add_child(shader_rect)

	overlay_canvas = VortexOverlay.new()
	overlay_canvas.controller = self
	add_child(overlay_canvas)

	_init_particles()
	_update_visuals(0.0, 0.0)

func _init_particles() -> void:
	particles.clear()
	for i in range(56):
		particles.append({
			"base_angle": (TAU / 56.0) * float(i) + sin(float(i) * 2.1) * 0.2,
			"dist_offset": fmod(float(i) * 0.173, 1.0),
			"speed": 1.35 + fmod(float(i) * 0.31, 0.95),
			"size": Vector2(10.0 + float(i % 4) * 5.0, 4.0 + float(i % 3) * 2.0),
			"bright": (i % 3 == 0)
		})

func _process(dt: float) -> void:
	elapsed += dt
	if state == 0:
		var t := clampf(elapsed / DURATION_IN, 0.0, 1.0)
		_update_visuals(t, 0.0)
		if elapsed >= DURATION_IN:
			state = 1
			elapsed = 0.0
			midpoint_reached.emit()
	elif state == 1:
		_update_visuals(1.0, 0.0)
		if elapsed >= DURATION_HOLD:
			state = 2
			elapsed = 0.0
	elif state == 2:
		var t := clampf(1.0 - (elapsed / DURATION_OUT), 0.0, 1.0)
		_update_visuals(t, 1.0)
		if elapsed >= DURATION_OUT:
			finished.emit()
			queue_free()
	if is_instance_valid(overlay_canvas):
		overlay_canvas.queue_redraw()

func _update_visuals(prog: float, phase_val: float) -> void:
	cur_progress = prog
	cur_phase = phase_val
	if shader_mat == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	var aspect_ratio := vp_size.x / maxf(1.0, vp_size.y)
	shader_mat.set_shader_parameter("progress", prog)
	shader_mat.set_shader_parameter("phase", phase_val)
	shader_mat.set_shader_parameter("time_sec", float(Time.get_ticks_msec()) * 0.001)
	shader_mat.set_shader_parameter("aspect", Vector2(aspect_ratio, 1.0))

func _draw_digital_overlay(canvas: Node2D) -> void:
	var vp := get_viewport().get_visible_rect().size
	var center := vp * 0.5
	var max_dist := vp.length() * 0.55
	var time_sec := float(Time.get_ticks_msec()) * 0.001
	var prog: float = cur_progress
	var phase_val: float = cur_phase
	if prog <= 0.02:
		return

	# Draw concentric segmented digital cyber-rings sucking toward center
	var ring_count := 6
	for r_idx in range(ring_count):
		var cycle := fmod(float(r_idx) / float(ring_count) - time_sec * 1.35, 1.0)
		if cycle < 0.0:
			cycle += 1.0
		var radius_limit := max_dist if phase_val < 0.5 else max_dist * pow(prog, 1.1)
		var radius := cycle * radius_limit
		if radius < 8.0:
			continue
		var alpha := sin(cycle * PI) * prog * 0.85
		var ring_col := Color(0.12, 0.94, 1.0, alpha) if r_idx % 2 == 0 else Color(0.04, 0.58, 1.0, alpha * 0.8)
		var segs := 8
		var rot := time_sec * (3.2 if r_idx % 2 == 0 else -2.6) + float(r_idx) * 0.7
		for s in range(segs):
			var a0 := rot + float(s) * (TAU / float(segs))
			var a1 := a0 + (TAU / float(segs)) * 0.55
			canvas.draw_arc(center, radius, a0, a1, 12, ring_col, 2.5)

	# Draw digital data blocks spiraling into the singularity
	for p in particles:
		var raw_d := fmod(float(p["dist_offset"]) - time_sec * float(p["speed"]) * 0.75, 1.0)
		if raw_d < 0.0:
			raw_d += 1.0
		var max_r := max_dist if phase_val < 0.5 else max_dist * prog
		var d := raw_d * max_r
		if d < 4.0:
			continue
		var swirl_angle := float(p["base_angle"]) + time_sec * 4.5 + (1.0 - raw_d) * 6.5
		var pos := center + Vector2.from_angle(swirl_angle) * d
		var alpha := clampf((1.0 - raw_d * 0.6) * prog, 0.0, 1.0)
		var col := Color(0.68, 0.99, 1.0, alpha) if bool(p["bright"]) else Color(0.05, 0.82, 1.0, alpha * 0.9)
		var base_sz: Vector2 = p["size"] as Vector2
		var sz: Vector2 = base_sz * (0.45 + 0.75 * raw_d)
		canvas.draw_set_transform(pos, swirl_angle + PI * 0.5, Vector2.ONE)
		canvas.draw_rect(Rect2(-sz * 0.5, sz), col, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Bright pulsing digital singularity core at center
	var core_r := (18.0 + 8.0 * sin(time_sec * 18.0)) * prog
	canvas.draw_circle(center, core_r * 2.2, Color(0.04, 0.75, 1.0, 0.32 * prog))
	canvas.draw_circle(center, core_r, Color(0.82, 0.99, 1.0, 0.92 * prog))

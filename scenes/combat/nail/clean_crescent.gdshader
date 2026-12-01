shader_type canvas_item;
render_mode unshaded, blend_add;

// A single purpose-built crescent mask. No video atlas or contact line is sampled.
uniform vec4 edge_color : source_color = vec4(0.64, 0.88, 1.0, 1.0);
uniform float progress = 0.0;
uniform int weapon_style = 0;
uniform float sweep_pitch = 0.0;
uniform float swing_sign = 1.0;
uniform vec2 core_size = vec2(145.0, 120.0);
uniform vec2 hand_offset = vec2(8.0, -12.0);
uniform float belly = 0.32;
uniform float halo_gain = 0.18;
uniform float halo_width = 4.0;
uniform float draw_end = 0.24;
uniform float erase_start = 0.40;
uniform float erase_end = 0.94;
varying vec2 stroke_position;

void vertex() { stroke_position = VERTEX; }

void fragment() {
	vec2 p = stroke_position;
	p -= hand_offset;
	p.y -= max(p.x, 0.0) * sweep_pitch;
	p.y *= swing_sign;
	float half_height = max(core_size.y * 0.5, 1.0);
	float y = p.y / half_height;
	float angle = atan(y, p.x / max(core_size.x, 1.0));
	float t = (angle + 1.570796327) / 3.141592654;
	float curve = sqrt(max(0.0, 1.0 - y * y));
	// Slight shear and an uneven inner curvature make the tips feel swept.
	float shear = -y * core_size.x * 0.065;
	float outer = core_size.x * curve + shear;
	float inner = core_size.x * (1.0 - belly) * pow(curve, 1.10) + shear;
	float head = mix(-0.05, 1.06, smoothstep(0.0, draw_end, progress));
	float tail = mix(-0.08, 1.08, smoothstep(erase_start, erase_end, progress));
	float write_mask = 1.0 - smoothstep(head - 0.025, head + 0.008, t);
	float erase_mask = smoothstep(tail - 0.012, tail + 0.035, t);
	float nib = smoothstep(0.0, 0.11, head - t) * smoothstep(0.0, 0.12, t - tail);
	float strip_mask = 1.0;
	if (weapon_style == 1) {
		// A tapered steel sweep and a slight bend from the hooked end.
		strip_mask = smoothstep(0.14, 0.34, t) * (1.0 - smoothstep(0.68, 0.86, t));
		float hook = smoothstep(0.49, 0.74, t) * (1.0 - smoothstep(0.74, 0.87, t));
		outer -= core_size.x * 0.06 * hook;
		inner -= core_size.x * 0.10 * hook;
		nib = smoothstep(0.0, 0.09, head - t) * smoothstep(0.0, 0.13, t - tail) * mix(0.42, 1.0, strip_mask);
		inner = mix(outer, inner, 0.78);
	} else if (weapon_style == 2) {
		nib = smoothstep(0.0, 0.085, head - t) * smoothstep(0.0, 0.14, t - tail);
	}
	float center = (outer + inner) * 0.5;
	float radius = max(0.0, (outer - inner) * 0.5 * nib);
	radius *= mix(1.0, 0.2, smoothstep(erase_start, erase_end, progress));
	float brush_edge = (sin(t * 61.0) + sin(t * 107.0 + 1.3) * 0.4) * 0.16 * curve;
	float distance_to_band = max(abs(p.x - center) - radius + brush_edge, (abs(y) - 1.0) * half_height);
	float aa = max(fwidth(distance_to_band), 0.65);
	float core = 1.0 - smoothstep(-aa, aa, distance_to_band);
	float glow = exp(-max(distance_to_band, 0.0) / max(halo_width, 0.5)) * (1.0 - core) * halo_gain;
	float reveal = write_mask * erase_mask * smoothstep(0.0, 0.045, progress);
	float fade = 1.0 - smoothstep(0.82, 1.0, progress);
	vec3 core_ink = vec3(0.98);
	if (weapon_style == 1) {
		core_ink = mix(vec3(0.38, 0.42, 0.46), vec3(0.98, 0.88, 0.76),
			smoothstep(center - radius, center + max(radius, 0.01), p.x));
	} else if (weapon_style == 2) {
		core_ink = mix(vec3(0.50, 0.80, 1.0), vec3(0.96, 0.99, 1.0),
			smoothstep(center - radius, center + max(radius, 0.01), p.x));
	}
	vec3 light = (core_ink * core + edge_color.rgb * glow) * reveal * fade * strip_mask;
	float opacity = clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0);
	COLOR = vec4(light / max(opacity, 0.0001), opacity);
}

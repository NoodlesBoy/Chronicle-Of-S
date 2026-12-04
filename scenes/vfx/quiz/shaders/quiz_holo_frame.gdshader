shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float fx_time = 0.0;
uniform vec2 rect_size = vec2(840.0, 480.0);
uniform float pad_px = 36.0;
uniform float corner_radius = 14.0;
uniform vec4 primary_color : source_color = vec4(0.32, 0.90, 1.0, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.84, 0.38, 1.0);
uniform float open_progress : hint_range(0.0, 1.0) = 1.0;
uniform float sweep_progress : hint_range(-1.0, 2.0) = -1.0;
uniform float state_flash : hint_range(0.0, 1.0) = 0.0;
uniform float gain : hint_range(0.0, 2.0) = 1.0;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 full_size = rect_size + vec2(pad_px * 2.0);
	vec2 px = UV * full_size - full_size * 0.5;
	vec2 half_box = rect_size * 0.5;
	float d = sd_rounded_box(px, half_box, corner_radius);

	// 1. Soft atmospheric back-bloom outside the panel + crisp luminous rim
	float outer_bloom = exp(-max(d, 0.0) * 0.085) * 0.34;
	float rim_core = exp(-abs(d) * 0.72);
	float rim_halo = exp(-abs(d) * 0.22) * 0.42;

	// Flowing multi-octave energy along the perimeter
	float angle_u = (atan(px.y, px.x) + 3.14159265) / 6.2831853;
	float n_flow = texture(noise_tex, vec2(angle_u * 3.0 - fx_time * 0.24, fx_time * 0.08)).r;
	float n_wisp = texture(noise_tex, vec2(angle_u * 6.0 + fx_time * 0.35, -fx_time * 0.12)).a;
	float border_energy = 0.62 + 0.58 * n_flow + 0.35 * n_wisp;

	// 2. Glowing Taopunk corner energy nodes (bright golden-cyan emphasis near the 4 corners)
	vec2 cdist = abs(px) - (half_box - vec2(18.0));
	float corner_mask = smoothstep(-24.0, 12.0, min(cdist.x, cdist.y));
	float corner_glow = rim_core * corner_mask * 1.15;

	// 3. Subtle diagonal holographic glass sheen across the inside of the panel (very low alpha so text stays crisp)
	float inside_mask = 1.0 - smoothstep(-2.0, 1.0, d);
	float sheen_coord = (px.x * 0.65 + px.y * 0.85) / max(rect_size.x, 1.0);
	float sheen_cycle = fract(fx_time * 0.22) * 2.6 - 0.8;
	float diag_sheen = exp(-pow((sheen_coord - sheen_cycle) * 8.5, 2.0)) * inside_mask * 0.075;
	float top_glass = smoothstep(half_box.y * 0.2, -half_box.y, px.y) * inside_mask * 0.045;
	float micro_grid = (0.5 + 0.5 * sin(px.y * 0.75 - fx_time * 2.5)) * inside_mask * 0.018;

	// 4. Dual counter-racing perimeter comet pulses on submit (sweep_progress 0..1)
	float comet = 0.0;
	if (sweep_progress >= 0.0 && sweep_progress <= 1.0) {
		float a1 = fract(sweep_progress * 1.15);
		float a2 = fract(0.5 + sweep_progress * 1.15);
		float d1 = min(abs(angle_u - a1), 1.0 - abs(angle_u - a1));
		float d2 = min(abs(angle_u - a2), 1.0 - abs(angle_u - a2));
		float head = exp(-d1 * 24.0) + exp(-d2 * 24.0);
		float fade = 1.0 - smoothstep(0.75, 1.0, sweep_progress);
		comet = head * (rim_core * 1.8 + rim_halo * 1.2) * fade;
	}

	// 5. Open-reveal energy surge
	float reveal_pulse = exp(-abs(d) * 0.16) * (1.0 - open_progress) * 1.4;

	vec3 base_col = mix(primary_color.rgb, accent_color.rgb, clamp(corner_mask * 0.68 + n_wisp * 0.25, 0.0, 1.0));
	vec3 col = base_col * (outer_bloom + rim_halo + rim_core * border_energy + reveal_pulse);
	col += mix(accent_color.rgb, vec3(1.0), 0.55) * (corner_glow + comet * 1.35);
	col += primary_color.rgb * (diag_sheen + top_glass + micro_grid);
	col += mix(primary_color.rgb, vec3(1.0), 0.35) * inside_mask * state_flash * 0.16;

	float alpha = clamp((outer_bloom + rim_halo + rim_core + corner_glow + comet + diag_sheen + top_glass + state_flash * 0.18 + reveal_pulse) * gain * open_progress, 0.0, 1.0);
	COLOR = vec4(col * gain * open_progress, alpha);
}

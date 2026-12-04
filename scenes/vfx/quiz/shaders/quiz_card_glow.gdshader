shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float fx_time = 0.0;
uniform vec2 card_size = vec2(360.0, 56.0);
uniform float pad_px = 18.0;
uniform float corner_radius = 9.0;
uniform vec4 border_color : source_color = vec4(1.0, 0.85, 0.38, 1.0);
uniform vec4 glow_color : source_color = vec4(0.32, 0.92, 1.0, 1.0);
uniform float sheen_progress : hint_range(-1.0, 2.0) = 0.5;
uniform float pulse_boost : hint_range(0.0, 2.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.5) = 0.85;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 full_size = card_size + vec2(pad_px * 2.0);
	vec2 px = UV * full_size - full_size * 0.5;
	vec2 half_box = card_size * 0.5;
	float d = sd_rounded_box(px, half_box, corner_radius);

	float n = texture(noise_tex, UV * vec2(2.4, 1.4) + vec2(fx_time * 0.25, -fx_time * 0.16)).r;
	float inside_mask = 1.0 - smoothstep(-1.5, 1.0, d);

	// Soft external glow + crisp double-energy rim
	float outer_glow = exp(-max(d, 0.0) * 0.16) * (0.38 + 0.18 * sin(fx_time * 4.5));
	float rim = exp(-abs(d) * 0.88) * (0.85 + 0.45 * n);

	// Glowing left/right accent notches so the active option reads instantaneously
	float edge_x = smoothstep(half_box.x - 22.0, half_box.x - 2.0, abs(px.x));
	float edge_y = 1.0 - smoothstep(half_box.y * 0.45, half_box.y * 0.92, abs(px.y));
	float side_pip = rim * edge_x * edge_y * 1.35;

	// Diagonal holographic light sweep across the card on focus/submit (subtle interior so text stays crisp)
	float sweep_u = (px.x / max(card_size.x, 1.0)) + 0.5 + (px.y / max(card_size.y, 1.0)) * 0.22;
	float sheen = exp(-pow((sweep_u - sheen_progress) * 8.0, 2.0)) * inside_mask * 0.20;
	float inner_tint = inside_mask * (0.025 + pulse_boost * 0.065);

	vec3 col = mix(glow_color.rgb, border_color.rgb, clamp(rim * 0.72 + edge_x * 0.35, 0.0, 1.0)) * (outer_glow + rim + inner_tint);
	col += mix(border_color.rgb, vec3(1.0), 0.65) * (side_pip + sheen);

	float alpha = clamp((outer_glow + rim + side_pip + sheen + inner_tint) * opacity, 0.0, 1.0);
	COLOR = vec4(col * opacity, alpha);
}

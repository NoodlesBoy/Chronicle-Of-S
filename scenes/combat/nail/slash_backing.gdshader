shader_type canvas_item;
render_mode unshaded, blend_mix;

// Paired saturated ink-shadow / kinetic smear backing layer (BLEND_MODE_MIX).
// Renders directly underneath clean_crescent.gdshader (BLEND_MODE_ADD) so Crowbar crimson-steel
// and Sword cobalt-indigo slashes pop with razor contrast against both dark walls and bright platforms.
uniform sampler2D slash_art : source_color, filter_linear, repeat_disable;
uniform sampler2D brush_grain : filter_linear, repeat_enable;
uniform sampler2D noise_map : filter_linear, repeat_enable;

uniform vec4 ink_dark : source_color = vec4(0.06, 0.14, 0.42, 1.0);
uniform vec4 ink_mid : source_color = vec4(0.05, 0.52, 0.92, 1.0);
uniform float progress = 0.0;
uniform int attack_mode = 0;
uniform float sweep_pitch = 0.0;
uniform float swing_sign = 1.0;
uniform vec2 core_size = vec2(145.0, 120.0);
uniform vec2 hand_offset = vec2(8.0, -12.0);
uniform float draw_end = 0.22;
uniform float erase_start = 0.36;
uniform float erase_end = 0.94;
uniform float backing_alpha = 0.72;
uniform float erode_strength = 0.72;

varying vec2 stroke_position;

void vertex() {
	stroke_position = VERTEX;
}

vec4 sample_art_safe(vec2 uv) {
	float in_bounds = step(0.002, uv.x) * step(uv.x, 0.998) * step(0.002, uv.y) * step(uv.y, 0.998);
	return texture(slash_art, clamp(uv, vec2(0.002), vec2(0.998))) * in_bounds;
}

void fragment() {
	vec2 p = stroke_position - hand_offset;
	p.y -= max(p.x, 0.0) * sweep_pitch;
	p.y *= swing_sign;

	float release_in = smoothstep(0.0, 0.035, progress);
	float tail_out = 1.0 - smoothstep(0.80, 0.98, progress);

	if (attack_mode == 1) {
		float stretch_x = mix(0.26, 1.06, smoothstep(0.0, max(draw_end, 0.06), progress));
		float height_env = mix(1.16, 0.62, smoothstep(erase_start, erase_end, progress));
		vec2 uv = vec2(p.x / max(core_size.x * stretch_x, 1.0), p.y / max(core_size.y * height_env, 1.0) + 0.5);
		vec4 grain = texture(brush_grain, vec2(uv.x * 1.9 - progress * 2.4, uv.y * 1.4));
		vec4 n_tex = texture(noise_map, vec2(uv.x * 1.6 - progress * 1.9, uv.y * 1.6 + 0.17));
		vec4 art = sample_art_safe(uv);
		float head_x = mix(0.18, 1.15, smoothstep(0.0, max(draw_end, 0.08), progress));
		float write_m = 1.0 - smoothstep(head_x - 0.14, head_x + 0.02, uv.x);
		float wipe_x = mix(-0.18, 1.18, smoothstep(erase_start, erase_end, progress));
		float erode_n = grain.b * 0.34 + n_tex.g * 0.18;
		float erase_m = smoothstep(wipe_x - 0.18, wipe_x + 0.10, uv.x + erode_n * erode_strength);
		float luma = dot(art.rgb, vec3(0.299, 0.587, 0.114));
		vec3 col = mix(ink_dark.rgb, ink_mid.rgb, smoothstep(0.15, 0.85, luma));
		float a = smoothstep(0.04, 0.52, art.a) * backing_alpha * write_m * erase_m * release_in * tail_out;
		COLOR = vec4(col, a);
	} else {
		vec2 art_uv = vec2(
			0.30 + (p.x / max(core_size.x, 1.0)) * 0.62,
			0.50 + (p.y / max(core_size.y, 1.0)) * 0.86
		);
		vec2 rel = art_uv - vec2(0.32, 0.50);
		float arc_ang = atan(rel.y, rel.x);
		float t = clamp((arc_ang + 2.10) / 4.20, 0.0, 1.0);
		float r_norm = clamp(length(rel) / 0.62, 0.0, 1.4);

		vec4 grain = texture(brush_grain, vec2(t * 2.2 - progress * 0.85, r_norm * 1.65));
		vec4 n_tex = texture(noise_map, vec2(t * 1.7 - progress * 0.55, r_norm * 1.4 + 0.23));
		float decay_t = smoothstep(erase_start, 1.0, progress);
		vec4 art = sample_art_safe(art_uv);

		float head = mix(0.02, 1.18, smoothstep(0.0, max(draw_end, 0.06), progress));
		float write_mask = 1.0 - smoothstep(head - 0.085, head + 0.015, t + (grain.g - 0.5) * 0.095);
		float tail = mix(-0.14, 1.18, smoothstep(erase_start, erase_end, progress));
		float bristle_erode = (grain.b * 0.26 + grain.r * 0.14 + n_tex.g * 0.10) * erode_strength;
		float erase_mask = smoothstep(tail - 0.12, tail + 0.08, t + bristle_erode);
		float late_shatter = smoothstep(decay_t * 0.72 - 0.12, decay_t * 0.72 + 0.22, grain.r * 0.55 + grain.b * 0.45);
		float dissolve = erase_mask * mix(1.0, late_shatter, decay_t * 0.82);

		float luma = dot(art.rgb, vec3(0.299, 0.587, 0.114));
		// Deep rich ink/smear tone underneath, brightening smoothly toward the outer leading edge
		vec3 col = mix(ink_dark.rgb, mix(ink_mid.rgb, art.rgb, 0.55), smoothstep(0.12, 0.82, luma));
		float a = smoothstep(0.05, 0.50, art.a) * backing_alpha * write_mask * dissolve * release_in * tail_out;
		COLOR = vec4(col, a);
	}
}

shader_type canvas_item;
render_mode unshaded, blend_add;

// Studio-grade painted + noise-eroded 2D slash & sonic pierce additive core pass.
// Paired with slash_backing.gdshader (blend_mix) for Nine Sols / Hades / Katana ZERO contrast.
uniform sampler2D slash_art : source_color, filter_linear, repeat_disable;
uniform sampler2D brush_grain : filter_linear, repeat_enable;
uniform sampler2D noise_map : filter_linear, repeat_enable;

uniform vec4 edge_color : source_color = vec4(0.35, 0.88, 1.0, 1.0);
uniform vec4 core_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float progress = 0.0;
uniform int weapon_style = 0;
uniform int attack_mode = 0; // 0 = Crescent Slash, 1 = Horizontal Sonic Pierce
uniform float sweep_pitch = 0.0;
uniform float swing_sign = 1.0;
uniform vec2 core_size = vec2(145.0, 120.0);
uniform vec2 hand_offset = vec2(8.0, -12.0);
uniform float belly = 0.32;
uniform float halo_gain = 0.22;
uniform float halo_width = 4.0;
uniform float draw_end = 0.22;
uniform float erase_start = 0.36;
uniform float erase_end = 0.94;
uniform float intensity = 1.25;
uniform float erode_strength = 0.72;
uniform float chromatic_split = 0.0;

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
	float tail_out = 1.0 - smoothstep(0.84, 1.0, progress);

	if (attack_mode == 1) {
		// === MODE 1: S-BEAM SONIC PIERCE LANCE (Sword Charged Attack) ===
		float stretch_x = mix(0.26, 1.06, smoothstep(0.0, max(draw_end, 0.06), progress));
		float height_env = mix(1.12, 0.56, smoothstep(erase_start, erase_end, progress));
		float inv_w = 1.0 / max(core_size.x * stretch_x, 1.0);
		float inv_h = 1.0 / max(core_size.y * height_env, 1.0);
		vec2 uv = vec2(p.x * inv_w, p.y * inv_h + 0.5);

		// Flowing supersonic plasma texture along the thrust axis
		vec2 flow_uv = vec2(uv.x * 1.9 - progress * 2.4, uv.y * 1.4);
		vec4 grain = texture(brush_grain, flow_uv);
		vec4 n_tex = texture(noise_map, vec2(uv.x * 1.6 - progress * 1.9, uv.y * 1.6 + 0.17));

		// Subtle refractive turbulence on the outer vortex ribbons
		float center_dist = abs(uv.y - 0.5) * 2.0;
		vec2 warp = vec2((n_tex.r - 0.5) * 0.025, (n_tex.g - 0.5) * 0.032) * smoothstep(0.08, 0.75, center_dist);
		vec2 suv = uv + warp;

		vec4 art = sample_art_safe(suv);
		// Subtle chromatic micro-fringe for Nine Sols / Katana ZERO punch
		if (chromatic_split > 0.0005) {
			float ca = chromatic_split * (1.0 - smoothstep(0.0, 0.65, progress));
			vec4 art_r = sample_art_safe(suv + vec2(ca, 0.0));
			vec4 art_b = sample_art_safe(suv - vec2(ca * 1.35, 0.0));
			art.r = mix(art.r, art_r.r, 0.45);
			art.b = mix(art.b, art_b.b, 0.55);
		}

		// Rapid horizontal spearhead reveal + trailing plasma shatter dissolve
		float head_x = mix(0.18, 1.15, smoothstep(0.0, max(draw_end, 0.08), progress));
		float write_m = 1.0 - smoothstep(head_x - 0.14, head_x + 0.02, uv.x);
		float wipe_x = mix(-0.18, 1.18, smoothstep(erase_start, erase_end, progress));
		float erode_n = grain.b * 0.34 + n_tex.g * 0.18;
		float luma = dot(art.rgb, vec3(0.299, 0.587, 0.114));
		// Keep the blazing center spear-needle alive slightly longer than outer shock-cones
		float core_hold = smoothstep(0.75, 0.98, luma) * (1.0 - smoothstep(0.0, 0.22, center_dist)) * 0.22;
		float erase_m = smoothstep(wipe_x - 0.18, wipe_x + 0.10, uv.x + erode_n * erode_strength + core_hold);

		// Live supersonic vortex shimmer & white-hot razor needle boost along center axis
		float vortex_shimmer = 0.86 + 0.34 * grain.a;
		float needle = exp(-pow(abs(p.y) / max(3.2 * (1.0 - progress * 0.55), 0.7), 2.0))
			* smoothstep(0.0, 0.10, uv.x) * (1.0 - smoothstep(0.88, 0.99, uv.x))
			* (1.0 - smoothstep(0.58, 0.96, progress));
		float impact_flash = 1.0 + 0.28 * (1.0 - smoothstep(0.0, 0.26, progress));

		vec3 painted = art.rgb * art.a * core_tint.rgb * vortex_shimmer * intensity * impact_flash;
		vec3 needle_light = mix(edge_color.rgb, vec3(1.0), 0.78) * needle * 0.95 * write_m;
		vec3 light = (painted * write_m * erase_m + needle_light * erase_m) * release_in * tail_out;

		float opacity = clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0);
		COLOR = vec4(light / max(opacity, 0.0001), opacity);
	} else {
		// === MODE 0: PAINTED CALLIGRAPHIC CRESCENT SLASH (Crowbar / Sword / Default) ===
		// Normalized crescent framing: pivot at u=0.30 (p.x=0), right apex at u=0.92 (p.x=core_size.x)
		vec2 art_uv = vec2(
			0.30 + (p.x / max(core_size.x, 1.0)) * 0.62,
			0.50 + (p.y / max(core_size.y, 1.0)) * 0.86
		);

		// Polar arc coordinates around the crescent's sweep center
		vec2 rel = art_uv - vec2(0.32, 0.50);
		float arc_ang = atan(rel.y, rel.x); // -PI/2 (top) -> 0 (front apex) -> +PI/2 (bottom)
		float t = clamp((arc_ang + 2.10) / 4.20, 0.0, 1.0);
		float r_norm = clamp(length(rel) / 0.62, 0.0, 1.4);

		// Sample seamless polar brush bristles, kinetic speed-lines, and Worley/FBM erosion
		vec2 polar_uv = vec2(t * 2.2 - progress * 0.85, r_norm * 1.65);
		vec4 grain = texture(brush_grain, polar_uv);
		vec4 n_tex = texture(noise_map, vec2(t * 1.7 - progress * 0.55, r_norm * 1.4 + 0.23));

		// Subtle kinetic drag warp along the trailing half as the slash evaporates
		float decay_t = smoothstep(erase_start, 1.0, progress);
		vec2 tangent = normalize(vec2(-rel.y, rel.x) + vec2(0.0001));
		vec2 radial_dir = normalize(rel + vec2(0.0001));
		vec2 uv_sample = art_uv
			- tangent * (grain.g - 0.5) * 0.016 * (0.4 + decay_t)
			+ radial_dir * (n_tex.r - 0.5) * 0.012 * decay_t;

		vec4 art = sample_art_safe(uv_sample);
		if (chromatic_split > 0.0005) {
			float ca = chromatic_split * (1.0 - smoothstep(0.0, 0.55, progress));
			vec4 art_r = sample_art_safe(uv_sample + tangent * ca);
			vec4 art_b = sample_art_safe(uv_sample - tangent * ca * 1.3);
			art.r = mix(art.r, art_r.r, 0.42);
			art.b = mix(art.b, art_b.b, 0.52);
		}

		// Snappy whip draw-in along arc angle (perturbed by speed-lines for razor anime motion)
		float head = mix(0.02, 1.18, smoothstep(0.0, max(draw_end, 0.06), progress));
		float lead_jitter = (grain.g - 0.5) * 0.095;
		float write_mask = 1.0 - smoothstep(head - 0.085, head + 0.015, t + lead_jitter);

		// Organic calligraphic dry-brush / plasma erosion from tail to tip
		float tail = mix(-0.14, 1.18, smoothstep(erase_start, erase_end, progress));
		float luma = dot(art.rgb, vec3(0.299, 0.587, 0.114));
		float hot_edge_hold = smoothstep(0.72, 0.98, luma) * 0.16;
		float bristle_erode = (grain.b * 0.26 + grain.r * 0.14 + n_tex.g * 0.10) * erode_strength;
		float erase_mask = smoothstep(tail - 0.12, tail + 0.08, t + bristle_erode + hot_edge_hold);

		// Additional radial bristle carving during late decay so the arc fractures into fine ribbons
		float late_shatter = smoothstep(decay_t * 0.72 - 0.12, decay_t * 0.72 + 0.22,
			grain.r * 0.55 + grain.b * 0.45 + hot_edge_hold * 1.6);
		float dissolve = erase_mask * mix(1.0, late_shatter, decay_t * 0.78);

		// Living motion sheen traveling along the blade edge + restrained peak frame burst
		float sheen_band = exp(-pow((t - clamp(head - 0.07, 0.0, 1.0)) / 0.11, 2.0));
		float peak_burst = 1.0 + 0.22 * (1.0 - smoothstep(0.0, 0.26, progress));
		float fiber_tex = mix(0.82, 1.18, grain.r * 0.62 + grain.g * 0.38);

		vec3 paint_rgb = art.rgb;
		if (weapon_style == 0) {
			// Unarmed / default clean silver-ice tint for unit tests & VFXStudio
			paint_rgb = mix(edge_color.rgb, vec3(0.98, 0.99, 1.0), smoothstep(0.35, 0.92, luma));
		}

		// Additive energy pass focuses on luminous body + blazing white-hot leading edge without blowing out dark brushwork
		vec3 body_light = paint_rgb * core_tint.rgb * art.a * fiber_tex * intensity * peak_burst;
		// Traveling hot razor glint right at the sweeping front edge
		vec3 lead_spark = mix(edge_color.rgb, vec3(1.0), 0.74) * art.a * sheen_band * (0.32 + halo_gain * 0.95);
		// Soft outer edge halo glow
		vec3 rim_glow = edge_color.rgb * pow(art.a, 0.75) * halo_gain * (0.42 + 0.35 * n_tex.r);

		vec3 light = (body_light + lead_spark + rim_glow) * write_mask * dissolve * release_in * tail_out;
		float opacity = clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0);
		COLOR = vec4(light / max(opacity, 0.0001), opacity);
	}
}

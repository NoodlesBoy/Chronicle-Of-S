shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float fx_time = 0.0;
uniform float mode = 1.0; // +1.0 = Correct checkmark seal, -1.0 = Wrong fault cross seal
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float alpha_mult : hint_range(0.0, 1.5) = 1.0;
uniform vec4 seal_color : source_color = vec4(0.36, 1.0, 0.72, 1.0);

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_hexagon(vec2 p, float r) {
	const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
	p = abs(p);
	p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
	p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
	return length(p) * sign(p.y);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0; // -1..1
	float r = length(p);
	float ang = atan(p.y, p.x);
	float n = texture(noise_tex, UV * 2.2 + vec2(fx_time * 0.2, -fx_time * 0.16)).r;

	// Outer volumetric halo + crisp rotating segmented cyber-ring + hexagonal seal frame
	float halo = exp(-r * 2.75) * (0.48 + 0.18 * sin(fx_time * 5.0));
	float hex_d = abs(sd_hexagon(p, 0.62));
	float hex_rim = exp(-hex_d * 24.0) * (0.85 + 0.25 * n);
	float seg_ring = exp(-abs(r - 0.80) * 32.0) * smoothstep(-0.15, 0.2, sin(ang * 3.0 + fx_time * 2.6 * mode));

	// Crisp animated SDF checkmark (mode > 0) or fault cross (mode < 0)
	float icon_d = 10.0;
	if (mode > 0.0) {
		float s1 = clamp(reveal * 2.2, 0.0, 1.0);
		float s2 = clamp((reveal - 0.35) * 1.8, 0.0, 1.0);
		vec2 a = vec2(-0.32, 0.02);
		vec2 b = vec2(-0.07, 0.26);
		vec2 c = vec2(0.36, -0.26);
		if (s1 > 0.01) {
			icon_d = min(icon_d, sd_segment(p, a, mix(a, b, s1)));
		}
		if (s2 > 0.01) {
			icon_d = min(icon_d, sd_segment(p, b, mix(b, c, s2)));
		}
	} else {
		float s1 = clamp(reveal * 2.0, 0.0, 1.0);
		float s2 = clamp((reveal - 0.35) * 2.0, 0.0, 1.0);
		vec2 a1 = vec2(-0.26, -0.26);
		vec2 b1 = vec2(0.26, 0.26);
		vec2 a2 = vec2(-0.26, 0.26);
		vec2 b2 = vec2(0.26, -0.26);
		if (s1 > 0.01) {
			icon_d = min(icon_d, sd_segment(p, a1, mix(a1, b1, s1)));
		}
		if (s2 > 0.01) {
			icon_d = min(icon_d, sd_segment(p, a2, mix(a2, b2, s2)));
		}
	}

	float icon_core = smoothstep(0.085, 0.038, icon_d);
	float icon_glow = exp(-icon_d * 10.5) * 0.65;

	vec3 col = seal_color.rgb * (halo + hex_rim + seg_ring * 0.85 + icon_glow);
	col += mix(seal_color.rgb, vec3(1.0), 0.78) * icon_core * 1.35;
	float alpha = clamp((halo + hex_rim + seg_ring * 0.75 + icon_glow + icon_core) * alpha_mult, 0.0, 1.0);
	COLOR = vec4(col * alpha_mult, alpha);
}

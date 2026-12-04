shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 center_uv = vec2(0.5, 0.5);
uniform float aspect = 1.7777;
uniform float radius = 0.0;
uniform float thickness = 0.038;
uniform float warp_strength = 0.016;
uniform float chroma_split = 0.008;
uniform float ring_glow = 0.22;
uniform vec4 ring_tint : source_color = vec4(0.58, 0.96, 1.0, 1.0);
uniform float contrast_dim = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 delta = uv - center_uv;
	delta.x *= aspect;

	float n = texture(noise_tex, uv * 2.6 + vec2(TIME * 0.18, -TIME * 0.14)).r;
	float dist = length(delta) + (n - 0.5) * thickness * 0.28;
	vec2 dir = length(delta) > 0.0001 ? normalize(delta) : vec2(1.0, 0.0);
	dir.x /= max(aspect, 0.001);

	float band = 0.0;
	float rim_line = 0.0;
	if (radius > 0.001 && thickness > 0.001) {
		float inner = smoothstep(radius - thickness, radius, dist);
		float outer = 1.0 - smoothstep(radius, radius + thickness * 0.35, dist);
		band = pow(clamp(inner * outer * 4.0, 0.0, 1.0), 1.6);
		rim_line = exp(-abs(dist - radius) / max(thickness * 0.22, 0.002));
	}

	vec2 warp = dir * band * warp_strength * (0.8 + 0.4 * n);
	float split = band * chroma_split;

	float r = texture(screen_tex, clamp(uv - warp + dir * split, vec2(0.001), vec2(0.999))).r;
	float g = texture(screen_tex, clamp(uv - warp, vec2(0.001), vec2(0.999))).g;
	float b = texture(screen_tex, clamp(uv - warp - dir * split, vec2(0.001), vec2(0.999))).b;
	vec3 col = vec3(r, g, b);

	if (contrast_dim > 0.001) {
		float focus_mask = smoothstep(0.05, 0.38, length(delta));
		col *= mix(1.08, 0.28, contrast_dim * focus_mask);
	}

	float wisp = texture(noise_tex, uv * 4.0 - dir * TIME * 0.45).a;
	col += ring_tint.rgb * (rim_line * 0.85 + band * 0.30) * ring_glow * (0.7 + 0.5 * wisp);
	COLOR = vec4(col, 1.0);
}

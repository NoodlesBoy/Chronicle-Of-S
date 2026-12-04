shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 reflection_tint : source_color = vec4(0.58, 0.88, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 0.5) = 0.16;
uniform float roughness : hint_range(0.0, 0.08) = 0.022;

void fragment() {
	// Brushed horizontal lab steel micro-grooves
	float groove = texture(noise_tex, vec2(UV.x * 0.6, UV.y * 8.5)).g - 0.5;
	vec2 r_uv = clamp(UV + vec2(groove * roughness, 0.0), vec2(0.002), vec2(0.998));
	vec4 sample_col = texture(TEXTURE, r_uv);

	// Vertical fade away from floor contact line (top of flipped sprite = UV.y near 1.0)
	float depth_fade = pow(clamp(UV.y, 0.0, 1.0), 1.65);
	float brushed_band = 0.82 + 0.18 * sin(UV.y * 90.0);
	vec3 col = mix(sample_col.rgb, reflection_tint.rgb, 0.42) * brushed_band;
	COLOR = vec4(col, sample_col.a * opacity * depth_fade);
}

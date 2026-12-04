shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 ray_tint : source_color = vec4(0.52, 0.90, 1.0, 1.0);
uniform float gain : hint_range(0.0, 2.0) = 0.24;
uniform float slant : hint_range(-0.8, 0.8) = 0.22;
uniform float speed : hint_range(0.0, 2.0) = 0.08;
uniform float beam_softness : hint_range(0.05, 0.5) = 0.24;

void fragment() {
	vec2 uv = UV;
	float skewed_x = uv.x - (uv.y - 0.5) * slant;

	// Dual-octave counter-drifting FBM + Ridged noise from baked 512x512 multi-noise texture
	float n1 = texture(noise_tex, vec2(skewed_x * 1.6 + TIME * speed * 0.35, uv.y * 0.45 - TIME * speed)).r;
	float n2 = texture(noise_tex, vec2(skewed_x * 3.1 - TIME * speed * 0.22, uv.y * 0.80 - TIME * speed * 0.65)).a;
	float streaks = pow(clamp(n1 * 0.62 + n2 * 0.52, 0.0, 1.0), 1.85);

	// Soft bell-curve horizontal mask + smooth top/bottom atmospheric falloff (zero hard polygon edges)
	float edge_x = smoothstep(0.0, beam_softness, uv.x) * (1.0 - smoothstep(1.0 - beam_softness, 1.0, uv.x));
	float fade_y = smoothstep(0.0, 0.14, uv.y) * pow(1.0 - smoothstep(0.18, 1.0, uv.y), 1.35);

	float core_boost = exp(-pow((skewed_x - 0.5) * 3.1, 2.0)) * 0.45;
	float intensity = (streaks * 0.85 + core_boost) * edge_x * fade_y * gain;
	vec3 col = mix(ray_tint.rgb, vec3(0.92, 0.98, 1.0), clamp(streaks * 0.45, 0.0, 0.5));
	COLOR = vec4(col, clamp(intensity, 0.0, 1.0));
}

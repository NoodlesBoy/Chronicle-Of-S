shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.88, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.48, 0.12, 1.0);
uniform vec4 outer_color : source_color = vec4(0.95, 0.16, 0.06, 1.0);
uniform float energy : hint_range(0.0, 3.0) = 1.25;
uniform float scroll_speed = 3.8;
uniform float turbulence = 0.22;

void fragment() {
	vec2 uv = UV;
	float n_fast = texture(noise_tex, vec2(uv.x * 2.4 - TIME * scroll_speed, uv.y * 1.5 + TIME * 0.6)).r;
	float n_ridge = texture(noise_tex, vec2(uv.x * 4.2 - TIME * scroll_speed * 1.45, uv.y * 2.2 - TIME * 0.8)).a;

	float center_dist = abs(uv.y - 0.5 + (n_fast - 0.5) * turbulence);
	float end_taper = smoothstep(0.0, 0.04, uv.x) * (1.0 - smoothstep(0.94, 1.0, uv.x));

	float outer_glow = exp(-center_dist * 5.2) * (0.65 + 0.35 * n_fast);
	float plasma_sheath = exp(-center_dist * 13.5) * (0.68 + 0.55 * n_ridge);
	float white_core = exp(-center_dist * 34.0);

	vec3 col = outer_color.rgb * outer_glow * 0.65
		+ mid_color.rgb * plasma_sheath * 1.05
		+ core_color.rgb * white_core * 1.35;
	float alpha = clamp((outer_glow * 0.45 + plasma_sheath * 0.85 + white_core) * end_taper * energy, 0.0, 1.0);
	COLOR = vec4(col, alpha);
}

shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 shield_color : source_color = vec4(0.28, 0.95, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.86, 1.0, 0.96, 1.0);
uniform float damage_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float gain : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec2 uv = UV;
	float cell = texture(noise_tex, uv * vec2(1.4, 3.6) + vec2(TIME * 0.14, -TIME * 0.38)).b;
	float wisp = texture(noise_tex, uv * vec2(2.2, 5.2) + vec2(-TIME * 0.18, TIME * 0.55)).a;
	float fbm = texture(noise_tex, uv * vec2(1.8, 2.8) + vec2(0.0, -TIME * 0.28)).r;

	// Fresnel-like bright side edges + top/bottom electrode contact hotspots
	float edge_x = pow(abs(uv.x - 0.5) * 2.0, 2.2);
	float edge_y = pow(abs(uv.y - 0.5) * 2.0, 3.2);
	float scan = exp(-abs(fract(uv.y * 2.0 - TIME * 0.52) - 0.5) * 14.0) * 0.55;
	float grid = smoothstep(0.62, 0.88, cell) * 0.65;
	float pulse = 0.82 + 0.18 * sin(TIME * 6.0 + uv.y * 8.0);

	// Damage stress fractures glow hot amber-red when barrier takes hits
	float crack = smoothstep(0.76 - damage_ratio * 0.25, 0.95, wisp) * damage_ratio * 1.4;
	vec3 dmg_tint = vec3(1.0, 0.42, 0.22);

	float energy = (0.18 + grid * 0.52 + fbm * 0.26 + edge_x * 0.82 + edge_y * 0.95 + scan) * pulse;
	vec3 col = mix(shield_color.rgb, core_color.rgb, clamp(edge_x * 0.55 + edge_y * 0.65 + scan * 0.5, 0.0, 0.85)) * energy;
	col += dmg_tint * crack;

	float soft_bounds = smoothstep(0.0, 0.06, uv.x) * (1.0 - smoothstep(0.94, 1.0, uv.x));
	float alpha = clamp((energy * 0.62 + crack * 0.55) * soft_bounds * gain, 0.0, 1.0);
	COLOR = vec4(col * gain, alpha);
}

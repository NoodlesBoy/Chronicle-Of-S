shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float strength : hint_range(0.0, 0.03) = 0.0055;
uniform float rise_speed = 0.42;
uniform vec4 tint_add : source_color = vec4(0.45, 0.88, 1.0, 0.06);

void fragment() {
	float edge_x = smoothstep(0.0, 0.22, UV.x) * (1.0 - smoothstep(0.78, 1.0, UV.x));
	float edge_y = smoothstep(0.0, 0.20, UV.y) * (1.0 - smoothstep(0.74, 1.0, UV.y));
	float mask = edge_x * edge_y;

	vec2 n1_uv = UV * vec2(1.8, 2.4) + vec2(TIME * 0.05, TIME * rise_speed);
	vec2 n2_uv = UV * vec2(3.1, 3.8) + vec2(-TIME * 0.07, TIME * rise_speed * 1.45);
	vec2 turb = (texture(noise_tex, n1_uv).rg - vec2(0.5)) + (texture(noise_tex, n2_uv).ba - vec2(0.5)) * 0.55;

	vec4 refracted = texture(screen_tex, clamp(SCREEN_UV + turb * strength * mask, vec2(0.001), vec2(0.999)));
	vec3 col = refracted.rgb + tint_add.rgb * tint_add.a * mask * (0.6 + 0.6 * texture(noise_tex, n1_uv).a);
	COLOR = vec4(col, mask);
}

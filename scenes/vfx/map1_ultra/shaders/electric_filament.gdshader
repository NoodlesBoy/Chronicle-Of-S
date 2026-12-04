shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 bolt_tint : source_color = vec4(0.45, 0.92, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 3.0) = 1.35;
uniform float jitter_speed = 16.0;
uniform float amplitude = 0.24;

void fragment() {
	vec2 uv = UV;
	float snap_t = floor(TIME * jitter_speed) * 0.37;
	float n_coarse = texture(noise_tex, vec2(uv.x * 1.8 + snap_t, snap_t * 0.7)).r - 0.5;
	float n_fine = texture(noise_tex, vec2(uv.x * 5.2 - snap_t * 1.3, 0.25 + snap_t)).a - 0.5;

	float env = sin(clamp(uv.x, 0.0, 1.0) * 3.14159265);
	float displaced_y = uv.y + (n_coarse * 0.75 + n_fine * 0.45) * amplitude * env;
	float dist = abs(displaced_y - 0.5);

	float halo = exp(-dist * 6.5) * 0.45;
	float plasma = exp(-dist * 18.0) * 0.95;
	float core = exp(-dist * 52.0) * 1.45;

	vec3 col = bolt_tint.rgb * (halo + plasma) + vec3(1.0, 0.99, 1.0) * core;
	float a = clamp((halo + plasma + core) * pow(env, 0.45) * intensity, 0.0, 1.0);
	COLOR = vec4(col, a);
}

shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
varying vec4 ghost_tint;
varying vec2 world_position;

void vertex() {
	ghost_tint = COLOR;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float mask_value(vec2 p) {
	vec2 grid = p * vec2(0.15, 0.26);
	vec2 cell = floor(grid);
	vec2 f = fract(grid);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), f.x);
	float b = mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0)), f.x);
	return mix(a, b, f.y);
}

void fragment() {
	float silhouette = texture(TEXTURE, UV).a;
	float threshold = mix(-0.16, 0.96, dissolve);
	float keep = smoothstep(threshold - 0.18, threshold + 0.18, mask_value(world_position));
	COLOR = vec4(ghost_tint.rgb, silhouette * ghost_tint.a * keep);
}

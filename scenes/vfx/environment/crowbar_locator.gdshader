shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 tint : source_color = vec4(1.0, 0.70, 0.39, 1.0);
uniform float energy = 0.25;

void fragment() {
	vec2 p = UV;
	float axis = (p.x - 0.5) * 2.0;
	float width = mix(0.16, 0.76, p.y);
	float soft_edge = 1.0 - smoothstep(width * 0.38, width, abs(axis));
	float ray = soft_edge * mix(0.24, 0.10, p.y)
		* smoothstep(0.0, 0.045, p.y) * (1.0 - smoothstep(0.80, 1.0, p.y));
	vec2 pool = vec2(axis * 1.55, (p.y - 0.91) * 20.0);
	vec2 focus = vec2(axis * 2.2, (p.y - 0.86) * 8.4);
	float spill = exp(-dot(pool, pool)) * 0.29 + exp(-dot(focus, focus)) * 0.23;
	float fade = (1.0 - smoothstep(0.89, 1.0, abs(axis))) * (1.0 - smoothstep(0.95, 1.0, p.y));
	COLOR = vec4(tint.rgb * energy * (ray + spill) * fade, 1.0);
}

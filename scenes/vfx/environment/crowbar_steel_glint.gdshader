shader_type canvas_item;
render_mode unshaded;

uniform float sweep = 1.0;
uniform float attention = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.77, 0.53, 1.0);

void fragment() {
	vec4 tool = texture(TEXTURE, UV);
	float diagonal = (UV.x + 1.0 - UV.y) * 0.5;
	float front = diagonal - mix(-0.14, 1.14, sweep);
	float envelope = smoothstep(0.025, 0.20, sweep) * (1.0 - smoothstep(0.82, 0.99, sweep));
	float shine = exp(-front * front * 2650.0) * envelope * attention;
	float sheen = exp(-front * front * 155.0) * envelope * attention;
	float metal = smoothstep(0.05, 0.32, tool.g);
	vec3 hot = mix(tint.rgb, vec3(1.0, 0.95, 0.82), 0.45 + 0.50 * metal);
	tool.rgb *= 1.0 + attention * 0.15;
	tool.rgb += hot * (shine * (0.38 + metal * 0.70) + sheen * 0.14);
	COLOR = tool;
}

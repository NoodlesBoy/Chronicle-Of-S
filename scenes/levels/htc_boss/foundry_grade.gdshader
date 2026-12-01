shader_type canvas_item;
void fragment() {
	vec4 source = texture(TEXTURE, UV) * COLOR;
	float luma = dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 steel = vec3(0.020, 0.037, 0.062) + vec3(0.55, 0.73, 0.94) * luma * 1.14;
	source.rgb = mix(steel, source.rgb * vec3(0.48, 0.63, 0.82), 0.14);
	COLOR = source;
}

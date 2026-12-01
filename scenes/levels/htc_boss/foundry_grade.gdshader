shader_type canvas_item;

uniform float lab_activity : hint_range(0.0, 1.0) = 0.0;
uniform float lab_clock = 0.0;

void fragment() {
	vec4 source = texture(TEXTURE, UV) * COLOR;
	float luma = dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 steel = vec3(0.020, 0.037, 0.062) + vec3(0.55, 0.73, 0.94) * luma * 1.14;
	vec3 grade = mix(steel, source.rgb * vec3(0.48, 0.63, 0.82), 0.14);
	if (lab_activity > 0.0) {
		// Preserve the art's wear, silhouettes and reflections. Only existing colored light responds.
		vec3 raw = source.rgb;
		float cyan = smoothstep(0.055, 0.27, min(raw.g, raw.b) - raw.r)
			* smoothstep(0.25, 0.57, raw.g);
		float warm = smoothstep(0.075, 0.30, raw.r - raw.b)
			* smoothstep(0.30, 0.67, raw.r) * smoothstep(0.15, 0.30, raw.g);
		float violet = smoothstep(0.055, 0.24, min(raw.r, raw.b) - raw.g)
			* smoothstep(0.20, 0.60, raw.b);
		vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
		float tempo = lab_clock * 1.42 + pixel.x * 0.013 + pixel.y * 0.006;
		float wave = 0.54 + 0.46 * pow(0.5 + 0.5 * sin(tempo), 3.0);
		vec3 light = cyan * vec3(0.05, 0.43, 0.57) + warm * vec3(0.59, 0.23, 0.067)
			+ violet * vec3(0.32, 0.12, 0.43);
		grade += light * wave * lab_activity;
	}
	COLOR = vec4(grade, source.a);
}

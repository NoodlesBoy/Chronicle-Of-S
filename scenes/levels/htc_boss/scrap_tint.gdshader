shader_type canvas_item;
uniform float flash = 0.0;
uniform float opening = 0.0;
uniform float alarm = 0.0;
uniform float one_arm = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 color = tex.rgb * 1.04;
	// Strictly detect only the bright glowing amber-orange cores (eye & twin shoulder speakers)
	// so the cool silver-gray aluminum armor NEVER turns red during charge/alarm.
	float core = smoothstep(0.28, 0.55, color.r - color.b)
		* smoothstep(0.55, 0.85, color.r) * smoothstep(0.18, 0.45, color.g);
	color += vec3(0.24, 0.14, 0.02) * core * alarm;
	color = mix(color, vec3(0.30, 1.0, 0.72), core * opening * 0.75);
	color = mix(color, vec3(1.0, 0.98, 0.94), flash * 0.65);
	COLOR = vec4(color, tex.a) * COLOR;
}

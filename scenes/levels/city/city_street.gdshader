shader_type canvas_item;

void fragment() {
	vec3 base = COLOR.rgb;
	float face = smoothstep(0.18, 0.38, UV.y);
	vec3 teal_paving = base * vec3(0.65, 1.08, 1.13) + vec3(0.015, 0.08, 0.075);
	vec3 blue_support = base * vec3(0.82, 0.78, 1.28) + vec3(0.025, 0.015, 0.085);
	vec3 street = mix(teal_paving, blue_support, face);

	float cyan_light = smoothstep(0.055, 0.36, min(base.g, base.b) - base.r);
	street = mix(street, base * vec3(0.72, 1.26, 1.22), cyan_light);

	float gold = smoothstep(0.08, 0.3, base.r - base.b);
	float curb = 1.0 - smoothstep(0.014, 0.035, UV.y);
	street = mix(street, base * vec3(1.16, 1.05, 0.7), curb * gold);
	COLOR.rgb = street;
}

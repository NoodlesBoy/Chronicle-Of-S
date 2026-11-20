shader_type canvas_item;

uniform float glow_phase : hint_range(0.0, 1.0) = 0.0;
uniform float glow_strength : hint_range(0.0, 0.5) = 0.14;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = UV / TEXTURE_PIXEL_SIZE;

	// Isolate the glowing cyan/blue energy blade below the hand/hilt collar (y > 555)
	float blade_region = smoothstep(552.0, 568.0, px.y);
	float cyan_energy = smoothstep(0.15, 0.45, tex.b - tex.r) * smoothstep(0.45, 0.85, tex.b + tex.g * 0.5);
	float mask = blade_region * cyan_energy * tex.a;

	vec3 boost = vec3(0.18, 0.55, 0.95) * (glow_strength * glow_phase * mask);
	COLOR = vec4(tex.rgb * (1.0 + glow_strength * 0.65 * glow_phase * mask) + boost, tex.a);
}

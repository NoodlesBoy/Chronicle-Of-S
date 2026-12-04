shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 base_color : source_color = vec4(0.36, 0.90, 1.0, 1.0);
uniform float gain : hint_range(0.0, 2.0) = 0.48;
uniform float proximity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float cell = texture(noise_tex, uv * vec2(2.4, 1.8) + vec2(0.0, -TIME * 0.14)).b;
	float wisp = texture(noise_tex, uv * vec2(1.4, 3.2) + vec2(TIME * 0.08, -TIME * 0.26)).a;

	// Subtle horizontal glitch slice driven by noise texture
	float glitch_trig = step(0.92, texture(noise_tex, vec2(floor(TIME * 4.0) * 0.13, floor(uv.y * 10.0) * 0.17)).r);
	uv.x += (wisp - 0.5) * 0.045 * glitch_trig;

	float soft_box = smoothstep(0.0, 0.14, uv.x) * (1.0 - smoothstep(0.86, 1.0, uv.x))
		* smoothstep(0.0, 0.16, uv.y) * (1.0 - smoothstep(0.84, 1.0, uv.y));
	float scanlines = 0.80 + 0.20 * sin(uv.y * 84.0 - TIME * 9.0);
	float sweep_beam = exp(-abs(fract(uv.y - TIME * 0.24) - 0.5) * 14.0) * 0.42;
	float bottom_projector = pow(clamp(uv.y, 0.0, 1.0), 1.6) * 0.35;

	float lum = (cell * 0.38 + wisp * 0.32 + sweep_beam + bottom_projector) * scanlines * soft_box;
	float alpha = clamp(lum * gain * (0.68 + proximity * 0.65), 0.0, 1.0);
	vec3 col = mix(base_color.rgb, vec3(0.92, 0.99, 1.0), clamp(sweep_beam * 0.8, 0.0, 0.6));
	COLOR = vec4(col, alpha);
}

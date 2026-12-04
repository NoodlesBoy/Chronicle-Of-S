shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float fx_time = 0.0;
uniform float open_progress : hint_range(0.0, 1.0) = 1.0;
uniform float aspect = 1.7777;
uniform vec2 pulse_origin_uv = vec2(0.5, 0.5);
uniform float pulse_radius = 0.0;
uniform float pulse_strength = 0.0;
uniform vec4 pulse_color : source_color = vec4(0.35, 1.0, 0.72, 1.0);
uniform float glitch_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ambient_tint : source_color = vec4(0.18, 0.68, 0.92, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 delta = uv - pulse_origin_uv;
	delta.x *= aspect;
	float dist = length(delta);
	vec2 dir = dist > 0.0001 ? normalize(delta) : vec2(1.0, 0.0);
	dir.x /= max(aspect, 0.001);

	// Wrong-answer horizontal holographic interference slices
	float slice_id = floor(uv.y * 28.0);
	float slice_noise = texture(noise_tex, vec2(slice_id * 0.19, floor(fx_time * 24.0) * 0.13)).r;
	float glitch_shift = (slice_noise - 0.5) * 0.024 * glitch_strength * step(0.58, slice_noise);
	vec2 sample_uv = clamp(uv + vec2(glitch_shift, 0.0), vec2(0.002), vec2(0.998));

	// Expanding sleek glass-refraction resonance wave on correct answer or modal open
	float wave_band = 0.0;
	float wave_rim = 0.0;
	if (pulse_strength > 0.001 && pulse_radius > 0.001) {
		float n_wave = texture(noise_tex, uv * 3.0 + vec2(fx_time * 0.22, -fx_time * 0.16)).r;
		float wdist = dist + (n_wave - 0.5) * 0.009;
		float inner = smoothstep(pulse_radius - 0.026, pulse_radius, wdist);
		float outer = 1.0 - smoothstep(pulse_radius, pulse_radius + 0.012, wdist);
		wave_band = pow(clamp(inner * outer * 4.0, 0.0, 1.0), 1.65);
		wave_rim = exp(-abs(wdist - pulse_radius) / 0.0045);
		sample_uv = clamp(sample_uv - dir * wave_band * 0.014 * pulse_strength, vec2(0.002), vec2(0.998));
	}

	// Lightweight 5-tap frosted-glass blur of the paused game scene behind the modal
	float blur = 0.0032 * open_progress;
	vec3 bg = texture(screen_tex, sample_uv).rgb * 0.36;
	bg += texture(screen_tex, clamp(sample_uv + vec2(blur, blur * aspect), vec2(0.002), vec2(0.998))).rgb * 0.16;
	bg += texture(screen_tex, clamp(sample_uv + vec2(-blur, blur * aspect), vec2(0.002), vec2(0.998))).rgb * 0.16;
	bg += texture(screen_tex, clamp(sample_uv + vec2(blur, -blur * aspect), vec2(0.002), vec2(0.998))).rgb * 0.16;
	bg += texture(screen_tex, clamp(sample_uv + vec2(-blur, -blur * aspect), vec2(0.002), vec2(0.998))).rgb * 0.16;

	// RGB chromatic split during wrong-answer glitch or correct-answer wave
	float chroma = glitch_strength * 0.009 + wave_band * pulse_strength * 0.007;
	if (chroma > 0.0005) {
		bg.r = mix(bg.r, texture(screen_tex, clamp(sample_uv + vec2(chroma, 0.0), vec2(0.002), vec2(0.998))).r, 0.85);
		bg.b = mix(bg.b, texture(screen_tex, clamp(sample_uv - vec2(chroma, 0.0), vec2(0.002), vec2(0.998))).b, 0.85);
	}

	// Deep cyber-lab obsidian vignette + drifting holographic caustic field
	vec2 centered = (uv - vec2(0.5)) * vec2(aspect, 1.0);
	float vig = smoothstep(0.18, 1.15, length(centered));
	vec3 dark_tint = vec3(0.012, 0.028, 0.068);
	vec3 col = mix(bg * 0.34, dark_tint, clamp(0.56 + vig * 0.36, 0.0, 0.94) * open_progress);

	// Subtle drifting cyan holographic ambient mist behind the modal
	float n1 = texture(noise_tex, uv * vec2(1.4, 0.9) + vec2(fx_time * 0.022, -fx_time * 0.030)).r;
	float n2 = texture(noise_tex, uv * vec2(2.6, 1.8) + vec2(-fx_time * 0.018, fx_time * 0.024)).a;
	float holo_field = pow(clamp(n1 * 0.6 + n2 * 0.5, 0.0, 1.0), 2.1) * (1.0 - vig * 0.65);
	col += ambient_tint.rgb * holo_field * 0.12 * open_progress;

	// Fine scanline texture across the frosted backdrop
	float scan = 0.96 + 0.04 * sin(uv.y * 420.0 - fx_time * 4.0);
	col *= scan;

	// Correct-answer sleek luminous resonance ring + wrong-answer crimson edge warning
	vec3 wave_col = mix(pulse_color.rgb, vec3(0.96, 1.0, 0.92), wave_rim * 0.55);
	col += wave_col * (wave_rim * 0.34 + wave_band * 0.16) * pulse_strength * (0.75 + 0.35 * n2);
	col += vec3(1.0, 0.22, 0.26) * glitch_strength * (0.14 + vig * 0.28) * (0.65 + 0.35 * n1);

	COLOR = vec4(col, open_progress);
}

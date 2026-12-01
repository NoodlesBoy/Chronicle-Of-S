shader_type canvas_item;
render_mode unshaded;

uniform vec3 rim_color = vec3(0.47, 0.41, 0.65);
uniform vec3 body_color = vec3(0.81, 0.76, 0.91);
uniform vec3 core_color = vec3(1.0, 0.975, 0.91);

varying vec4 draw_tint;

void vertex() {
	draw_tint = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	// Map the sprite values onto the colors of the emitting hardware.
	float level = max(paint.g, paint.b * 0.37);
	vec3 recolored = mix(rim_color, body_color, smoothstep(0.27, 0.72, level));
	recolored = mix(recolored, core_color, smoothstep(0.60, 0.98, level));
	COLOR = vec4(recolored * draw_tint.rgb, paint.a * draw_tint.a);
}

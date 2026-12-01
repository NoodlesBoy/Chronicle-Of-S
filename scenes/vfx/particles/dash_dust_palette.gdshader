shader_type canvas_item;
render_mode unshaded;

uniform float erosion : hint_range(0.0, 1.0) = 0.0;
uniform bool landing = false;
varying vec4 draw_tint;
varying vec2 world_position;

void vertex() {
	draw_tint = COLOR;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	float value = dot(paint.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 shadow = vec3(0.55, 0.57, 0.61);
	vec3 body = vec3(0.88, 0.90, 0.93);
	vec3 crest = vec3(1.0, 0.997, 0.99);
	vec3 dust = mix(shadow, body, smoothstep(0.16, 0.61, value));
	dust = mix(dust, crest, smoothstep(0.62, 0.96, value));

	// Both atlases place the contact plane at the bottom of each cell.
	float cell_y = fract(UV.y * (landing ? 4.0 : 2.0));
	float floor_bounce = smoothstep(0.70, 0.94, cell_y);
	vec3 reflected = vec3(dust.r * 0.76, dust.g * 0.95 + 0.05, min(1.0, dust.b + 0.06));
	dust = mix(dust, reflected, floor_bounce * 0.22);
	float wisps = 0.5 + 0.22 * sin(world_position.x * 0.14 + sin(world_position.y * 0.31) * 1.7)
		+ 0.18 * cos(world_position.x * 0.32 - world_position.y * 0.28);
	float frame_x = fract(UV.x * 6.0);
	float retained_x = landing ? 1.0 - abs(frame_x * 2.0 - 1.0) : frame_x;
	float retained = smoothstep(0.18, 0.94, retained_x) * 0.19 + floor_bounce * 0.26;
	float density = paint.a * 0.41 + wisps * 0.18 + retained;
	float edge = mix(-0.18, 1.08, erosion);
	float feather = mix(0.11, 0.29, erosion);
	float keep = smoothstep(edge - feather, edge + feather, density);
	// Preserve the sprite silhouette with even translucency across the body.
	float coverage = 0.41;
	if (landing) {
		float low = smoothstep(0.26, 0.88, cell_y);
		float bright_edge = smoothstep(0.84, 0.94, value) * smoothstep(0.58, 0.94, paint.a);
		dust = mix(dust, vec3(0.57, 0.77, 0.91), floor_bounce * 0.31);
		coverage = mix(0.25, 0.72, low * (0.71 + bright_edge * 0.29));
		coverage *= mix(0.84, 1.0, wisps);
	} else {
		dust = vec3(0.87, 0.91, 0.96) * mix(0.84, 1.0, value);
	}
	COLOR = vec4(dust * draw_tint.rgb, paint.a * draw_tint.a * keep * coverage);
}

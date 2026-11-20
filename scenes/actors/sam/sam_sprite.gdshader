shader_type canvas_item;
render_mode unshaded;

uniform bool clean_blade_trail = false;
varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	if (clean_blade_trail) {
		// The original attack sheet includes cyan blade trails outside Sam's hands.
		// Confine cleanup to that region so the blue armor keeps its original palette.
		vec2 pixel = mod(UV * vec2(textureSize(TEXTURE, 0)), vec2(128.0));
		float outside_hand = max(smoothstep(79.0, 85.0, pixel.x),
			smoothstep(73.0, 80.0, pixel.x) * smoothstep(85.0, 94.0, pixel.y))
			* smoothstep(44.0, 52.0, pixel.y) * (1.0 - smoothstep(114.0, 120.0, pixel.y));
		float cyan = smoothstep(0.04, 0.20, min(ink.g, ink.b) - ink.r);
		float bright = smoothstep(0.65, 0.92, max(ink.g, ink.b));
		float trail = outside_hand * max(cyan, smoothstep(0.72, 0.94, max(ink.r, max(ink.g, ink.b))));
		ink.a *= 1.0 - trail;
	}
	COLOR = ink * sprite_tint;
}

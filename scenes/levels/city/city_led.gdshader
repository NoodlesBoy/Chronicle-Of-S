shader_type canvas_item;
render_mode unshaded;

varying vec2 sign_position;

void vertex() {
	sign_position = VERTEX;
}

void fragment() {
	vec2 cell = fract(sign_position / 2.65) - vec2(0.5);
	float diode = 1.0 - smoothstep(0.23, 0.46, length(cell));
	COLOR.a *= mix(0.24, 1.0, diode);
}

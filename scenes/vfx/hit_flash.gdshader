shader_type canvas_item;
render_mode unshaded;
uniform float white_flash : hint_range(0.0, 1.0) = 0.0;
varying vec4 item_tint;
void vertex() { item_tint = COLOR; }
void fragment() {
	vec4 ink = texture(TEXTURE, UV) * item_tint;
	COLOR = vec4(mix(ink.rgb, vec3(1.0), white_flash), ink.a);
}

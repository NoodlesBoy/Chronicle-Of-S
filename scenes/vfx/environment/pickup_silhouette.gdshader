shader_type canvas_item;

uniform float white_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec3 rgb = mix(tex.rgb, tint_color.rgb, white_mix);
	COLOR = vec4(rgb, tex.a);
}

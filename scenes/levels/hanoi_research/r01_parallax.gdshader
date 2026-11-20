shader_type canvas_item;
render_mode unshaded;

uniform sampler2D layer_texture : source_color, filter_linear;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 camera_shift = vec2(0.0);
uniform float vertical_origin = 0.0;
uniform vec3 shadow_tone : source_color = vec3(0.055, 0.035, 0.065);
uniform vec3 light_tone : source_color = vec3(0.30, 0.20, 0.25);
uniform float opacity = 1.0;

void fragment() {
	vec2 p = UV * uv_scale + camera_shift;
	p.y -= vertical_origin;
	// Mirrored repeats join at the same edge without stretching the artwork.
	p.x = 1.0 - abs(mod(p.x, 2.0) - 1.0);
	vec4 art = texture(layer_texture, vec2(p.x, clamp(p.y, 0.0, 1.0)));
	float luma = dot(art.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 tone = mix(shadow_tone, light_tone, smoothstep(0.0, 1.0, luma));
	float mask = step(0.0, p.y) * step(p.y, 1.0);
	COLOR = vec4(tone, art.a * opacity * mask);
}

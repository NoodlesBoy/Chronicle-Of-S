shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 edge_color : source_color = vec4(0.94, 0.60, 0.90, 1.0);
uniform float progress = 0.0;
uniform float brush_body = 0.55;
uniform float swing_sign = 1.0;
uniform vec2 core_size = vec2(322.0, 158.0);
uniform float draw_end = 0.36;
uniform float erase_start = 0.38;
uniform float erase_end = 0.86;
uniform sampler2D brush_flipbook : source_color, filter_linear, repeat_disable;
varying vec2 stroke_position;

void vertex() {
	stroke_position = VERTEX;
}

vec4 atlas_frame(sampler2D atlas, vec2 local_uv, float phase) {
	float frame = clamp(phase, 0.0, 0.9999) * 15.0;
	float a = floor(frame);
	float b = min(a + 1.0, 15.0);
	vec2 tile_a = vec2(mod(a, 4.0), floor(a / 4.0));
	vec2 tile_b = vec2(mod(b, 4.0), floor(b / 4.0));
	vec2 uv = clamp(local_uv, vec2(0.002), vec2(0.998));
	vec4 ink = mix(texture(atlas, (tile_a + uv) * 0.25),
		texture(atlas, (tile_b + uv) * 0.25), fract(frame));
	float inside = step(0.0, local_uv.x) * step(local_uv.x, 1.0)
		* step(0.0, local_uv.y) * step(local_uv.y, 1.0);
	return ink * inside;
}

vec3 painted_light(vec4 ink) {
	float white = max(ink.r, max(ink.g, ink.b));
	float chroma = white - min(ink.r, min(ink.g, ink.b));
	vec3 paint = mix(vec3(white), edge_color.rgb * white, clamp(chroma * 2.2, 0.0, 1.0));
	return paint * ink.a;
}

void fragment() {
	vec2 p = stroke_position;
	p.y *= swing_sign;
	float phase = progress;
	float release = smoothstep(0.0, 0.055, phase);
	float drift = 0.0;
	vec2 center = vec2(52.0 + drift, -3.0);
	vec2 core_uv = (p - center) / core_size + 0.5;
	// The approved user clip supplies the actual drawn-on growth. Complete it
	// within the attack's visual sweep, then hold its final frame for the erase.
	float growth_phase = clamp(phase / max(draw_end, 0.01), 0.0, 1.0);
	vec4 core = atlas_frame(brush_flipbook, core_uv, growth_phase);
	// The ellipse pivot is the shared left tip of the reference crescent.
	// Measure along its arc, rather than wiping the image with a straight edge.
	vec2 arc = (core_uv - vec2(0.32, 0.5)) / vec2(0.34, 0.205);
	float angular = clamp((atan(arc.y, max(arc.x, 0.0001)) + 1.570796) / 3.141593, 0.0, 1.0);
	float tail = mix(-0.08, 1.08, smoothstep(erase_start, erase_end, phase));
	float erase = 1.0 - smoothstep(angular - 0.060, angular + 0.060, tail);
	// Remove the needle baked into the source, so it can linger independently.
	float needle_band = 1.0 - smoothstep(0.008, 0.020, abs(core_uv.y - 0.5));
	vec4 off_axis = atlas_frame(brush_flipbook, vec2(core_uv.x, 0.520), growth_phase);
	core = mix(core, off_axis, needle_band);
	// Thicken only the reviewed brush silhouette, most at the belly and least
	// at the tips; do not add a second geometric crescent outside the artwork.
	float pad = (0.0008 + 0.007 * sin(angular * 3.141593)) * brush_body;
	vec3 left_ink = painted_light(mix(atlas_frame(brush_flipbook, core_uv + vec2(pad, 0.0), growth_phase), off_axis, needle_band));
	vec3 right_ink = painted_light(mix(atlas_frame(brush_flipbook, core_uv - vec2(pad, 0.0), growth_phase), off_axis, needle_band));
	vec3 blade = max(painted_light(core), max(left_ink, right_ink) * 0.92) * erase;
	// Contact rays are anchored on the struck enemy in flow_impact.
	vec3 light = blade * 1.02;
	light *= release;
	float opacity = clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0);
	COLOR = vec4(light / max(opacity, 0.0001), opacity);
}

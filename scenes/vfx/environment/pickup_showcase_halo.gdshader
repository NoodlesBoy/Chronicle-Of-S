shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 accent : source_color = vec4(0.37, 0.90, 1.0, 1.0);
uniform float clock = 0.0;
uniform float presence = 0.0;
uniform float scan_y = 0.0;
uniform float scan_gain = 0.0;
uniform float kick = 0.0;

float ribbon(float radius, float center, float width) {
	float d = (radius - center) / width;
	return exp(-d * d);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = mat2(vec2(0.966, -0.259), vec2(0.259, 0.966)) * p;
	float radius = length(q);
	float theta = atan(q.y, q.x);
	float orbit_time = clock * 0.39;
	float primary = smoothstep(0.03, 0.92, cos(2.0 * theta - orbit_time - 0.62));
	float secondary = smoothstep(0.22, 0.96, cos(2.0 * theta + orbit_time * 0.71 + 1.53));
	float rim = 0.76 + 0.018 * sin(theta * 3.0 - 0.5);
	float thin = ribbon(radius, rim, 0.012) * primary;
	float ambient_rim = ribbon(radius, rim, 0.039) * primary;
	float return_edge = ribbon(radius, 0.60 + 0.028 * cos(theta * 2.0), 0.017) * secondary;
	float haze = exp(-dot(q * vec2(1.72, 2.27), q * vec2(1.72, 2.27)));
	float narrow = p.y - scan_y + p.x * 0.047;
	float scan_core = exp(-pow(abs(narrow) / 0.010, 2.0) - pow(abs(p.x) / 0.61, 4.0));
	float scan_soft = exp(-pow(abs(narrow) / 0.036, 2.0) - pow(abs(p.x) / 0.67, 4.0));
	float impact = ribbon(radius, mix(0.90, 0.47, kick), 0.029) * primary * kick;
	float bounds = 1.0 - smoothstep(0.81, 0.997, max(abs(p.x), abs(p.y)));
	vec3 body = accent.rgb * (haze * 0.24 + ambient_rim * 0.48 + return_edge * 0.37 + scan_soft * scan_gain * 0.58);
	vec3 core = mix(accent.rgb, vec3(1.0, 0.98, 0.94), 0.68);
	vec3 edges = core * (thin * 0.61 + scan_core * scan_gain * 0.83 + impact * 0.68);
	edges += accent.rgb * haze * kick * 0.33;
	COLOR = vec4((body + edges) * max(presence, 0.0) * bounds, 1.0);
}

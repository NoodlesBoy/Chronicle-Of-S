shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float phase = 0.0;
uniform int ray_count = 1;
uniform bool compact_hit = false;
uniform bool metal_hit = false;
uniform float aura_radius = 118.0;
uniform float aura_gain = 0.0;
uniform vec4 aura_tint : source_color = vec4(0.52, 0.83, 1.0, 1.0);
uniform vec3 ray_angles = vec3(0.09, 0.68, 1.12);
uniform vec3 ray_spans = vec3(490.0, 350.0, 285.0);
uniform float ray_weight = 1.0;
uniform float ray_glow = 0.85;
uniform int spark_count = 5;
uniform float spark_reach = 45.0;
uniform float electric_gain = 0.26;
uniform float electric_size = 70.0;
uniform float variation = 0.0;
varying vec2 contact_position;

void vertex() { contact_position = VERTEX; }

vec3 glancing_streak(vec2 p, float angle, float span, float index) {
	// Normal attacks: short, detached, near-parallel glints, rather than a cross flash.
	vec2 axis = vec2(cos(angle), sin(angle));
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	q.y -= mix(-8.0, 12.0, index);
	q.x -= index * 14.0;
	float stretch = mix(0.74, 1.0, smoothstep(0.0, 0.18, phase));
	// Separate spindle-shaped strokes on either side of the body. Keep their
	// brightest part away from the gap, instead of cutting the peak off a beam.
	float side = q.x < 0.0 ? -1.0 : 1.0;
	float center = span * (0.26 + index * 0.015) * stretch;
	float half_length = span * (side < 0.0 ? 0.23 : 0.18) * stretch;
	float along = (abs(q.x) - center) / max(half_length, 1.0);
	float taper = pow(max(1.0 - along * along, 0.0), 0.85);
	float shrink = mix(1.0, 0.18, smoothstep(0.12, 1.0, phase));
	float width = (2.10 - index * 0.30) * ray_weight * taper * shrink;
	float across = abs(q.y - sin(along * 2.0) * 0.55);
	float core = exp(-pow(across / max(width, 0.08), 2.0));
	float glow = exp(-across / 2.8) * 0.22 * ray_glow;
	float fade = 1.0 - smoothstep(0.30, 1.0, phase);
	return (vec3(1.0, 1.0, 1.08) * core + vec3(0.70, 0.81, 1.0) * glow)
		* taper * fade;
}

vec3 contact_ray(vec2 p, float angle, float span, float index) {
	vec2 axis = vec2(cos(angle), sin(angle));
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	// A stretched soft particle: quick expansion, tapered silhouette, then shrink/fade.
	float flight = mix(0.48, 1.0, smoothstep(0.0, 0.16, phase));
	float back = span * 0.46 * flight;
	float front = span * 0.54 * flight;
	float u = (q.x + back) / (back + front);
	float window = step(0.0, u) * step(u, 1.0);
	float taper = pow(max(sin(clamp(u, 0.0, 1.0) * 3.141593), 0.0), 1.45);
	// Small curvature and irregular edge keep the streak from becoming a ruler.
	float bend = sin(u * 3.141593) * (sin(u * 5.1 + variation + index) * 1.25 + (index - 0.5) * 1.4);
	float across = abs(q.y - bend);
	float nick = 1.0 + 0.035 * sin(q.x * 0.07 + index * 2.7);
	float shrink = mix(1.0, 0.18, smoothstep(0.18, 1.0, phase));
	float width = (3.65 - index * 0.55) * ray_weight * taper * nick * shrink;
	float core = exp(-pow(across / max(width, 0.08), 2.0));
	float glow = (exp(-across / (1.0 + 2.4 * taper)) * 0.25
		+ exp(-across / (1.0 + 7.0 * taper)) * 0.055) * ray_glow * shrink;
	float fade = 1.0 - smoothstep(0.18 + index * 0.025, 1.0 - index * 0.07, phase);
	float tail = smoothstep(-back, -back + span * 0.10, q.x);
	return (vec3(1.12, 1.10, 1.14) * core + vec3(0.76, 0.82, 1.0) * glow)
		* window * taper * tail * fade;
}

float filament(vec2 p, vec2 a, vec2 b, float width) {
	vec2 segment = b - a;
	float along = clamp(dot(p - a, segment) / max(dot(segment, segment), 0.001), 0.0, 1.0);
	float d = length(p - mix(a, b, along));
	float aa = max(fwidth(d), 0.45);
	float core = 1.0 - smoothstep(width, width + aa, d);
	return core + exp(-d / 1.4) * 0.075;
}

vec3 fine_spark(vec2 p, float index) {
	float seed = fract(sin(index * 18.41 + variation * 4.73 + 1.2) * 43758.5453);
	float angle = index * 2.399963 + seed * 0.75 + variation * 0.43;
	vec2 axis = vec2(cos(angle), sin(angle));
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	float t = clamp(phase / 0.70, 0.0, 1.0);
	float travel = 1.0 - pow(1.0 - t, 2.0);
	float reach = min(spark_reach, electric_size * 0.65);
	float center = mix(7.0, reach * (0.65 + seed * 0.35), travel);
	float len = mix(6.0 + seed * 4.0, 0.6, t);
	float kink = (seed - 0.5) * 4.0;
	vec2 a = vec2(center - len, 0.0);
	vec2 b = vec2(center - len * 0.12, kink);
	vec2 c = vec2(center + len * 0.35, -kink * 0.4);
	vec2 d = vec2(center + len, 0.0);
	float width = mix(0.48, 0.12, t);
	float body = max(filament(q,a,b,width), max(filament(q,b,c,width*0.8), filament(q,c,d,width*0.45)));
	float branch = filament(q,b,b+vec2(len*0.4,-sign(kink)*len*0.55),width*0.5);
	branch *= (1.0 - smoothstep(0.08,0.36,phase)) * electric_gain;
	float fade = 1.0 - smoothstep(0.08, 0.70, phase);
	return vec3(0.68,0.91,1.0) * (body * (0.28 + electric_gain * 1.8) + branch) * fade;
}

void fragment() {
	vec2 p = contact_position;
	vec3 light = vec3(0.0);
	if (aura_gain > 0.0) {
		float expand = mix(0.52, 1.0, smoothstep(0.0, 0.38, phase));
		vec2 aura_uv = (p + vec2(9.0,-6.0)*expand) / max(aura_radius * expand, 1.0);
		aura_uv.y *= 1.16;
		float r2 = dot(aura_uv, aura_uv);
		float veil = exp(-r2 * 3.8) * 0.28;
		vec2 spill = aura_uv - vec2(-0.22,0.12);
		veil += exp(-dot(spill,spill)*1.7) * 0.045;
		veil *= 0.94 + 0.06*sin(aura_uv.x*7.0+aura_uv.y*5.0);
		float fade = 1.0 - smoothstep(0.08, 0.82, phase);
		float boundary = 1.0 - smoothstep(1.25, 1.85, length(aura_uv));
		light += aura_tint.rgb * veil * aura_gain * fade * boundary;
	}
	for (int i = 0; i < 3; i++) {
		if (i < ray_count) {
			if (compact_hit) {
				light += glancing_streak(p, ray_angles[i], ray_spans[i], float(i));
			} else {
				light += contact_ray(p, ray_angles[i], ray_spans[i], float(i))
					* mix(0.24, 1.0, smoothstep(0.0, 24.0, length(p)));
			}
		}
	}
	for (int i = 0; i < 8; i++) {
		if (i < spark_count) {
			light += fine_spark(p, float(i));
		}
	}
	if (metal_hit) {
		light *= vec3(0.94, 0.72, 0.42);
	}
	float opacity = clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0);
	COLOR = vec4(light / max(opacity, 0.0001), opacity);
}

shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform bool ground_dust = false;
uniform bool ground_haze = false;
uniform float sprite_phase = -1.0;
uniform float sprite_seed = 0.0;
varying vec4 particle_tint;
varying float phase;
varying float seed;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float layers(vec2 p) {
	return noise(p)*0.57 + noise(p*2.1+7.1)*0.29 + noise(p*4.3-2.2)*0.14;
}
void vertex() {
	particle_tint = COLOR;
	phase = sprite_phase >= 0.0 ? sprite_phase : INSTANCE_CUSTOM.y;
	seed = sprite_phase >= 0.0 ? sprite_seed : float(INSTANCE_ID) * 3.731;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	vec2 drift = vec2(seed + phase * 0.45, seed * 0.63 - phase * 0.8);
	float n = layers(p * 2.4 + drift);
	float alpha = 0.0;
	vec3 ink = particle_tint.rgb;
	if (ground_haze) {
		float shoulder = -0.52 + 0.23 * sin(p.x * 4.1 + seed) + (n - 0.5) * 0.62;
		float top = smoothstep(shoulder - 0.34, shoulder + 0.45, p.y);
		float bottom = 1.0 - smoothstep(0.38, 0.96, p.y);
		float side_fade = 1.0 - smoothstep(0.24, 1.0, abs(p.x));
		float gaps = smoothstep(0.16 + phase * 0.14, 0.68 + phase * 0.10, n);
		alpha = top * bottom * side_fade * gaps;
	} else if (ground_dust) {
		float taper = pow(max(1.0 - p.x*p.x,0.0),0.7);
		float curl = -0.20 + sin(p.x*3.2+seed*0.13)*0.12 + (n-0.5)*0.13;
		float body = 1.0-smoothstep(0.12*taper,0.42*taper+0.035,abs(p.y-curl));
		float strand = 1.0-smoothstep(0.025,0.10*taper+0.025,abs(p.y-curl+0.19*taper));
		float erosion = smoothstep(0.12+phase*0.28,0.39+phase*0.28,n);
		// A light upper edge and shaded underside retain shape on both map values.
		float shade = smoothstep(-0.30,0.35,p.y-curl);
		ink *= mix(1.08,0.60,shade);
		alpha = (body*0.86+strand*0.14)*(1.0-smoothstep(0.62,1.0,abs(p.x)))*erosion;
	} else {
		float taper = pow(max(1.0-p.y*p.y,0.0),0.7);
		float curl = sin(p.y*2.8+seed*0.17+phase*1.4)*0.24+p.y*0.16;
		float width = mix(0.28,0.16,phase)*taper;
		float veil = 1.0-smoothstep(width*0.25,width+0.15,abs(p.x-curl));
		float strand = 1.0-smoothstep(0.025,0.12*taper+0.025,abs(p.x-curl-0.30*taper));
		alpha = (veil*0.58+strand*0.23)*(1.0-smoothstep(0.60,1.0,abs(p.y)));
	}
	alpha *= mix(0.65,1.0,n);
	alpha *= (1.0 - smoothstep(0.45, 1.0, phase));
	COLOR = vec4(ink, particle_tint.a * alpha);
}

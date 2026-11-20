shader_type canvas_item;
render_mode unshaded, blend_mix;
#include "res://scenes/vfx/environment/ground_wake.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.27, 0.46, 0.53, 1.0);
uniform float opacity = 0.065;
uniform float clock = 0.0;
uniform float speed = 0.45;
uniform bool floor_mist = false;
float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
	float t = clock * speed;
	vec3 wake = ground_wake(UV);
	vec2 uv = UV-wake.xy;
	vec2 p = uv * vec2(5.0, 2.0) + vec2(t*0.025, -t*0.007);
	float n = noise(p)*0.65 + noise(p*2.15+3.1)*0.35;
	float edge = smoothstep(0.0,0.14,UV.x)*(1.0-smoothstep(0.82,1.0,UV.x));
	edge *= smoothstep(0.0,0.18,UV.y)*(1.0-smoothstep(0.70,1.0,UV.y));
	float body = 0.3+n*0.7;
	if (floor_mist) {
		float curl = sin(uv.x*9.0-t*0.22)*0.06+(n-0.5)*0.10;
		float ribbon_offset = (uv.y-0.60-curl)*4.2;
		float strand_offset = (uv.y-0.34-curl)*10.0;
		float ribbon = exp(-ribbon_offset*ribbon_offset);
		float strand = exp(-strand_offset*strand_offset)*0.3;
		body *= ribbon+strand;
	}
	COLOR=vec4(tint.rgb,opacity*body*edge*(1.0-clamp(wake.z*0.65,0.0,0.75)));
}

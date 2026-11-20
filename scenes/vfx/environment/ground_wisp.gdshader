shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform float phase = 0.0;
uniform float seed = 0.0;
uniform float side = 1.0;
varying vec4 tint;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() { tint = COLOR; }
void fragment() {
	vec2 p=(UV-0.5)*2.0;
	float x=p.x*side;
	float taper=pow(max(1.0-x*x,0.0),0.65);
	float n=noise(p*vec2(4.0,3.0)+vec2(seed-phase*0.9,seed));
	float curl=sin(x*3.0+seed)*0.16+(n-0.5)*0.18-phase*0.1;
	float body=1.0-smoothstep(0.08*taper,0.32*taper+0.02,abs(p.y-curl));
	float strand=1.0-smoothstep(0.02,0.08*taper+0.02,abs(p.y-curl-0.26*taper));
	float edge=1.0-smoothstep(0.55,1.0,abs(x));
	float erosion=smoothstep(phase*0.70,phase*0.70+0.20,n+0.25);
	float alpha=(body*0.8+strand*0.25)*edge*erosion*(1.0-smoothstep(0.2,1.0,phase));
	COLOR=vec4(tint.rgb,tint.a*alpha);
}

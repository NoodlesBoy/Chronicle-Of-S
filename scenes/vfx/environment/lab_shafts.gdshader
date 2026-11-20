shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec4 tint : source_color = vec4(0.52,0.84,0.89,1.0);
uniform float gain = 0.075;
uniform float width_scale = 1.0;
uniform float clock = 0.0;
uniform vec2 origin = vec2(-230,-440);
uniform vec2 extent = vec2(610,440);
uniform vec2 start_a = vec2(-180,-380);
uniform vec2 end_a = vec2(100,-20);
uniform vec2 start_b = vec2(80,-430);
uniform vec2 end_b = vec2(260,-50);
float cone(vec2 p,vec2 a,vec2 b,float end_width) {
	vec2 d=b-a;
	float t=dot(p-a,d)/max(dot(d,d),1.0);
	float width=mix(10.0,end_width,clamp(t,0.0,1.0))*width_scale;
	float distance_to_axis=length(p-a-d*t);
	float side=exp(-pow(distance_to_axis/max(width,1.0)*1.6,2.0));
	float fade=smoothstep(0.0,0.10,t)*(1.0-smoothstep(0.66,1.0,t));
	return side*fade;
}
void fragment() {
	vec2 p=origin+UV*extent;
	float rays=cone(p,start_a,end_a,75.0)+cone(p,start_b,end_b,52.0)*0.8;
	float breathing=0.96+0.04*sin(clock*0.37);
	float edge=smoothstep(0.0,0.04,UV.x)*(1.0-smoothstep(0.96,1.0,UV.x));
	COLOR=vec4(tint.rgb,gain*rays*breathing*edge);
}

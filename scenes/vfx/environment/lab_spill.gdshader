shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec4 tint : source_color = vec4(0.3,0.87,1.0,1.0);
uniform float gain = 0.15;
void fragment() {
	vec2 p=(UV-0.5)*2.0;
	float a=exp(-p.x*p.x*3.0-p.y*p.y*4.5);
	a*=1.0-smoothstep(0.75,1.0,max(abs(p.x),abs(p.y)));
	COLOR=vec4(tint.rgb,gain*a);
}

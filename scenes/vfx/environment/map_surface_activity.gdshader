shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform sampler2D source_art : source_color, filter_linear, repeat_disable;
uniform int mode = 0;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 camera_shift = vec2(0.0);
uniform float vertical_origin = 0.0;
uniform float clock = 0.0;
uniform float cold_gain = 0.18;
uniform float frost_gain = 0.12;
uniform float scan_gain = 0.28;
uniform float server_gain = 0.24;
float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
float box(vec2 p,vec4 r,float feather) {
	vec2 d=abs(p-(r.xy+r.zw)*0.5)-(r.zw-r.xy)*0.5;
	return 1.0-smoothstep(-feather,feather,max(d.x,d.y));
}
void fragment() {
	vec2 p=UV*uv_scale+camera_shift;
	p.y-=vertical_origin;
	if (p.y<0.0 || p.y>1.0) discard;
	p.x=1.0-abs(mod(p.x,2.0)-1.0);
	float alpha=0.0;
	vec3 tint=vec3(0.60,0.83,0.92);
	if (mode==0) {
		// Glass locations are the existing Near_Laboratory artwork's UVs.
		float frost=0.0;
		float cold=0.0;
		for (int i=0;i<4;i++) {
			vec4 r=vec4(0.263,0.414,0.286,0.650);
			if (i==1) r=vec4(0.378,0.205,0.404,0.577);
			if (i==2) r=vec4(0.601,0.200,0.625,0.578);
			if (i==3) r=vec4(0.704,0.203,0.730,0.578);
			float glass=box(p,r,0.002);
			float grain=noise(p*vec2(460.0,82.0)+vec2(float(i)*7.0,-clock*0.008));
			float streak=pow(max(0.0,sin(p.x*4700.0+float(i)*2.1)),16.0)*0.20;
			frost+=glass*(0.20+grain*0.65+streak);
			float age=fract(clock*0.15+float(i)*0.271);
			float cx=(r.x+r.z)*0.5;
			float cy=r.w+0.015+age*0.085;
			float x=(p.x-cx)/(0.010+age*0.023);
			float curl=sin(x*2.8+float(i)+clock*0.35)*0.006;
			float y=(p.y-cy-curl)/0.012;
			float ribbon=exp(-x*x*0.8-y*y*1.6);
			cold+=ribbon*sin(age*3.14159265)*(0.60+grain*0.40);
		}
		alpha=frost*frost_gain+cold*cold_gain;
		if (alpha<0.001) discard;
		alpha*=texture(source_art,p).a;
	} else if (mode==1) {
		// Existing analysis window: clip inside its bevel, never draw new frames.
		float window=box(p,vec4(0.153,0.325,0.866,0.663),0.006);
		window*=step(abs(p.x-0.51),0.36-abs(p.y-0.49)*0.19);
		// Alternate the two existing instrument clusters, leaving the city view clear.
		float cluster=box(p,vec4(0.185,0.37,0.405,0.645),0.008);
		if (mod(floor(clock/7.8),2.0)>0.5) cluster=box(p,vec4(0.69,0.37,0.845,0.645),0.008);
		window*=cluster;
		float phase=mod(clock,7.8);
		if (window<0.001 || phase>2.2) discard;
		float y=0.345+phase/2.2*0.296;
		float line=exp(-pow((p.y-y)/0.0038,2.0));
		float trail=exp(-pow((p.y-y+0.012)/0.017,2.0))*0.16;
		float feather=sin(clamp(phase/2.2,0.0,1.0)*3.14159265);
		alpha=window*(line+trail)*feather*scan_gain;
		tint=vec3(0.65,0.96,1.0);
	} else {
		float racks=max(box(p,vec4(0.065,0.24,0.32,0.79),0.006),box(p,vec4(0.69,0.24,0.965,0.79),0.006));
		if (racks<0.001) discard;
		vec4 art=texture(source_art,p);
		float cyan=smoothstep(0.40,0.72,min(art.g,art.b))*smoothstep(0.17,0.40,art.g-art.r);
		vec2 group=floor(p*vec2(24.0,54.0));
		float seed=hash21(group);
		float pulse=pow(max(0.0,sin(clock*(0.75+seed*0.6)+seed*18.0+group.y*0.3)),7.0);
		alpha=racks*cyan*pulse*server_gain;
		tint=vec3(0.42,0.91,1.0);
	}
	COLOR=vec4(tint,clamp(alpha,0.0,0.40));
}

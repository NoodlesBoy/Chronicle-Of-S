shader_type canvas_item;
render_mode unshaded, blend_mix;
#include "res://scenes/vfx/environment/ground_wake.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform vec2 grid = vec2(8.0,6.0);
uniform vec2 content_size = vec2(256.0,128.0);
uniform float frame_count = 48.0;
uniform float frame_position = 0.0;
uniform float gain = 1.0;
uniform bool flip_y = false;
varying vec4 vertex_tint;
void vertex() { vertex_tint = COLOR; }
vec4 read_frame(float index, vec2 uv) {
	vec2 cell = content_size+vec2(4.0);
	vec2 origin = vec2(mod(index,grid.x),floor(index/grid.x))*cell;
	// Half-texel inset and transparent gutters prevent neighboring-frame bleed.
	return texture(atlas,(origin+vec2(2.5)+clamp(uv,vec2(0.0),vec2(1.0))*(content_size-vec2(1.0)))/(cell*grid));
}
void fragment() {
	float p = mod(max(frame_position,0.0),frame_count);
	float a = floor(p);
	vec3 wake = ground_wake(UV);
	vec2 shifted = UV-wake.xy;
	vec2 uv = vec2(shifted.x,flip_y ? 1.0-shifted.y : shifted.y);
	vec4 first = read_frame(a,uv);
	vec4 next = read_frame(mod(a+1.0,frame_count),uv);
	float alpha = mix(first.a,next.a,fract(p));
	vec3 premult = mix(first.rgb*first.a,next.rgb*next.a,fract(p));
	COLOR = vec4(premult/max(alpha,0.00001),clamp(alpha*gain,0.0,1.0)*(1.0-clamp(wake.z*0.65,0.0,0.75)))*vertex_tint;
}

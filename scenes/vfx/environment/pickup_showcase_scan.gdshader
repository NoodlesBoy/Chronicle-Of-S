shader_type canvas_item;
render_mode unshaded;

uniform vec4 accent : source_color = vec4(0.37, 0.90, 1.0, 1.0);
uniform vec2 crop_origin = vec2(0.0);
uniform vec2 crop_size = vec2(1.0);
uniform vec2 image_shape = vec2(1.0);
uniform bool incoming = false;
uniform float scan_center = -0.61;
uniform float scan_gain = 0.0;
varying vec4 item_tint;

void vertex() {
	item_tint = COLOR;
}

void fragment() {
	vec2 local = (UV - crop_origin) / max(crop_size, vec2(0.001)) - 0.5;
	vec2 p = local * image_shape;
	float columns = floor(p.x * 36.0);
	float noise = fract(sin(columns * 29.446 + floor(p.y * 24.0) * 5.78) * 2951.22);
	float distance_to_scan = p.y + p.x * 0.09 + (noise - 0.5) * 0.028 - scan_center;
	float remaining = smoothstep(-0.020, 0.020, distance_to_scan);
	float seam = exp(-pow(abs(distance_to_scan) / 0.028, 2.0)) * scan_gain;
	vec4 pixel = texture(TEXTURE, UV);
	pixel.rgb = mix(pixel.rgb, accent.rgb, seam * 0.45);
	pixel.rgb += mix(accent.rgb, vec3(1.0), 0.48) * seam * 0.74;
	pixel.a *= incoming ? (1.0 - remaining) : remaining;
	COLOR = pixel * item_tint;
}

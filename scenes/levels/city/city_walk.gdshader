shader_type canvas_item;

uniform float stride = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Blend the deformation in below the hips so the head and torso stay still.
	float bend = smoothstep(0.57, 0.99, UV.y);
	vec2 swing = vec2(0.11 * stride, 0.065 * abs(stride)) * bend;
	vec2 left_uv = UV + vec2(swing.x, stride > 0.0 ? swing.y : 0.0);
	vec2 right_uv = UV + vec2(-swing.x, stride < 0.0 ? swing.y : 0.0);
	vec4 left_leg = texture(TEXTURE, clamp(left_uv, vec2(0.0), vec2(1.0)));
	vec4 right_leg = texture(TEXTURE, clamp(right_uv, vec2(0.0), vec2(1.0)));
	left_leg.a *= (1.0 - step(0.5, left_uv.x)) * step(0.0, left_uv.x) * step(left_uv.y, 1.0);
	right_leg.a *= step(0.5, right_uv.x) * step(right_uv.x, 1.0) * step(right_uv.y, 1.0);
	float alpha = left_leg.a + right_leg.a * (1.0 - left_leg.a);
	vec3 rgb = (left_leg.rgb * left_leg.a + right_leg.rgb * right_leg.a * (1.0 - left_leg.a)) / max(alpha, 0.0001);
	COLOR = tint * vec4(rgb, alpha);
}

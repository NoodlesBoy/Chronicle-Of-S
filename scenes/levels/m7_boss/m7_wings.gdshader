shader_type canvas_item;

uniform sampler2D command_pose : source_color, filter_linear_mipmap;
uniform float command_mix;
uniform bool command_left;
uniform float spread;
uniform float energy;
uniform float hit_flash;
uniform float opening;
varying vec4 sprite_tint;
const float WING_MARGIN = 1.12;

void vertex() {
	sprite_tint = COLOR;
	VERTEX.x *= WING_MARGIN;
}

void fragment() {
	vec2 source_uv = vec2(0.5 + (UV.x - 0.5) * WING_MARGIN, UV.y);
	vec2 idle_uv = source_uv;
	float side = sign(source_uv.x - 0.5);
	// Flex only the outer blade plates. The torso and legs sample the original pixels.
	float wing_weight = smoothstep(0.185, 0.25, abs(source_uv.x - 0.5));
	wing_weight *= 1.0 - smoothstep(0.47, 0.62, source_uv.y);
	vec2 hinge = vec2(0.5 + side * 0.16, 0.30);
	vec2 aspect = vec2(1.33333, 1.0);
	float angle = side * spread * wing_weight * (1.0 - command_mix);
	mat2 rotation = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	idle_uv = hinge + rotation * ((idle_uv - hinge) * aspect) / aspect;
	vec4 texel = texture(TEXTURE, idle_uv);
	texel.a *= step(0.0, idle_uv.x) * step(idle_uv.x, 1.0);

	if (command_mix > 0.0) {
		vec2 pose_uv = vec2(command_left ? 1.0 - source_uv.x : source_uv.x, source_uv.y);
		vec4 pose = texture(command_pose, pose_uv);
		pose.a *= step(0.0, pose_uv.x) * step(pose_uv.x, 1.0);
		float alpha = mix(texel.a, pose.a, command_mix);
		texel.rgb = mix(texel.rgb * texel.a, pose.rgb * pose.a, command_mix) / max(alpha, 0.001);
		texel.a = alpha;
	}

	float red_light = smoothstep(0.10, 0.5, texel.r - max(texel.g, texel.b));
	texel.rgb += vec3(0.28, 0.075, 0.018) * red_light * energy;
	float chest = 1.0 - smoothstep(0.03, 0.12, length((source_uv - vec2(0.506, 0.293)) * vec2(1.9, 1.0)));
	texel.rgb = mix(texel.rgb, vec3(0.24, 0.98, 0.71), red_light * chest * opening * 0.88);
	texel.rgb = mix(texel.rgb, vec3(1.0, 0.91, 0.84), hit_flash * 0.48);
	COLOR = sprite_tint * texel;
}

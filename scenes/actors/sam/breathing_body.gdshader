shader_type canvas_item;

// Breathing wave phases [-0.5 .. 1.5] driven by character_breathing.gd
uniform float chest_breath : hint_range(-0.5, 1.5) = 0.0;
uniform float belly_breath : hint_range(-0.5, 1.5) = 0.0;
uniform float head_breath : hint_range(-0.5, 1.5) = 0.0;

// Universal UV coordinates (0.0 to 1.0) so this shader works on ANY character resolution!
uniform vec2 chest_center_uv = vec2(0.628, 0.420);
uniform vec2 chest_radius_uv = vec2(0.062, 0.025);
uniform vec2 chest_dir = vec2(-0.55, -0.45);

uniform vec2 belly_center_uv = vec2(0.635, 0.467);
uniform vec2 belly_radius_uv = vec2(0.047, 0.026);
uniform vec2 belly_dir = vec2(-0.45, 0.12);

// Vertical pinning: feet/ground pinned below pin_bottom_uv, torso lifted above lift_top_uv
uniform float pin_bottom_uv : hint_range(0.0, 1.0) = 0.542;
uniform float lift_top_uv : hint_range(0.0, 1.0) = 0.425;
uniform float head_split_uv : hint_range(0.0, 1.0) = 0.383;

// Amplitudes (normalized relative to texture height)
uniform float chest_swell : hint_range(0.0, 0.02) = 0.0025;
uniform float belly_swell : hint_range(0.0, 0.02) = 0.0021;
uniform float body_lift : hint_range(0.0, 0.02) = 0.0020;
uniform float head_bob : hint_range(0.0, 0.01) = 0.0007;
uniform float volume_highlight : hint_range(0.0, 0.1) = 0.025;

void fragment() {
	// 1. Plant legs firmly on ground; lift torso smoothly
	float upper_mask = smoothstep(pin_bottom_uv, lift_top_uv, UV.y);
	float head_mask = smoothstep(lift_top_uv, head_split_uv, UV.y);
	float lift_mix = mix(chest_breath, head_breath, head_mask);

	vec2 disp_uv = vec2(0.0, 0.0);
	disp_uv.y -= body_lift * lift_mix * upper_mask;

	// 2. Chest heave (radial expansion + directional push)
	vec2 d_chest = (UV - chest_center_uv) / max(chest_radius_uv, vec2(0.001));
	float chest_w = exp(-dot(d_chest, d_chest) * 1.35);
	disp_uv += vec2(d_chest.x, d_chest.y * 0.85) * 2.1 * chest_w * chest_swell * chest_breath;
	disp_uv += chest_dir * 0.65 * chest_w * chest_swell * chest_breath;

	// 3. Belly heave
	vec2 d_belly = (UV - belly_center_uv) / max(belly_radius_uv, vec2(0.001));
	float belly_w = exp(-dot(d_belly, d_belly) * 1.45);
	disp_uv += vec2(d_belly.x, d_belly.y * 0.70) * 2.1 * belly_w * belly_swell * belly_breath;
	disp_uv += belly_dir * 0.55 * belly_w * belly_swell * belly_breath;

	// 4. Head bob
	disp_uv.y -= head_bob * head_breath * head_mask;

	// Displace UV & sample texture
	vec2 sample_uv = clamp(UV - disp_uv, vec2(0.0), vec2(1.0));
	vec4 tex = texture(TEXTURE, sample_uv);

	// Volume specular highlight pulse
	float highlight_mask = clamp(chest_w * 0.75 + belly_w * 0.45, 0.0, 1.0);
	tex.rgb *= 1.0 + volume_highlight * highlight_mask * chest_breath;

	COLOR = tex;
}

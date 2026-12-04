shader_type canvas_item;
render_mode blend_add, unshaded;

uniform sampler2D grain : repeat_enable, filter_linear;
uniform vec2 horizontal_span = vec2(-620.0, 2840.0);
uniform int surface = 0;
uniform vec4 room_light : source_color = vec4(0.28, 0.75, 1.0, 1.0);
uniform vec4 pulse_light : source_color = vec4(1.0, 0.59, 0.79, 1.0);
// Sweep origin, distance to wave front, power, direction (0 for bilateral).
uniform vec4 sweep = vec4(0.0);
// Reflected anchor, horizontal radius, power, shoulder bias.
uniform vec4 contact = vec4(0.0);
uniform vec4 contact_light : source_color = vec4(1.0);
uniform float idle_power = 0.0;
uniform float clock = 0.0;

void fragment() {
	float x = horizontal_span.x + horizontal_span.y * UV.x;
	float depth = surface == 1 ? 1.0 - UV.y : UV.y;
	float delta_x = x - sweep.x;
	float travel = sweep.w == 0.0 ? abs(delta_x) : delta_x * sweep.w;
	float direction_mask = sweep.w == 0.0 ? 1.0 : smoothstep(-30.0, 5.0, travel);
	float noise = texture(grain, vec2(x * 0.004 - clock * 0.025, UV.y * 1.72)).r;
	float wave = (travel - sweep.y + (noise - 0.5) * 31.0);
	float front = exp(-abs(wave) / 43.0) * direction_mask * sweep.z;
	float wake = exp(-abs(wave + 89.0) / 97.0) * direction_mask * sweep.z * 0.34;
	float local_x = (x - contact.x) / max(1.0, contact.y);
	float local = exp(-abs(local_x) * 2.35) * contact.z;
	local *= exp(-abs(depth - contact.w) / (surface == 2 ? 0.50 : 0.21));

	float plate = fract((x + 620.0) / 112.0);
	float inset = smoothstep(0.04, 0.15, plate) * (1.0 - smoothstep(0.87, 0.98, plate));
	float scratches = 0.47 + 0.53 * texture(grain, vec2(x * 0.013, depth * 1.9)).g;
	vec3 energy;
	if (surface == 2) {
		// Light diffuses down from the existing overhead steel into the far wall.
		float rib = fract((x + 620.0) / 386.0);
		float shaft = exp(-abs(rib - 0.44 - depth * 0.11) / (0.14 + depth * 0.12));
		float haze = (1.0 - smoothstep(0.06, 0.95, depth)) * (0.19 + shaft * 0.81) * scratches;
		energy = room_light.rgb * idle_power * haze * 0.69;
		energy += pulse_light.rgb * (front + wake) * haze * 0.60;
		energy += contact_light.rgb * local * scratches * 0.12;
	} else {
		float edge = exp(-depth * 15.2) * 0.51;
		float reflection = exp(-depth * 5.65) * scratches * 0.36;
		float seam = (edge + reflection) * inset;
		energy = room_light.rgb * idle_power * seam;
		energy += pulse_light.rgb * (front + wake) * (seam * 0.80 + reflection * 0.50);
		energy += contact_light.rgb * local * (0.32 + scratches * 0.45);
	}
	COLOR = vec4(energy, 1.0);
}

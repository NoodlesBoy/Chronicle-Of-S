shader_type canvas_item;
render_mode unshaded, blend_add;
varying vec4 ghost_tint;
void vertex() { ghost_tint = COLOR; }
void fragment() {
	float silhouette = texture(TEXTURE, UV).a;
	COLOR = vec4(ghost_tint.rgb, silhouette * ghost_tint.a);
}

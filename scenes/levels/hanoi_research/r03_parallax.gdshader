shader_type canvas_item;
render_mode unshaded;
uniform sampler2D atlas_texture : source_color, filter_nearest;
uniform float layer_index = 0.0;
uniform float atlas_rows = 3.0;
uniform vec2 camera_shift = vec2(0.0);
uniform float brightness = 0.7;
uniform float sharpness : hint_range(0.0, 1.5) = 1.0;

// Sample exact texel centres and never let a sharpening tap cross atlas rows.
vec4 sample_layer(vec2 pixel, vec2 lower, vec2 upper, vec2 atlas_size) {
 return texture(atlas_texture, (clamp(pixel, lower, upper) + 0.5) / atlas_size);
}

void fragment() {
 vec2 p = UV + camera_shift;
 p.x = 1.0 - abs(mod(p.x, 2.0) - 1.0);
 vec2 atlas_size = vec2(textureSize(atlas_texture, 0));
 float row_height = floor(atlas_size.y / atlas_rows);
 vec2 lower = vec2(0.0, layer_index * row_height);
 vec2 upper = vec2(atlas_size.x - 1.0, lower.y + row_height - 1.0);
 vec2 pixel = floor(vec2(p.x * atlas_size.x, clamp(p.y, 0.0, 1.0) * row_height)) + lower;
 vec4 art = sample_layer(pixel, lower, upper, atlas_size);
 vec4 left = sample_layer(pixel + vec2(-1.0, 0.0), lower, upper, atlas_size);
 vec4 right = sample_layer(pixel + vec2(1.0, 0.0), lower, upper, atlas_size);
 vec4 up = sample_layer(pixel + vec2(0.0, -1.0), lower, upper, atlas_size);
 vec4 down = sample_layer(pixel + vec2(0.0, 1.0), lower, upper, atlas_size);
 // Ignore transparent neighbours to avoid dark fringes on cables and pillars.
 vec3 average = (left.rgb * left.a + right.rgb * right.a + up.rgb * up.a + down.rgb * down.a
  + art.rgb * 0.001) / (left.a + right.a + up.a + down.a + 0.001);
 vec3 detail = clamp((art.rgb - average) * sharpness, vec3(-0.08), vec3(0.08));
 COLOR = vec4(clamp(art.rgb + detail, vec3(0.0), vec3(1.0)) * brightness, art.a);
}

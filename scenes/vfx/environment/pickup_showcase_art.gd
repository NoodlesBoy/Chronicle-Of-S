extends Node2D
## Shared item lighting and one-way scan for the Hanoi and Da Nang pickup panels.

const HALO := preload("res://scenes/vfx/environment/pickup_showcase_halo.gdshader")
const SCAN := preload("res://scenes/vfx/environment/pickup_showcase_scan.gdshader")
const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")

static var _used_rect_cache: Dictionary = {}

var source: Sprite2D
var result: Sprite2D
var halo: Sprite2D
var _halo_material: ShaderMaterial
var _current_shape := Vector2(0.72, 1.0)


func configure(original: Texture2D, evolved: Texture2D, accent: Color) -> void:
	halo = Sprite2D.new()
	halo.name = "PickupHalo"
	halo.texture = PARTICLES.soft_texture()
	halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_halo_material = ShaderMaterial.new()
	_halo_material.shader = HALO
	_halo_material.set_shader_parameter("accent", accent)
	halo.material = _halo_material
	add_child(halo)
	source = _make_sprite(original, accent, false)
	result = _make_sprite(evolved, accent, true)
	_current_shape = _shape(source)
	if result != null:
		var shape := _shape(result)
		_current_shape = Vector2(maxf(_current_shape.x, shape.x), maxf(_current_shape.y, shape.y))


static func precompute_crop_rect(texture: Texture2D) -> Rect2:
	if texture == null:
		return Rect2()
	var full := texture.get_size()
	var key: String = texture.resource_path if not texture.resource_path.is_empty() else str(texture.get_instance_id())
	if _used_rect_cache.has(key):
		return _used_rect_cache[key]
	var rect := Rect2(Vector2.ZERO, full)
	var image := texture.get_image()
	if image != null and not image.is_empty():
		if image.is_compressed():
			image.decompress()
		if not image.is_compressed():
			var used := Rect2(image.get_used_rect())
			if used.has_area():
				rect = used
	_used_rect_cache[key] = rect
	return rect


func _make_sprite(texture: Texture2D, accent: Color, incoming: bool) -> Sprite2D:
	if texture == null:
		return null
	var sprite := Sprite2D.new()
	sprite.name = "ResultSprite" if incoming else "SourceSprite"
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var full := texture.get_size()
	var rect := precompute_crop_rect(texture)
	sprite.region_enabled = true
	sprite.region_rect = rect
	sprite.region_filter_clip_enabled = true
	var material := ShaderMaterial.new()
	material.shader = SCAN
	material.set_shader_parameter("accent", accent)
	material.set_shader_parameter("crop_origin", rect.position / full)
	material.set_shader_parameter("crop_size", rect.size / full)
	material.set_shader_parameter("image_shape", rect.size / maxf(rect.size.x, rect.size.y))
	material.set_shader_parameter("incoming", incoming)
	sprite.material = material
	sprite.hide()
	add_child(sprite)
	return sprite


func _shape(sprite: Sprite2D) -> Vector2:
	if sprite == null:
		return Vector2(0.72, 1.0)
	var dimensions := sprite.region_rect.size
	return dimensions / maxf(dimensions.x, dimensions.y)


func present(clock: float, extent: float, entrance: float, scan: float, spark: float) -> void:
	var center := lerpf(-0.61, 0.61, scan)
	var sweeping := smoothstep(0.02, 0.11, scan) * (1.0 - smoothstep(0.90, 0.99, scan))
	var halo_extent := _current_shape * extent * Vector2(1.12, 1.10) + Vector2(116.0, 95.0)
	halo.scale = halo_extent / halo.texture.get_size()
	_halo_material.set_shader_parameter("clock", clock)
	_halo_material.set_shader_parameter("presence", entrance)
	_halo_material.set_shader_parameter("scan_y", center * extent * 2.0 / halo_extent.y)
	_halo_material.set_shader_parameter("scan_gain", sweeping)
	_halo_material.set_shader_parameter("kick", spark)
	_set_sprite(source, extent, entrance, center, sweeping, result == null or scan < 0.999)
	_set_sprite(result, extent, entrance, center, sweeping, scan > 0.001)


func _set_sprite(sprite: Sprite2D, extent: float, alpha: float, center: float, shine: float, visible_now: bool) -> void:
	if sprite == null:
		return
	sprite.visible = visible_now
	if not visible_now:
		return
	var size := sprite.region_rect.size
	sprite.scale = Vector2.ONE * extent / maxf(size.x, size.y)
	sprite.self_modulate.a = alpha
	var material := sprite.material as ShaderMaterial
	material.set_shader_parameter("scan_center", center)
	material.set_shader_parameter("scan_gain", shine)

@tool
extends RefCounted
## Baked surface textures for authored map architecture. The face and beveled
## edges repeat at native scale so a full-height door and a narrow rail share art.

const PANEL_SIZE := 80
const EDGE := 6
static var _box: StyleBoxTexture
static var _bulkhead: ImageTexture
static var _rail: ImageTexture

static func plate(canvas: CanvasItem, bounds: Rect2, metal: Color) -> void:
	if _box == null:
		_box = _make_box(_bake_steel())
	_draw_surface(canvas, bounds, Color(metal.lightened(0.19), metal.a), _box)

static func _make_box(texture: Texture2D) -> StyleBoxTexture:
	var surface := StyleBoxTexture.new()
	surface.texture = texture
	surface.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	surface.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return surface

static func _draw_surface(canvas: CanvasItem, bounds: Rect2, tint: Color, surface: StyleBoxTexture) -> void:
	if not bounds.has_area():
		return
	var horizontal := minf(EDGE, bounds.size.x * 0.36)
	var vertical := minf(EDGE, bounds.size.y * 0.36)
	surface.set_texture_margin(SIDE_LEFT, horizontal)
	surface.set_texture_margin(SIDE_RIGHT, horizontal)
	surface.set_texture_margin(SIDE_TOP, vertical)
	surface.set_texture_margin(SIDE_BOTTOM, vertical)
	surface.modulate_color = tint
	canvas.draw_style_box(surface, bounds)

static func bulkhead_texture() -> Texture2D:
	if _bulkhead == null:
		_bulkhead = _bake_bulkhead()
	return _bulkhead

static func rail_texture() -> Texture2D:
	if _rail == null:
		_rail = _bake_rail()
	return _rail

static func warm_steel() -> void:
	if _box == null:
		_box = _make_box(_bake_steel())

@warning_ignore("integer_division")
static func _bake_steel() -> ImageTexture:
	var raster := Image.create(PANEL_SIZE, PANEL_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(PANEL_SIZE):
		for x in range(PANEL_SIZE):
			var brush := _grain(x / 13, y) * 0.058 + _grain(x / 26, y / 3) * 0.065
			var wear := _grain(x / 7, y / 11) * 0.067
			var light := 0.72 + brush + wear + _grain(x, y) * 0.084
			var value := clampf(light * _bevel_light(x, y), 0.11, 1.0)
			raster.set_pixel(x, y, Color(value * 0.95, value * 0.98, value, 1.0))
	return ImageTexture.create_from_image(raster)

@warning_ignore("integer_division")
static func _bake_bulkhead() -> ImageTexture:
	const WIDTH := 128
	const HEIGHT := 56
	var surface := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var vertical := mini(y, HEIGHT - 1 - y)
			var side := mini(x, WIDTH - 1 - x)
			var inset := minf(float(vertical), float(side) + 3.0)
			var value := lerpf(0.33, 0.16, float(y) / float(HEIGHT - 1))
			value += _grain(x / 12, y) * 0.04 + _grain(x, y) * 0.052
			value += _grain(x / 11, y / 7) * 0.065
			if inset < 2.0 or side < 1:
				value *= 0.49
			elif inset < 4.0:
				value *= 1.45 if y < HEIGHT / 2 else 0.78
			elif inset < 7.0:
				value *= 0.65
			# Eased end seams, with cool steel and dark scuffs set into the paint.
			if side == 2 or side == 6:
				value *= 0.69
			var rivet := Vector2(side - 10, vertical - 10)
			if rivet.length_squared() < 7.0:
				value *= 1.63 if rivet.y <= 0 else 0.50
			surface.set_pixel(x, y, Color(value * 0.72, value * 0.88, value))
	return ImageTexture.create_from_image(surface)

@warning_ignore("integer_division")
static func _bake_rail() -> ImageTexture:
	const WIDTH := 96
	var rail := Image.create(WIDTH, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(WIDTH):
			var edge := mini(y, 15 - y)
			var light := lerpf(0.28, 0.16, float(y) / 15.0)
			light += _grain(x, y) * 0.047 + _grain(x / 8, y) * 0.041
			if edge == 0 or x < 2:
				light *= 0.59
			elif y == 3:
				light *= 1.77
			elif y == 4 or y == 11:
				light *= 0.66
			var screw := Vector2(x - 84, y - 8)
			if screw.length_squared() < 5.0:
				light = 0.46 if screw.y < 0.0 else 0.19
			rail.set_pixel(x, y, Color(light * 0.76, light * 0.93, light))
	return ImageTexture.create_from_image(rail)

static func _grain(x: int, y: int) -> float:
	var bits := ((x + 37) * 73856093) ^ ((y + 83) * 19349663)
	return float((bits ^ (bits >> 11)) & 1023) / 1023.0 - 0.5

static func _bevel_light(x: int, y: int) -> float:
	var left := mini(x, PANEL_SIZE - 1 - x)
	var up := mini(y, PANEL_SIZE - 1 - y)
	var edge := mini(left, up)
	if edge >= EDGE:
		return 1.0
	if edge == 0:
		return 0.48
	if edge == 1:
		if y < EDGE:
			return 1.45
		return 1.18 if x < EDGE else 0.57
	if edge == 2:
		return 1.22 if y < EDGE or x < EDGE else 0.69
	if edge == 5:
		return 0.67
	return 0.93

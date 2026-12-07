@tool
extends Node2D

## Bright daylight pixel-art laboratory backdrop for Hanoi_R01.
## Tiles cleanly horizontally across the room with gentle parallax while keeping
## the painted floor aligned with R01's main floor (y = 1140).

const GRADE := preload("res://scenes/levels/htc_boss/foundry_grade.gdshader")

@export var bounds := Rect2(-4664, 320, 12024, 1060)
@export var painting: Texture2D
@export_range(0.0, 1.0, 0.01) var parallax_x: float = 0.95
@export var floor_y: float = 1140.0
@export var ceiling_y: float = 400.0
@export var base_fill_color: Color = Color(0.08, 0.11, 0.16, 1.0)
@export var lower_pit_color: Color = Color(0.05, 0.07, 0.11, 1.0)

var _elapsed: float = 0.0
var _redraw_accum: float = 0.0
var _last_view := Rect2()
var _sprite: Sprite2D

func _ready() -> void:
	_setup_sprite()
	set_process(not Engine.is_editor_hint())
	queue_redraw()

func _setup_sprite() -> void:
	if is_instance_valid(_sprite):
		_sprite.queue_free()
		_sprite = null
	if painting == null:
		return
	_sprite = Sprite2D.new()
	_sprite.name = "BrightLabPainting"
	_sprite.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_sprite.texture = painting
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_sprite.region_enabled = true
	if not OS.has_feature("web"):
		var light_material := ShaderMaterial.new()
		light_material.shader = GRADE
		light_material.set_shader_parameter("overlay_only", true)
		_sprite.material = light_material
	add_child(_sprite)
	_update_sprite_layout(bounds)

func _update_sprite_layout(view_rect: Rect2) -> void:
	if not is_instance_valid(_sprite) or painting == null:
		return
	var tex_size: Vector2 = painting.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	# Scale so the interior wall spans cleanly from ceiling_y to floor_y (740px),
	# with slight vertical overlap into the ceiling/floor strips.
	var interior_h: float = maxf(floor_y - ceiling_y, 320.0)
	var scale_factor: float = (interior_h + 64.0) / tex_size.y
	var draw_y: float = ceiling_y - 32.0
	_sprite.scale = Vector2(scale_factor, scale_factor)

	var window := bounds.intersection(view_rect)
	if not window.has_area():
		window = bounds
	# Pad slightly horizontally so panning never exposes an edge
	var left_x: float = maxf(bounds.position.x, window.position.x - 64.0)
	var right_x: float = minf(bounds.end.x, window.end.x + 64.0)
	var span_w: float = maxf(right_x - left_x, 64.0)

	var cam_center_x: float = view_rect.get_center().x
	var room_center_x: float = bounds.get_center().x
	var parallax_offset_px: float = (cam_center_x - room_center_x) * (1.0 - parallax_x)
	var region_x: float = (left_x - parallax_offset_px) / scale_factor
	var region_w: float = span_w / scale_factor

	_sprite.position = Vector2(left_x, draw_y)
	_sprite.region_rect = Rect2(region_x, 0.0, region_w, tex_size.y)

func _process(delta: float) -> void:
	_elapsed += delta
	var view_rect := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	if not view_rect.is_equal_approx(_last_view):
		_last_view = view_rect
		_update_sprite_layout(view_rect)
	_redraw_accum += delta
	var step := 0.15 if OS.has_feature("web") else 0.066
	if _redraw_accum >= step:
		_redraw_accum = 0.0
		queue_redraw()

func _draw() -> void:
	# Clean white-ivory base behind the entire room + soft cool-gray below floor level
	draw_rect(bounds, base_fill_color, true)
	if bounds.end.y > floor_y:
		draw_rect(Rect2(bounds.position.x, floor_y, bounds.size.x, bounds.end.y - floor_y), lower_pit_color, true)

	# Subtle sunlit daylight motes floating in the bright laboratory air
	var viewport_bounds := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var visible_area := bounds.intersection(viewport_bounds)
	if not visible_area.has_area():
		return
	var local_start := visible_area.position - bounds.position
	var local_end := visible_area.end - bounds.position
	for row in range(floori(local_start.y / 720.0), ceili(local_end.y / 720.0)):
		for col in range(floori(local_start.x / 1280.0), ceili(local_end.x / 1280.0)):
			var origin := bounds.position + Vector2(col * 1280.0, row * 720.0)
			for i in range(18):
				var x := fposmod(i * 131.7 + row * 97.0 + _elapsed * (4.0 + float(i % 3)), 1280.0)
				var y := 720.0 - fposmod(i * 53.3 + col * 67.0 + _elapsed * (3.0 + float(i % 5)), 720.0)
				var pt := origin + Vector2(x, y)
				if visible_area.has_point(pt) and pt.y < floor_y and pt.y > ceiling_y:
					var a := 0.16 + 0.10 * sin(_elapsed * 1.4 + float(i))
					var sz := 2.8 + float(i % 2) * 1.2
					draw_rect(Rect2(pt.x - sz * 0.5, pt.y - sz * 0.5, sz, sz), Color(1.0, 1.0, 1.0, a), true)

@tool
extends Node2D

const GRADE := preload("res://scenes/levels/htc_boss/foundry_grade.gdshader")
const SHADE := Color(0.018, 0.03, 0.055, 0.12)

@export var bounds := Rect2(0, 0, 1280, 720)
@export var painting: Texture2D
@export_range(0.0, 1.0, 0.01) var parallax_speed_scale: float = 0.96

var elapsed := 0.0
var _redraw_accum := 0.0
var _last_view := Rect2()
var plate: Sprite2D
var source: Rect2

func _ready() -> void:
	if painting == null:
		return
	plate = Sprite2D.new()
	plate.name = "FoundryPainting"
	plate.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	plate.texture = painting
	plate.centered = false
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plate.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	source = Rect2(Vector2.ZERO, painting.get_size())
	if painting.resource_path.ends_with("/r01.png"):
		source.size.y = floorf(source.size.y * 0.39)
	plate.region_enabled = true
	plate.region_rect = source
	position_plate(bounds)
	plate.show_behind_parent = true
	if not OS.has_feature("web"):
		var grade := ShaderMaterial.new()
		grade.shader = GRADE
		plate.material = grade
	add_child(plate)
	set_process(not Engine.is_editor_hint())

func position_plate(view: Rect2) -> void:
	var window := bounds.intersection(view)
	if not window.has_area():
		return
	# Keep a fixed, height-matched painting in world space. Wide rooms mirror only
	# the horizontal continuation instead of sliding a single plate with the camera.
	var factor := bounds.size.y / source.size.y
	var camera_drift := (view.get_center().x - bounds.get_center().x) * (1.0 - parallax_speed_scale)
	var region_origin := Vector2(source.get_center().x + (window.position.x - bounds.get_center().x - camera_drift) / factor,
		source.position.y + (window.position.y - bounds.position.y) / factor)
	plate.scale = Vector2.ONE * factor
	plate.region_rect = Rect2(region_origin, window.size / factor)
	plate.position = window.position


func _process(delta: float) -> void:
	var view := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	if plate != null and not view.is_equal_approx(_last_view):
		_last_view = view
		position_plate(view)
	elapsed += delta
	_redraw_accum += delta
	var step := 0.15 if OS.has_feature("web") else 0.066
	if _redraw_accum >= step:
		_redraw_accum = 0.0
		queue_redraw()

func _draw() -> void:
	draw_rect(bounds, SHADE)
	# Distribute faint motes per M7-sized area, culling offscreen cells; draw_rect avoids AA mesh overhead on 1px dots.
	var viewport_bounds := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var visible_area := bounds.intersection(viewport_bounds)
	if not visible_area.has_area():
		return
	var local_start := visible_area.position - bounds.position
	var local_end := visible_area.end - bounds.position
	for row in range(floori(local_start.y / 720), ceili(local_end.y / 720)):
		for col in range(floori(local_start.x / 1280), ceili(local_end.x / 1280)):
			var origin := bounds.position + Vector2(col * 1280, row * 720)
			for i in range(24):
				var x := fposmod(i * 113.7 + row * 97.0 + elapsed * (3 + i % 4), 1280)
				var y := 720 - fposmod(i * 47.3 + col * 67.0 + elapsed * (5 + i % 7), 720)
				var point := origin + Vector2(x, y)
				if visible_area.has_point(point):
					var sz := 1.6 + (i % 3) * 0.5
					draw_rect(Rect2(point.x - sz * 0.5, point.y - sz * 0.5, sz, sz), Color("#739bbd", 0.11 + 0.09 * sin(elapsed + i)), true)

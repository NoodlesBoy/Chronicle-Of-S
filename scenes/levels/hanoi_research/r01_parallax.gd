@tool
extends "res://scenes/levels/hanoi_research/zone_backdrop_art.gd"

## Camera-relative three-plane backdrop. Only R01 uses this script.
## Ratios are apparent world movement: distant 6%, middle 19%, near 34%.
const LAYER_SHADER = preload("res://scenes/levels/hanoi_research/r01_parallax.gdshader")
var _planes: Array[Dictionary] = []
var _last_rect := Rect2()
var _last_offset := Vector2(INF, INF)

func _ready() -> void:
	if visible or Engine.is_editor_hint():
		_build_planes()
		queue_redraw()

func _build_planes() -> void:
	for plane in _planes:
		plane.node.free()
	_planes.clear()
	_last_rect = zone_rect
	_add_plane("Far_Chambers", "R01", 0.06, 1.22, -0.11,
		Color("17121c"), Color("54404a"))
	_add_plane("Mid_Structure", "R01_FAR", 0.19, 1.05, 0.0,
		Color("18121b"), Color("60424b"))
	_add_plane("Near_Laboratory", "R01_MID", 0.34, 0.85, 0.15,
		Color("1a141c"), Color("75503e"))

func _add_plane(label: String, texture_key: String, ratio: float,
		height_ratio: float, top_ratio: float, dark: Color, light: Color) -> void:
	var tex: Texture2D = NEW_BG_TEXTURES.get_zone_texture(texture_key)
	if tex == null:
		return
	var image_height: float = zone_rect.size.y * height_ratio
	var image_width: float = image_height * tex.get_width() / float(tex.get_height())
	var panel := ColorRect.new()
	panel.name = label
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = zone_rect.position
	panel.size = zone_rect.size
	var mat := ShaderMaterial.new()
	mat.shader = LAYER_SHADER
	mat.set_shader_parameter("layer_texture", tex)
	mat.set_shader_parameter("uv_scale", zone_rect.size / Vector2(image_width, image_height))
	mat.set_shader_parameter("vertical_origin", top_ratio / height_ratio)
	mat.set_shader_parameter("shadow_tone", Vector3(dark.r, dark.g, dark.b))
	mat.set_shader_parameter("light_tone", Vector3(light.r, light.g, light.b))
	panel.material = mat
	add_child(panel)
	_planes.append({"node": panel, "material": mat, "ratio": ratio,
		"image_size": Vector2(image_width, image_height)})

func _process(_delta: float) -> void:
	if not visible and not Engine.is_editor_hint():
		return
	if _planes.is_empty() or _last_rect != zone_rect:
		_build_planes()
		_last_offset = Vector2(INF, INF)
	var camera := get_viewport().get_camera_2d()
	var offset := Vector2.ZERO
	if camera != null and not Engine.is_editor_hint():
		offset = to_local(camera.get_screen_center_position()) - zone_rect.get_center()
	if offset.is_equal_approx(_last_offset):
		return
	_last_offset = offset
	for plane in _planes:
		plane.node.visible = use_new_concept_bg
		# Moving the sampling window opposite to camera travel makes each plane
		# track the camera by (1-ratio), while geometry stays clipped to the room.
		var shift: Vector2 = -offset * (1.0 - float(plane.ratio)) / plane.image_size
		# Keep vertical coverage at both camera bounds; horizontal depth is dominant.
		shift.y *= 0.15
		plane.material.set_shader_parameter("camera_shift", shift)

func _draw() -> void:
	if not use_new_concept_bg:
		super._draw()
		return
	# Opaque base also covers transparent edges in the source art.
	draw_rect(zone_rect, Color("17121c"))

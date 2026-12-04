@tool
extends StaticBody2D

## Optional polygon override for room instances. Empty keeps the collider authored in the scene.
@export var polygon := PackedVector2Array():
	set(value):
		polygon = value
		if is_node_ready() and not polygon.is_empty():
			$CollisionPolygon2D.polygon = polygon
			refresh_visuals()

@export var fill_color := Color(0.102, 0.1725, 0.2431, 1.0):
	set(value):
		fill_color = value
		if is_node_ready():
			refresh_visuals()

@export var border_color := Color(0.4941, 0.6784, 0.6824, 1.0):
	set(value):
		border_color = value
		if is_node_ready():
			refresh_visuals()

@export var border_width := 2.0:
	set(value):
		border_width = maxf(value, 0.0)
		if is_node_ready():
			refresh_visuals()

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")
const DEFAULT_FILL_TEX := preload("res://assets/environment/lab_tiles/terrain_fill.png")
const DEFAULT_BORDER_TEX := preload("res://assets/environment/lab_tiles/floor_trim.png")

@export var fill_texture: Texture2D = DEFAULT_FILL_TEX:
	set(value):
		fill_texture = value
		if is_node_ready():
			refresh_visuals()

@export var border_texture: Texture2D = DEFAULT_BORDER_TEX:
	set(value):
		border_texture = value
		if is_node_ready():
			refresh_visuals()

## Recessed metal sheets and a brushed edge for Map 1 service corridors.
@export var weathered_panels := false:
	set(value):
		weathered_panels = value
		if is_node_ready():
			refresh_visuals()

func _ready() -> void:
	if fill_texture == null:
		fill_texture = DEFAULT_FILL_TEX
	if border_texture == null:
		border_texture = DEFAULT_BORDER_TEX
	if not polygon.is_empty():
		$CollisionPolygon2D.polygon = polygon
	refresh_visuals()
	if Engine.is_editor_hint():
		set_process(true)
	else:
		set_process(false)

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		set_process(false)
		return
	var collider := get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
	var fill := get_node_or_null("Fill") as Polygon2D
	if collider != null and fill != null and (collider.polygon != fill.polygon or fill.uv.size() != collider.polygon.size() or fill.texture == null):
		refresh_visuals()

func refresh_visuals() -> void:
	var collider := get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
	if collider == null:
		return
	var poly := collider.polygon
	var fill := get_node_or_null("Fill") as Polygon2D
	if fill != null:
		fill.polygon = poly
		var tex_fill := fill_texture if fill_texture != null else DEFAULT_FILL_TEX
		if weathered_panels:
			tex_fill = SURFACE_ART.bulkhead_texture()
		if tex_fill != null and poly.size() > 0:
			var min_pt := poly[0]
			for pt in poly:
				min_pt.x = minf(min_pt.x, pt.x)
				min_pt.y = minf(min_pt.y, pt.y)
			var uvs := PackedVector2Array()
			uvs.resize(poly.size())
			for i in range(poly.size()):
				uvs[i] = poly[i] - min_pt
			fill.uv = uvs
			fill.texture = tex_fill
			fill.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			fill.color = Color.WHITE
		else:
			fill.uv = PackedVector2Array()
			fill.texture = null
			fill.color = fill_color
	var border := get_node_or_null("Border") as Line2D
	if border != null:
		var pts := PackedVector2Array(poly)
		if pts.size() > 2:
			pts.append(pts[0])
		border.points = pts
		var tex_border := border_texture if border_texture != null else DEFAULT_BORDER_TEX
		if weathered_panels:
			tex_border = SURFACE_ART.rail_texture()
		if tex_border != null:
			border.texture = tex_border
			border.texture_mode = Line2D.LINE_TEXTURE_TILE
			border.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			border.width = maxf(border_width, 16.0)
			border.default_color = Color.WHITE
		else:
			border.texture = null
			border.texture_mode = Line2D.LINE_TEXTURE_NONE
			border.width = border_width
			border.default_color = border_color

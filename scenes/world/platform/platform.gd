@tool
extends StaticBody2D

@export var size := Vector2(160, 24):
	set(value):
		size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		if is_node_ready():
			refresh_geometry()
# Only thin platform prefabs opt into Sam's down+jump collision exception and one-way jump-through from below.
@export var drop_through_enabled := true:
	set(value):
		drop_through_enabled = value
		if is_node_ready():
			refresh_geometry()
@export_range(1.0, 100.0, 1.0) var drop_through_max_thickness := 40.0:
	set(value):
		drop_through_max_thickness = value
		if is_node_ready():
			refresh_geometry()

@export var fill_color := Color("1a2c3e"):
	set(value):
		fill_color = value
		if is_node_ready():
			refresh_geometry()
@export var edge_color := Color("7eadae"):
	set(value):
		edge_color = value
		if is_node_ready():
			refresh_geometry()
@export var is_wood_plank := false:
	set(value):
		is_wood_plank = value
		if is_node_ready():
			refresh_geometry()
			queue_redraw()
@export var use_lab_overlay := false:
	set(value):
		use_lab_overlay = value
		if is_node_ready():
			refresh_geometry()
			queue_redraw()
@export var visual_offset := Vector2.ZERO:
	set(value):
		visual_offset = value
		if is_node_ready():
			refresh_geometry()
const DEFAULT_PLATFORM_TEX := preload("res://assets/environment/lab_tiles/platform.png")
const DEFAULT_FILL_TEX := preload("res://assets/environment/lab_tiles/terrain_fill.png")
const DEFAULT_EDGE_TEX := preload("res://assets/environment/lab_tiles/floor_trim.png")

@export var platform_texture: Texture2D = DEFAULT_PLATFORM_TEX:
	set(value):
		platform_texture = value
		if is_node_ready():
			refresh_geometry()
@export var fill_texture: Texture2D = DEFAULT_FILL_TEX:
	set(value):
		fill_texture = value
		if is_node_ready():
			refresh_geometry()
@export var edge_texture: Texture2D = DEFAULT_EDGE_TEX:
	set(value):
		edge_texture = value
		if is_node_ready():
			refresh_geometry()

func _ready() -> void:
	if platform_texture == null:
		platform_texture = DEFAULT_PLATFORM_TEX
	if fill_texture == null:
		fill_texture = DEFAULT_FILL_TEX
	if edge_texture == null:
		edge_texture = DEFAULT_EDGE_TEX
	refresh_geometry()

func refresh_geometry() -> void:
	var half := size * 0.5
	$CollisionShape2D.shape.size = size
	$CollisionShape2D.one_way_collision = can_drop_through()
	$CollisionShape2D.one_way_collision_margin = 8.0
	var tex_fill := fill_texture if fill_texture != null else DEFAULT_FILL_TEX
	var tex_edge := edge_texture if edge_texture != null else DEFAULT_EDGE_TEX
	var tex_plat := platform_texture if platform_texture != null else DEFAULT_PLATFORM_TEX
	if is_wood_plank:
		$Visuals/Fill.visible = false
		$Visuals/TopEdge.visible = false
		queue_redraw()
	elif tex_fill != null and (size.y >= 110.0 or size.x >= 700.0):
		$Visuals/Fill.visible = true
		$Visuals/Fill.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
		$Visuals/Fill.uv = PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(size.x, 0.0),
			Vector2(size.x, size.y),
			Vector2(0.0, size.y)
		])
		$Visuals/Fill.texture = tex_fill
		$Visuals/Fill.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		$Visuals/Fill.color = Color.WHITE
		$Visuals/TopEdge.visible = true
		$Visuals/TopEdge.points = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y), -half])
		if tex_edge != null:
			$Visuals/TopEdge.texture = tex_edge
			$Visuals/TopEdge.texture_mode = Line2D.LINE_TEXTURE_TILE
			$Visuals/TopEdge.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			$Visuals/TopEdge.width = 16.0
			$Visuals/TopEdge.default_color = Color.WHITE
		else:
			$Visuals/TopEdge.texture = null
			$Visuals/TopEdge.width = 2.0
			$Visuals/TopEdge.default_color = edge_color
	elif tex_plat != null:
		$Visuals.position = visual_offset
		$Visuals/Fill.visible = true
		var draw_h := maxf(size.y, 44.0)
		$Visuals/Fill.polygon = PackedVector2Array([
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(half.x, -half.y + draw_h),
			Vector2(-half.x, -half.y + draw_h)
		])
		var tw := float(tex_plat.get_width())
		var th := float(tex_plat.get_height())
		$Visuals/Fill.uv = PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(tw, 0.0),
			Vector2(tw, th),
			Vector2(0.0, th)
		])
		$Visuals/Fill.texture = tex_plat
		$Visuals/Fill.color = Color.WHITE
		$Visuals/TopEdge.visible = false
	else:
		$Visuals/Fill.visible = true
		$Visuals/Fill.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
		$Visuals/Fill.uv = PackedVector2Array()
		$Visuals/Fill.texture = null
		$Visuals/Fill.color = fill_color
		$Visuals/TopEdge.visible = true
		$Visuals/TopEdge.texture = null
		$Visuals/TopEdge.width = 2.0
		$Visuals/TopEdge.points = PackedVector2Array([-half, Vector2(half.x, -half.y)])
		$Visuals/TopEdge.default_color = edge_color

func can_drop_through() -> bool:
	return drop_through_enabled and size.y <= drop_through_max_thickness

func get_drop_through_bounds() -> Rect2:
	return $CollisionShape2D.global_transform * $CollisionShape2D.shape.get_rect()

func _draw() -> void:
	if not is_wood_plank:
		return
	var half := size * 0.5
	var rect := Rect2(-half, size)
	var wood_base := fill_color
	var wood_dark := fill_color.darkened(0.38)
	var wood_mid := fill_color.darkened(0.16)
	var wood_light := edge_color.lerp(fill_color, 0.35)
	var outline_col := fill_color.darkened(0.6)

	# Underside support beam & weathered timber brackets (coastal shipwreck pier look)
	var beam_h := clampf(size.y * 0.55, 8.0, 14.0)
	draw_rect(Rect2(-half.x + 14.0, half.y - 2.0, size.x - 28.0, beam_h * 0.55), wood_dark)
	var bracket_xs := [-half.x + 28.0, half.x - 42.0]
	if size.x >= 260.0:
		bracket_xs.append(-7.0)
	for bx in bracket_xs:
		draw_rect(Rect2(bx, half.y - 2.0, 14.0, beam_h), wood_dark)
		draw_rect(Rect2(bx + 2.0, half.y, 10.0, beam_h - 4.0), wood_mid)

	# Main plank body
	draw_rect(rect, wood_base)
	# Top weathered deck surface & bottom shadow bevel
	draw_rect(Rect2(-half.x, -half.y, size.x, minf(5.0, size.y * 0.3)), wood_light)
	draw_rect(Rect2(-half.x, half.y - 4.0, size.x, 4.0), wood_dark)

	# Individual horizontal/vertical plank seams & wood grain
	var plank_w := 56.0
	var x_cursor := -half.x + plank_w
	var idx := 0
	while x_cursor < half.x - 16.0:
		draw_line(Vector2(x_cursor, -half.y + 1.0), Vector2(x_cursor, half.y - 1.0), outline_col, 1.5)
		draw_line(Vector2(x_cursor + 1.5, -half.y + 2.0), Vector2(x_cursor + 1.5, half.y - 2.0), wood_light.darkened(0.25), 1.0)
		# Subtle wood grain streaks inside each plank segment
		var seg_left := x_cursor - plank_w + 8.0
		var gy := -half.y + (7.0 if idx % 2 == 0 else 11.0)
		if gy < half.y - 3.0:
			draw_line(Vector2(seg_left, gy), Vector2(x_cursor - 10.0, gy), wood_mid, 1.2)
		x_cursor += plank_w
		idx += 1

	# Rope lashings / iron straps near left, middle, and right ends
	var strap_col := Color(0.62, 0.51, 0.34, 1.0) if size.x >= 200.0 else Color(0.24, 0.25, 0.28, 1.0)
	for sx in [-half.x + 18.0, half.x - 24.0]:
		draw_rect(Rect2(sx, -half.y - 1.0, 6.0, size.y + 2.0), outline_col)
		draw_rect(Rect2(sx + 1.0, -half.y, 4.0, size.y), strap_col)
	if size.x >= 300.0:
		draw_rect(Rect2(-3.0, -half.y - 1.0, 6.0, size.y + 2.0), outline_col)
		draw_rect(Rect2(-2.0, -half.y, 4.0, size.y), strap_col)

	# Crisp top highlight edge & outer border
	draw_line(Vector2(-half.x, -half.y), Vector2(half.x, -half.y), edge_color, 2.5)
	draw_rect(rect, outline_col, false, 1.5)

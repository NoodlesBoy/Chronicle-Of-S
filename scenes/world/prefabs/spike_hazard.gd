@tool
extends "res://scenes/world/hazard/hazard.gd"

@export var size := Vector2(240, 36):
	set(value):
		size = Vector2(maxf(value.x, 16.0), maxf(value.y, 8.0))
		if is_node_ready():
			_refresh_geometry()

@export var fill_color := Color(0.75, 0.16, 0.24, 0.85):
	set(value):
		fill_color = value
		if is_node_ready():
			_refresh_geometry()

const SAM_LAYER := 2
const HANOI_ROOMS := ["r01_hidden_sample.tscn", "r02_analysis_lab.tscn", "r03_data_core.tscn"]

var _edge: Node2D
var _edge_size := Vector2.ZERO
var _edge_sync_accum := 0.0

const DEFAULT_HAZARD_TEX := preload("res://assets/environment/lab_tiles/hazard_spikes.png")

@export var hazard_texture: Texture2D = DEFAULT_HAZARD_TEX:
	set(value):
		hazard_texture = value
		if is_node_ready():
			_refresh_geometry()

func _ready() -> void:
	if hazard_texture == null:
		hazard_texture = DEFAULT_HAZARD_TEX
	_refresh_geometry()
	if not Engine.is_editor_hint():
		super._ready()
		if _is_hanoi_room():
			_edge = Node2D.new()
			_edge.name = "CollisionEdgeCue"
			_edge.z_index = 2
			_edge.draw.connect(_draw_contact_edge)
			add_child(_edge)
			add_to_group(&"hanoi_spike_edges")
			_sync_contact_edge()
		else:
			set_process(false)


func _refresh_geometry() -> void:
	if not has_node("CollisionShape2D") or not has_node("Visual"):
		return
	var half := size * 0.5
	var shape := $CollisionShape2D.shape as RectangleShape2D
	if shape != null:
		shape.size = size
	$Visual.polygon = PackedVector2Array([
		-half,
		Vector2(half.x, -half.y),
		half,
		Vector2(-half.x, half.y)
	])
	if hazard_texture != null:
		var tw := float(hazard_texture.get_width())
		var th := float(hazard_texture.get_height())
		var tile_w := maxf(1.0, tw * (size.y / maxf(1.0, th)))
		var u_max := (size.x / tile_w) * tw
		$Visual.uv = PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(u_max, 0.0),
			Vector2(u_max, th),
			Vector2(0.0, th)
		])
		$Visual.texture = hazard_texture
		$Visual.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		$Visual.color = Color.WHITE
	else:
		$Visual.uv = PackedVector2Array()
		$Visual.texture = null
		$Visual.color = fill_color

func _is_hanoi_room() -> bool:
	var node := get_parent()
	while node != null:
		if node.scene_file_path.get_file() in HANOI_ROOMS:
			return true
		node = node.get_parent()
	return false


func _process(dt: float) -> void:
	if not is_instance_valid(_edge):
		set_process(false)
		return
	_edge_sync_accum += dt
	if _edge_sync_accum >= 0.10:
		_edge_sync_accum = 0.0
		_sync_contact_edge()


func _active_rectangle() -> RectangleShape2D:
	if not monitoring or (collision_mask & SAM_LAYER) == 0:
		return null
	var collider := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collider == null or collider.disabled:
		return null
	return collider.shape as RectangleShape2D


func _sync_contact_edge() -> void:
	var rect := _active_rectangle()
	_edge.visible = rect != null
	if rect == null:
		return
	var collider := $CollisionShape2D as CollisionShape2D
	_edge.transform = collider.transform
	if _edge_size != rect.size:
		_edge_size = rect.size
		_edge.queue_redraw()


func blocks_contact_shadow(from: Vector2, to: Vector2) -> bool:
	var rect := _active_rectangle()
	if rect == null or not is_visible_in_tree():
		return false
	var collider := $CollisionShape2D as CollisionShape2D
	var a := collider.to_local(from)
	var b := collider.to_local(to)
	var bounds := rect.get_rect()
	if bounds.has_point(a) or bounds.has_point(b):
		return true
	var tl := bounds.position
	var tr := Vector2(bounds.end.x, bounds.position.y)
	var br := bounds.end
	var bl := Vector2(bounds.position.x, bounds.end.y)
	return Geometry2D.segment_intersects_segment(a, b, tl, tr) != null \
		or Geometry2D.segment_intersects_segment(a, b, tr, br) != null \
		or Geometry2D.segment_intersects_segment(a, b, br, bl) != null \
		or Geometry2D.segment_intersects_segment(a, b, bl, tl) != null


func _draw_contact_edge() -> void:
	var half := _edge_size * 0.5
	var left := -half
	var right := Vector2(half.x, -half.y)
	var ink := Color(0.17, 0.035, 0.055, 0.90)
	var rim := Color(0.98, 0.33, 0.26, 0.96)
	var glint := Color(1.0, 0.72, 0.52, 0.90)
	_edge.draw_line(left, right, ink, 7.0, true)
	_edge.draw_line(left + Vector2.DOWN * 2.7, right + Vector2.DOWN * 2.7,
		Color(0.8, 0.095, 0.13, 0.60), 2.8, true)
	_edge.draw_line(left, right, rim, 2.0, true)
	for side in [-1.0, 1.0]:
		var corner := Vector2(half.x * side, -half.y)
		var depth := minf(_edge_size.y * 0.56, 29.0)
		_edge.draw_line(corner, corner + Vector2.DOWN * depth, ink, 5.0, true)
		_edge.draw_line(corner, corner + Vector2.DOWN * depth, rim, 2.0, true)
		_edge.draw_line(corner, corner + Vector2(-side * minf(14.0, half.x), 0.0), glint, 2.6, true)
	# Short inward ticks let the hazard read in the grayscale opening, too.
	var slots := maxi(1, roundi(_edge_size.x / 52.0))
	for index in slots:
		var x := lerpf(left.x, right.x, (float(index) + 0.5) / float(slots))
		var mark := Vector2(x, left.y)
		_edge.draw_line(mark - Vector2(3.0, 0.0), mark + Vector2(3.0, 0.0), glint, 1.7, true)
		_edge.draw_line(mark, mark + Vector2(3.8, minf(5.0, _edge_size.y * 0.45)),
			Color(0.99, 0.45, 0.32, 0.58), 1.2, true)

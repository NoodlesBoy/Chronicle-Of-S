@tool
extends Node2D
@export var room_id := "Opening"
@export var bounds := Rect2(0, 0, 8400, 3840):
	set(value):
		bounds = value
		queue_redraw()
const DEFAULT_BACKDROP_TEX := preload("res://assets/environment/lab_tiles/backdrop_panel.png")

@export var backdrop_texture: Texture2D = DEFAULT_BACKDROP_TEX:
	set(value):
		backdrop_texture = value
		queue_redraw()

var _quad_pts := PackedVector2Array()
var _grad_cols := PackedColorArray()
var _tile_cols := PackedColorArray()
var _tile_uvs := PackedVector2Array()

func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_quad_pts.resize(4)
	_grad_cols.resize(4)
	_tile_cols.resize(4)
	_tile_uvs.resize(4)
	var tint := Color(0.75, 0.85, 0.92, 0.58)
	for i in range(4):
		_tile_cols[i] = tint

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

func _draw() -> void:
	var top := Color("172333") if room_id == "Town" else Color("101c2d")
	var bottom := Color("050a13")
	var p0 := bounds.position
	var p1 := Vector2(bounds.end.x, bounds.position.y)
	var p2 := bounds.end
	var p3 := Vector2(bounds.position.x, bounds.end.y)
	_quad_pts[0] = p0
	_quad_pts[1] = p1
	_quad_pts[2] = p2
	_quad_pts[3] = p3
	_grad_cols[0] = top
	_grad_cols[1] = top
	_grad_cols[2] = bottom
	_grad_cols[3] = bottom
	# Single hardware-interpolated gradient quad instead of 24 overlapping draw_rect calls
	draw_polygon(_quad_pts, _grad_cols)

	if backdrop_texture != null:
		var tw := float(backdrop_texture.get_width())
		var th := float(backdrop_texture.get_height())
		if tw > 0.0 and th > 0.0:
			var scale_factor := 2.6
			var u_max := bounds.size.x / (tw * scale_factor)
			var v_max := bounds.size.y / (th * scale_factor)
			_tile_uvs[0] = Vector2.ZERO
			_tile_uvs[1] = Vector2(u_max, 0.0)
			_tile_uvs[2] = Vector2(u_max, v_max)
			_tile_uvs[3] = Vector2(0.0, v_max)
			# Single hardware-tiled textured quad instead of ~60-120 individual draw_texture_rect calls
			draw_polygon(_quad_pts, _tile_cols, _tile_uvs, backdrop_texture)

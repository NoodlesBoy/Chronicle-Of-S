@tool
extends AnimatableBody2D

@export var size := Vector2(150.0, 24.0):
	set(value):
		size = Vector2(maxf(24.0, value.x), maxf(12.0, value.y))
		_apply_geometry()
		queue_redraw()

@export var min_y := 1750.0:
	set(value):
		min_y = value
		queue_redraw()

@export var max_y := 2376.0:
	set(value):
		max_y = value
		queue_redraw()

@export var speed := 140.0
@export var dwell_time := 0.8
@export var dir := -1.0
@export var drop_through_enabled := true

var _wait_timer := 0.0


func _ready() -> void:
	sync_to_physics = true
	_apply_geometry()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _wait_timer > 0.0:
		_wait_timer = maxf(0.0, _wait_timer - delta)
		queue_redraw()
		return

	global_position.y += dir * speed * delta
	if global_position.y <= min_y:
		global_position.y = min_y
		dir = 1.0
		_wait_timer = dwell_time
	elif global_position.y >= max_y:
		global_position.y = max_y
		dir = -1.0
		_wait_timer = dwell_time
	queue_redraw()


func can_drop_through() -> bool:
	return drop_through_enabled


func get_drop_through_bounds() -> Rect2:
	return Rect2(global_position - size * 0.5, size)


func _apply_geometry() -> void:
	var collision_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision_shape != null:
		var rect_shape := collision_shape.shape as RectangleShape2D
		if rect_shape == null or not rect_shape.resource_local_to_scene:
			rect_shape = RectangleShape2D.new()
			rect_shape.resource_local_to_scene = true
		rect_shape.size = size
		collision_shape.shape = rect_shape
		collision_shape.one_way_collision = true
		collision_shape.one_way_collision_margin = 10.0


func _draw() -> void:
	var half := size * 0.5
	var top_offset_y := min_y - global_position.y
	var bottom_offset_y := max_y - global_position.y

	# Guide rails & center hoist cable
	draw_line(
		Vector2(-half.x + 8.0, top_offset_y),
		Vector2(-half.x + 8.0, bottom_offset_y),
		Color(0.22, 0.34, 0.44, 0.35),
		2.0
	)
	draw_line(
		Vector2(half.x - 8.0, top_offset_y),
		Vector2(half.x - 8.0, bottom_offset_y),
		Color(0.22, 0.34, 0.44, 0.35),
		2.0
	)
	draw_line(
		Vector2(0.0, top_offset_y),
		Vector2(0.0, -half.y),
		Color(0.35, 0.56, 0.72, 0.55),
		2.0
	)

	# Elevator deck body
	var body_rect := Rect2(-half, size)
	draw_rect(body_rect, Color(0.14, 0.24, 0.34, 0.96), true)
	draw_rect(body_rect, Color(0.38, 0.76, 0.96, 0.92), false, 2.0)

	# Top neon tread bar
	draw_line(
		Vector2(-half.x + 2.0, -half.y + 2.0),
		Vector2(half.x - 2.0, -half.y + 2.0),
		Color(0.45, 0.92, 1.0, 0.95),
		3.0
	)

	# Status beacon in center
	var beacon_col := Color(1.0, 0.78, 0.24, 0.95) if _wait_timer > 0.0 else Color(0.24, 0.92, 1.0, 0.95)
	draw_circle(Vector2.ZERO, 4.5, beacon_col)

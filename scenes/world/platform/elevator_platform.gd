@tool
extends AnimatableBody2D

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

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
var _fx_time := 0.0


func _ready() -> void:
	sync_to_physics = true
	_apply_geometry()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_fx_time += delta
	if _wait_timer > 0.0:
		_wait_timer = maxf(0.0, _wait_timer - delta)
		queue_redraw()
		return

	global_position.y += dir * speed * delta
	if global_position.y <= min_y:
		global_position.y = min_y
		dir = 1.0
		_wait_timer = dwell_time
		if get_parent() != null:
			VFX_ART.spawn_spark_burst(get_parent(), global_position + Vector2(0.0, size.y * 0.5), Vector2.DOWN, 6, Color(1.0, 0.82, 0.32, 1.0), 0.72)
	elif global_position.y >= max_y:
		global_position.y = max_y
		dir = -1.0
		_wait_timer = dwell_time
		if get_parent() != null:
			VFX_ART.spawn_spark_burst(get_parent(), global_position + Vector2(0.0, size.y * 0.5), Vector2.UP, 6, Color(0.32, 0.96, 1.0, 1.0), 0.72)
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

	# Top neon tread bar + volumetric mag-lev thruster glow underneath
	var pulse := 0.74 + 0.26 * sin(_fx_time * 6.0)
	var is_dwelling := _wait_timer > 0.0
	var beacon_col := Color(1.0, 0.78, 0.24, 1.0) if is_dwelling else Color(0.24, 0.94, 1.0, 1.0)
	VFX_ART.draw_energy_beam(self, Vector2(-half.x + 2.0, -half.y + 2.0), Vector2(half.x - 2.0, -half.y + 2.0), 9.0, beacon_col, 0.72 * pulse)

	# Anti-gravity magnetic hover jets under both sides of the elevator deck
	var jet_len := 18.0 if is_dwelling else (30.0 + 6.0 * pulse)
	for side_x in [-half.x * 0.56, half.x * 0.56]:
		var nozzle := Vector2(side_x, half.y + 1.0)
		VFX_ART.draw_energy_beam(self, nozzle, nozzle + Vector2(0.0, jet_len), 20.0, beacon_col, (0.28 if is_dwelling else 0.58) * pulse)
		VFX_ART.draw_optical_flare(self, nozzle, Vector2(46.0, 12.0), 0.0, beacon_col, (0.42 if is_dwelling else 0.78) * pulse)

	# Status beacon in center (anamorphic flare + bright core)
	VFX_ART.draw_optical_flare(self, Vector2.ZERO, Vector2(46.0, 14.0), 0.0, beacon_col, 0.85 * pulse)
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.98, 0.94, 0.95))

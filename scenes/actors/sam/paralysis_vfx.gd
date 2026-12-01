extends Node2D

var duration := 0.5
var _remaining := 0.5
var _elapsed := 0.0
var _visuals: CanvasItem
var _original_tint := Color.WHITE
var _half_size := Vector2(18.0, 28.0)


func _ready() -> void:
	z_index = 20
	_remaining = duration
	_visuals = get_parent().get_node_or_null("Visuals") as CanvasItem
	if is_instance_valid(_visuals):
		_original_tint = _visuals.self_modulate
	var body_shape := get_parent().get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body_shape != null:
		position = body_shape.position
		if body_shape.shape != null:
			_half_size = body_shape.shape.get_rect().size * 0.5 + Vector2(6.0, 2.0)
	_update_tint()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_remaining -= delta
	if _remaining <= 0.0:
		_restore_tint()
		queue_free()
		return
	_update_tint()
	queue_redraw()


func _update_tint() -> void:
	if is_instance_valid(_visuals):
		var flash := pow(maxf(0.0, cos(_elapsed * 55.0)), 4.0)
		var fade := clampf(_remaining / 0.12, 0.0, 1.0)
		var tint := Color(0.55, 0.75, 1.0).lerp(Color(1.5, 1.3, 1.8), flash)
		_visuals.self_modulate = _original_tint * Color.WHITE.lerp(tint, fade)


func _restore_tint() -> void:
	if is_instance_valid(_visuals):
		_visuals.self_modulate = _original_tint


func _exit_tree() -> void:
	_restore_tint()


func _draw() -> void:
	var frame := int(_elapsed * 28.0)
	var fade := clampf(_remaining / 0.12, 0.0, 1.0)
	for index in range(5):
		# Deterministic changes produce short, broken arcs around the body.
		var seed_angle := float(index) * TAU / 5.0 + float(frame) * 1.71
		var center := Vector2(cos(seed_angle) * _half_size.x, sin(seed_angle) * _half_size.y)
		var tangent := Vector2(-sin(seed_angle), cos(seed_angle))
		var length := 4.0 + float((frame + index * 3) % 5)
		var points := PackedVector2Array([
			center - tangent * length,
			center - tangent * 2.0 + Vector2(3.0, -2.0),
			center + tangent * 2.0 - Vector2(2.0, 1.0),
			center + tangent * length
		])
		draw_polyline(points, Color(0.45, 0.2, 1.0, fade * 0.35), 4.0, false)
		draw_polyline(points, Color(0.7, 0.95, 1.0, fade), 1.0, false)
		var spark := center + tangent * (length + 4.0)
		draw_rect(Rect2(spark, Vector2(2, 2)), Color(0.85, 0.7, 1.0, fade))

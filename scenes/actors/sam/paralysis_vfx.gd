extends Node2D
## Textured Taopunk/Cyber-Lab Paralysis Lightning VFX on Sam (replaces old 5-line vector sticks).

const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

var duration := 0.5
var _remaining := 0.5
var _elapsed := 0.0
var _visuals: CanvasItem
var _original_tint := Color.WHITE
var _half_size := Vector2(18.0, 28.0)


func _ready() -> void:
	z_index = 20
	material = ART.additive_material()
	_remaining = duration
	_visuals = get_parent().get_node_or_null("Visuals") as CanvasItem
	if is_instance_valid(_visuals):
		_original_tint = _visuals.self_modulate
	var body_shape := get_parent().get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body_shape != null:
		position = body_shape.position
		if body_shape.shape != null:
			_half_size = body_shape.shape.get_rect().size * 0.5 + Vector2(6.0, 4.0)
	_update_tint()
	ART.spawn_spark_burst(get_parent(), global_position, Vector2.UP, 10, Color(0.52, 0.94, 1.0, 1.0), 0.85)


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
		var flash := pow(maxf(0.0, cos(_elapsed * 52.0)), 4.0)
		var fade := clampf(_remaining / 0.14, 0.0, 1.0)
		var tint := Color(0.58, 0.82, 1.0).lerp(Color(1.45, 1.32, 1.78), flash)
		_visuals.self_modulate = _original_tint * Color.WHITE.lerp(tint, fade)


func _restore_tint() -> void:
	if is_instance_valid(_visuals):
		_visuals.self_modulate = _original_tint


func _exit_tree() -> void:
	_restore_tint()


func _draw() -> void:
	var frame := int(_elapsed * 30.0)
	var fade := clampf(_remaining / 0.14, 0.0, 1.0)
	var onset := 1.0 - clampf(_elapsed / 0.18, 0.0, 1.0)

	# Soft ambient electric core spill + initial EMP shock ring
	ART.draw_soft_light(self, Vector2.ZERO, _half_size * 4.2, Color(0.42, 0.86, 1.0), 0.28 * fade)
	if onset > 0.02:
		ART.draw_emp_ring(self, Vector2.ZERO, lerpf(16.0, 42.0, 1.0 - onset), _elapsed * 8.0, Color(0.68, 0.96, 1.0), onset * 0.85)

	# 3 animated painted branching lightning arcs wrapping Sam's torso & limbs
	for idx in range(3):
		var ang_a := float(idx) * TAU / 3.0 + float(frame) * 1.37
		var ang_b := ang_a + 1.85
		var p_from := Vector2(cos(ang_a) * _half_size.x * 1.15, sin(ang_a) * _half_size.y * 0.95)
		var p_to := Vector2(cos(ang_b) * _half_size.x * 1.15, sin(ang_b) * _half_size.y * 0.95)
		ART.draw_painted_bolt(self, p_from, p_to, 26.0, Color(0.75, 0.96, 1.0), 0.88 * fade, (frame + idx) % 2 == 0)
		ART.draw_lightning_arc(self, -p_from * 0.85, p_to * 0.9, 22.0, Color(0.78, 0.64, 1.0), 0.65 * fade, frame * 3 + idx * 9)

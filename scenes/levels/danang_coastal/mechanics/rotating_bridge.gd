extends AnimatableBody2D
class_name RotatingBridge

@export var cycle_time: float = 6.0
@export var bridge_length: float = 180.0
@export var bridge_thickness: float = 24.0

var elapsed: float = 0.0
var target_rotation: float = 0.0

@onready var col_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	add_to_group("rotating_bridges")
	if col_shape and col_shape.shape is RectangleShape2D:
		col_shape.shape.size = Vector2(bridge_length, bridge_thickness)

func _physics_process(delta: float) -> void:
	elapsed += delta
	# Every cycle_time, toggle between 0 (horizontal) and PI/2 (vertical)
	var phase = int(elapsed / cycle_time) % 2
	target_rotation = 0.0 if phase == 0 else PI * 0.5
	rotation = rotate_toward(rotation, target_rotation, delta * 1.5)
	queue_redraw()

func _draw() -> void:
	var rect = Rect2(-bridge_length * 0.5, -bridge_thickness * 0.5, bridge_length, bridge_thickness)
	# Draw metal bridge deck with warning yellow hazard stripes
	draw_rect(rect, Color(0.2, 0.25, 0.35), true)
	draw_rect(rect, Color(0.4, 0.8, 1.0), false, 2.0)
	# Center pivot axle
	draw_circle(Vector2.ZERO, 16.0, Color(0.15, 0.18, 0.25))
	draw_circle(Vector2.ZERO, 12.0, Color(0.85, 0.75, 0.2))
	# Hazard diagonal lines on deck
	for x in range(int(-bridge_length * 0.5 + 10), int(bridge_length * 0.5 - 10), 24):
		draw_line(Vector2(x, -bridge_thickness * 0.5), Vector2(x + 10, bridge_thickness * 0.5), Color(0.9, 0.75, 0.1, 0.7), 2.0)

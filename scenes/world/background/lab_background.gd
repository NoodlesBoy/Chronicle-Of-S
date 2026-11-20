@tool
extends Node2D

@export var bounds := Rect2(0, -600, 3600, 1440):
	set(value):
		bounds = value
		queue_redraw()
@export var grid_spacing := 160

func _draw() -> void:
	for x in range(int(bounds.position.x), int(bounds.end.x), maxi(grid_spacing, 1)):
		draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), Color(0.12, 0.19, 0.26, 0.25))
	for y in range(int(bounds.position.y), int(bounds.end.y), maxi(grid_spacing, 1)):
		draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), Color(0.12, 0.19, 0.26, 0.25))
	for i in range(1, 10):
		draw_circle(Vector2(i * 340, 590), 3, Color("b6d9d0"))

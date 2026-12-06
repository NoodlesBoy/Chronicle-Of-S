@tool
extends "res://scenes/levels/hanoi_research/elevator_reception_base.gd"

## Visual Cổng Đón Thang Máy R03 (Elevator Reception Terminal from R02).
func _draw() -> void:
	_draw_elevator_shaft(
		36.0, 120.0, Color(0.22, 0.92, 1.0, 0.88), Color(0.28, 1.0, 0.72, 0.95),
		Color(0.98, 0.82, 0.22, 0.85), Color(0.12, 0.22, 0.34, 0.98),
		80.0, 42.0, 4, 0.0, Color(0.22, 0.92, 1.0, 0.88)
	)

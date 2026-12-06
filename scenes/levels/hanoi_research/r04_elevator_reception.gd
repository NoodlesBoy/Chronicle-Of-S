@tool
extends "res://scenes/levels/hanoi_research/elevator_reception_base.gd"

## Visual Cổng Đón Thang Máy R04 (Elevator Reception Terminal from R03).
func _draw() -> void:
	_draw_elevator_shaft(
		-20.0, 140.0, Color(0.25, 0.95, 0.85, 0.90), Color(0.25, 0.95, 0.85, 0.90),
		Color(1.0, 0.82, 0.28, 0.95), Color(0.10, 0.18, 0.22, 0.98),
		72.0, 36.0, 5, -6.0, Color(0.58, 1.0, 0.90, 1.0), "THANG MÁY TỪ R03"
	)

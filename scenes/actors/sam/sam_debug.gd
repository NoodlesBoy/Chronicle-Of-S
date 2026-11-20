extends Node2D

# Nine Sols PPlayer proportion gizmos (BODY_U = 1.80 px/u, foot_anchor_y = +55.625 px):
# 1. Physics Collider (myNormalCollider: 10 x 30 u = 18.0 x 54.0 px, center y = 28.625)
# 2. Main Body Hurtbox (Health(Don'tKey): 12 x 34 u = 21.6 x 61.2 px, center y = 26.825)
# 3. Standing Idle Visual Bounds (HoHoYee_Standingidle0: 27.125 x 39.0 u = 48.825 x 70.2 px)
# 4. CameraAnchor (TargetOffset = (0, 16.0) u above feet -> y = 26.825)

func _process(_dt: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	# 3. Visual Standing Idle Mesh Bounds (27.125 x 39.0 u)
	draw_rect(Rect2(-24.4125, 55.625 - 70.2, 48.825, 70.2), Color(0.35, 0.78, 1.0, 0.45), false, 1.0)
	# 2. Hurtbox Health(Don'tKey) (12 x 34 u)
	draw_rect(Rect2(-10.8, 26.825 - 30.6, 21.6, 61.2), Color(1.0, 0.35, 0.42, 0.75), false, 1.2)
	# 1. Physics Collider myNormalCollider (10 x 30 u)
	draw_rect(Rect2(-9.0, 28.625 - 27.0, 18.0, 54.0), Color("f5bd6a"), false, 1.5)
	# Foot Pivot (y = +55.625)
	draw_line(Vector2(-12, 55.625), Vector2(12, 55.625), Color.GREEN, 1.5)
	# Camera TargetOffset (0, 16.0 u above feet -> y = 26.825)
	draw_circle(Vector2(0, 26.825), 3.0, Color.CYAN)

@tool
extends Node2D
class_name PillarSafeLedge

## Gờ nghỉ an toàn trên trụ cầu (Room 10 & Khu ẩn): đánh dấu điểm hồi vị gần nhất khi Sam rơi xuống sông Hàn (IP67).
## Đồng thời khi Sam đáp xuống bậc đỡ 2 sẽ kích hoạt xuất hiện Platform 3 & 2 đường ống.

func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("pillar_safe_ledges")
		var area := Area2D.new()
		area.name = "TouchDetectArea"
		area.collision_layer = 0
		area.collision_mask = 2
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(80.0, 30.0)
		col.shape = shape
		area.add_child(col)
		add_child(area)
		area.body_entered.connect(_on_player_touched)

func _on_player_touched(b: Node2D) -> void:
	if b.is_in_group("player"):
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			gm.set_meta("r10_secret_ledge2_touched", true)
		get_tree().call_group("secret_pipe_system", "show_platform3")

func _draw() -> void:
	draw_rect(Rect2(-40, -4, 80, 8), Color(0.25, 0.65, 0.85, 0.85), true)
	draw_rect(Rect2(-40, -4, 80, 3), Color(1.0, 0.85, 0.25, 0.95), true)
	draw_circle(Vector2(0, -10), 4.0, Color(0.45, 0.96, 1.0, 0.9))

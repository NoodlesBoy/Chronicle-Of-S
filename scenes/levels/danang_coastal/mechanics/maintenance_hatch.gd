@tool
extends StaticBody2D
class_name MaintenanceHatch

## Cửa sập bảo trì ở R04 (dẫn xuống Khoang Bảo Trì Bí Mật dưới gầm cầu).
## - Khi chưa học Tay 1 (wall_jump): đóng kín như sàn thép, tương tác sẽ báo gợi ý quay lại sau khi đánh Boss R05.
## - Khi đã có wall_jump: bấm [E] để mở/đóng nắp sập, lộ giếng bám tường xuống Khu Ẩn.

signal opened
signal closed

@export var hatch_width: float = 140.0
@export var hatch_thickness: float = 24.0
@export var require_wall_jump: bool = true

var is_open := false
var _player_nearby: Node2D = null

@onready var col_shape: CollisionShape2D = $CollisionShape2D
@onready var interact_area: Area2D = $InteractArea
@onready var prompt_label: Label = $PromptLabel

func _ready() -> void:
	add_to_group("maintenance_hatches")
	if col_shape and col_shape.shape is RectangleShape2D:
		col_shape.shape.size = Vector2(hatch_width, hatch_thickness)
	if prompt_label:
		prompt_label.visible = false
	if Engine.is_editor_hint():
		queue_redraw()
		return
	if interact_area:
		interact_area.body_entered.connect(_on_body_entered)
		interact_area.body_exited.connect(_on_body_exited)
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_nearby = body
		_update_prompt()

func _on_body_exited(body: Node2D) -> void:
	if body == _player_nearby:
		_player_nearby = null
		if prompt_label:
			prompt_label.visible = false

func _update_prompt() -> void:
	if not prompt_label or not is_instance_valid(_player_nearby):
		return
	prompt_label.visible = true
	var gm := get_node_or_null("/root/GameManager")
	var unlocked: bool = not require_wall_jump or (gm != null and (bool(gm.call("has_skill", "wall_jump")) or bool(gm.get("god_mode_enabled"))))
	if is_open:
		prompt_label.text = Loc.t("▼ LỐI XUỐNG KHOANG BẢO TRÌ (Bấm E để đóng)")
	elif unlocked:
		prompt_label.text = Loc.t("[E] Mở Cửa Sập Bảo Trì (Đã có Bám Tường)")
	else:
		prompt_label.text = Loc.t("🔒 Cửa Sập Bảo Trì — Cần Tay 1 (Bám Tường) sau Boss R05")

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_player_nearby):
		return
	if event.is_action_pressed("interact"):
		var gm := get_node_or_null("/root/GameManager")
		var unlocked: bool = not require_wall_jump or (gm != null and (bool(gm.call("has_skill", "wall_jump")) or bool(gm.get("god_mode_enabled"))))
		if not unlocked:
			if gm:
				gm.notice.emit("🔒 Cửa sập bảo trì dưới gầm cầu R04! Hãy hạ Boss R05 & lắp Tay 1 (Bám Tường) tại trạm KCD rồi quay lại!")
			return
		set_hatch_open(not is_open)

func set_hatch_open(open_state: bool) -> void:
	is_open = open_state
	if col_shape:
		col_shape.set_deferred("disabled", is_open)
	if is_open:
		opened.emit()
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			gm.notice.emit("🕳️ ĐÃ MỞ CỬA SẬP BẢO TRÌ! Hãy bám vách trụ cầu trượt xuống Khoang Bảo Trì Bí Mật!")
	else:
		closed.emit()
	_update_prompt()
	queue_redraw()

func _draw() -> void:
	var half_w := hatch_width * 0.5
	var rim_col := Color(0.25, 0.95, 0.65, 0.95) if is_open else Color(0.95, 0.65, 0.15, 0.95)
	if is_open:
		# Drawn retracted wings on both sides
		draw_rect(Rect2(-half_w - 18, 0, 22, hatch_thickness), Color(0.18, 0.22, 0.28), true)
		draw_rect(Rect2(half_w - 4, 0, 22, hatch_thickness), Color(0.18, 0.22, 0.28), true)
		draw_rect(Rect2(-half_w - 18, 0, 22, hatch_thickness), rim_col, false, 2.0)
		draw_rect(Rect2(half_w - 4, 0, 22, hatch_thickness), rim_col, false, 2.0)
		# Down chevron indicator
		draw_polyline([Vector2(-14, 18), Vector2(0, 32), Vector2(14, 18)], Color(0.65, 0.45, 1.0, 0.9), 3.0)
	else:
		var rect := Rect2(-half_w, 0, hatch_width, hatch_thickness)
		draw_rect(rect, Color(0.16, 0.2, 0.26), true)
		draw_rect(rect, rim_col, false, 2.5)
		for x in range(int(-half_w + 10), int(half_w - 10), 22):
			draw_line(Vector2(x, 2), Vector2(x + 10, hatch_thickness - 2), Color(0.95, 0.72, 0.15, 0.7), 2.0)
		# Hand wheel icon in center
		draw_circle(Vector2(0, hatch_thickness * 0.5), 9.0, rim_col)
		draw_circle(Vector2(0, hatch_thickness * 0.5), 4.0, Color(0.1, 0.12, 0.18))

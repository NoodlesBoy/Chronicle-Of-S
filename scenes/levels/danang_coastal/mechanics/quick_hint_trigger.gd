extends Area2D
class_name QuickHintTrigger

## Chỉ dẫn nhanh hiện ~2 giây rồi tự mờ biến mất khi Sam tiến tới gần cuối khu vực.

@export var hint_text: String = "Đi tiếp phía trước sẽ tới Ngọn Hải Đăng..."
@export var badge_icon: String = "🔦"
@export var display_duration: float = 2.0
@export var trigger_size: Vector2 = Vector2(120, 240)
@export var one_shot: bool = true

var _triggered := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null:
		col = CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = trigger_size
		col.shape = rect
		add_child(col)
	elif col.shape is RectangleShape2D:
		(col.shape as RectangleShape2D).size = trigger_size
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _triggered and one_shot:
		return
	if not body.is_in_group("player"):
		return
	_triggered = true
	_show_ephemeral_hint()

func _show_ephemeral_hint() -> void:
	var layer := CanvasLayer.new()
	layer.name = "QuickHintToastLayer"
	layer.layer = 55

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root_ctrl)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.09, 0.16, 0.88)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 0.86, 0.36, 0.92)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -240.0
	panel.offset_right = 240.0
	panel.offset_top = 74.0
	panel.offset_bottom = 116.0
	panel.modulate.a = 0.0

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.text = "%s %s" % [badge_icon, hint_text]
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.70, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	panel.add_child(lbl)
	root_ctrl.add_child(panel)

	var host := get_tree().root if get_tree() != null else null
	if host == null:
		layer.queue_free()
		return
	host.add_child(layer)

	var hold_t := maxf(0.5, display_duration - 0.55)
	var tw := layer.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(hold_t)
	tw.tween_property(panel, "modulate:a", 0.0, 0.37).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(layer.queue_free)

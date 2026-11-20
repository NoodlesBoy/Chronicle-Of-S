@tool
extends Node2D
class_name DanangZoneDivider

## Cổng / Trụ Ranh Giới trực quan để phân biệt rõ các phòng R01..R05 & Khoang Ẩn
## trên bản đồ tổng thể và hiển thị trạng thái mở / khóa lối đi giữa hai phòng.

@export var left_room_tag: String = "R01 · BỜ BIỂN"
@export var right_room_tag: String = "R02 · LÀNG CHÀI"
@export var divider_height: float = 420.0
@export var gate_title: String = "CỔNG CHUYỂN KHU"
@export var accent_color: Color = Color(0.3, 0.85, 1.0, 1.0)
@export var linked_gate_node: NodePath
@export var locked_hint: String = ""

var _is_unlocked: bool = true

func _ready() -> void:
	queue_redraw()
	if Engine.is_editor_hint():
		return
	_refresh_gate_status()
	if not linked_gate_node.is_empty():
		var gate = get_node_or_null(linked_gate_node)
		if is_instance_valid(gate):
			if gate.has_signal("broken"):
				gate.broken.connect(func():
					_is_unlocked = true
					queue_redraw()
				)
			elif gate.has_signal("opened"):
				gate.opened.connect(func():
					_is_unlocked = true
					queue_redraw()
				)
			elif gate.has_signal("state_changed"):
				gate.state_changed.connect(func(active: bool):
					_is_unlocked = active
					queue_redraw()
				)

func _refresh_gate_status() -> void:
	if linked_gate_node.is_empty():
		_is_unlocked = true
		return
	var gate = get_node_or_null(linked_gate_node)
	if not is_instance_valid(gate):
		_is_unlocked = true
		return
	if "is_broken" in gate:
		_is_unlocked = bool(gate.get("is_broken"))
	elif "is_open" in gate:
		_is_unlocked = bool(gate.get("is_open"))
	elif "is_active" in gate:
		_is_unlocked = bool(gate.get("is_active"))
	queue_redraw()

func _draw() -> void:
	var h := divider_height
	var pillar_col := Color(0.11, 0.14, 0.2, 0.92)
	var status_col := Color(0.25, 0.95, 0.55, 0.95) if _is_unlocked else Color(1.0, 0.35, 0.25, 0.95)

	# Đường ranh giới laser mảnh dọc nối từ vòm cổng lên trần
	for y in range(-int(h), -140, 18):
		draw_line(Vector2(0, y), Vector2(0, y + 10), Color(accent_color.r, accent_color.g, accent_color.b, 0.42), 2.0)

	# Khung cổng vòm đi qua trên mặt sàn (chiều cao 145px cho Sam & Neo đi lọt)
	draw_rect(Rect2(-24, -155, 14, 155), pillar_col, true)
	draw_rect(Rect2(10, -155, 14, 155), pillar_col, true)
	draw_rect(Rect2(-24, -155, 14, 155), accent_color * Color(1, 1, 1, 0.65), false, 1.5)
	draw_rect(Rect2(10, -155, 14, 155), accent_color * Color(1, 1, 1, 0.65), false, 1.5)

	# Xà ngang đỉnh cổng + đèn tín hiệu trạng thái
	draw_rect(Rect2(-34, -182, 68, 28), Color(0.08, 0.11, 0.17, 0.95), true)
	draw_rect(Rect2(-34, -182, 68, 28), accent_color, false, 2.0)
	draw_circle(Vector2(0, -168), 6.0, status_col)
	draw_circle(Vector2(0, -168), 11.0, status_col * Color(1, 1, 1, 0.25))

	# Bảng chỉ đường 2 chiều ở trên vòm cổng
	var font := ThemeDB.fallback_font
	if font:
		draw_rect(Rect2(-128, -226, 256, 38), Color(0.05, 0.08, 0.13, 0.88), true)
		draw_rect(Rect2(-128, -226, 256, 38), accent_color * Color(1, 1, 1, 0.75), false, 1.5)
		draw_string(font, Vector2(-120, -210), gate_title, HORIZONTAL_ALIGNMENT_CENTER, 240, 11, accent_color)
		draw_string(font, Vector2(-120, -195), "◀ %s  |  %s ▶" % [left_room_tag, right_room_tag], HORIZONTAL_ALIGNMENT_CENTER, 240, 11, Color(0.95, 0.98, 1.0, 0.95))

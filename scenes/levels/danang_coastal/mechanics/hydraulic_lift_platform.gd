@tool
extends AnimatableBody2D
class_name HydraulicLiftPlatform

## Bệ nâng / Cầu nối thủy lực liên kết với Cảm Biến Tầm Xa (RemoteSensorTarget) hoặc Công Tắc Đôi.
## - Khi inactive: nằm tại điểm nghỉ (rest_offset).
## - Khi kích hoạt: di chuyển tới active_offset (hoặc chạy tuần hoàn qua lại nếu cycle_while_active = true).
## - Hỗ trợ gọi từ cả RemoteSensorTarget (_notify_linked) và DualSwitchPlate.

signal state_changed(is_active: bool)

@export var rest_offset: Vector2 = Vector2.ZERO
@export var active_offset: Vector2 = Vector2(0, -420)
@export var move_speed: float = 160.0
@export var cycle_while_active: bool = true
@export var cycle_pause: float = 1.2
@export var platform_width: float = 128.0
@export var platform_height: float = 20.0
@export var auto_start_active: bool = false
@export var label_text: String = "THANG NÂNG R04 → R05"

var is_active := false
var _origin_pos: Vector2 = Vector2.ZERO
var _going_to_active := true
var _pause_timer := 0.0

@onready var col_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	add_to_group("moving_platforms")
	_origin_pos = position
	if col_shape and col_shape.shape is RectangleShape2D:
		col_shape.shape.size = Vector2(platform_width, platform_height)
	is_active = auto_start_active
	queue_redraw()

func set_active(active: bool) -> void:
	is_active = active
	if active:
		_going_to_active = true
		_pause_timer = 0.0
	state_changed.emit(is_active)
	queue_redraw()

func set_elevator_raised(active: bool) -> void:
	set_active(active)

func set_gate_open(active: bool) -> void:
	set_active(active)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var target_pos := _origin_pos + rest_offset
	if is_active:
		if cycle_while_active:
			target_pos = _origin_pos + (active_offset if _going_to_active else rest_offset)
			if position.distance_to(target_pos) <= 2.0:
				_pause_timer += delta
				if _pause_timer >= cycle_pause:
					_pause_timer = 0.0
					_going_to_active = not _going_to_active
		else:
			target_pos = _origin_pos + active_offset

	position = position.move_toward(target_pos, move_speed * delta)
	queue_redraw()

func _draw() -> void:
	var rect := Rect2(-platform_width * 0.5, -platform_height * 0.5, platform_width, platform_height)
	var border := Color(0.2, 0.95, 0.65, 1.0) if is_active else Color(1.0, 0.65, 0.2, 0.9)
	draw_rect(rect, Color(0.14, 0.19, 0.26, 0.98), true)
	draw_rect(rect, border, false, 2.5)
	# Hazard / hydraulic stripes
	for x in range(int(-platform_width * 0.5 + 12), int(platform_width * 0.5 - 12), 20):
		draw_line(Vector2(x, -platform_height * 0.5 + 3), Vector2(x + 8, platform_height * 0.5 - 3), border * Color(1, 1, 1, 0.65), 2.0)

	# Guide rail trace in editor / inactive state so players know where it moves
	var rel_start := (_origin_pos + rest_offset) - position if not Engine.is_editor_hint() else rest_offset
	var rel_end := (_origin_pos + active_offset) - position if not Engine.is_editor_hint() else active_offset
	draw_line(rel_start, rel_end, Color(border.r, border.g, border.b, 0.28), 2.0)
	draw_circle(rel_end, 5.0, Color(border.r, border.g, border.b, 0.5))

	var font := ThemeDB.fallback_font
	if font and not label_text.is_empty():
		var status := "ĐANG CHẠY" if is_active else "CHỜ CẢM BIẾN"
		draw_string(font, Vector2(-80, -16), "%s [%s]" % [label_text, status], HORIZONTAL_ALIGNMENT_CENTER, 160, 10, border)

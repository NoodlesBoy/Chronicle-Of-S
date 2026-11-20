@tool
extends "res://scenes/world/platform/platform.gd"

## Tổng khoảng cách di chuyển của bệ (px) dọc theo đường dây (Platform nằm chính giữa đường dây):
## - X khác 0: di chuyển ngang (mỗi bên đi 1 nửa khoảng cách X)
## - Y khác 0: di chuyển dọc (mỗi bên đi 1 nửa khoảng cách Y)
@export var move_offset := Vector2(220, 0):
	set(value):
		move_offset = value
		queue_redraw()
		if is_inside_tree() and get_parent() != null:
			var props := get_parent().get_node_or_null("R01_LabPlaygroundProps") as CanvasItem
			if props != null:
				props.queue_redraw()

## Thời gian (giây) để hoàn thành 1 vòng đi và về (số càng nhỏ chạy càng nhanh).
@export_range(0.4, 30.0, 0.1) var cycle_duration := 3.2

## Độ lệch nhịp ban đầu (giây) để các bệ không chạy trùng nhịp nhau.
@export var phase_offset := 0.0

## Bật để xem thử chuyển động ngay trong cửa sổ 2D Editor mà không cần bấm F5.
@export var preview_in_editor := false:
	set(value):
		preview_in_editor = value
		if not value and Engine.is_editor_hint() and _has_origin:
			position = _origin
		queue_redraw()

@export var platform_size := Vector2(200, 26):
	set(value):
		platform_size = value
		size = value
		queue_redraw()

var _origin := Vector2.ZERO
var _has_origin := false
var _time := 0.0

func _ready() -> void:
	super._ready()
	set_notify_transform(true)
	_origin = position
	_has_origin = true
	_time = phase_offset
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint():
		if not preview_in_editor:
			_origin = position
		if is_inside_tree() and get_parent() != null:
			var props := get_parent().get_node_or_null("R01_LabPlaygroundProps") as CanvasItem
			if props != null:
				props.queue_redraw()

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint():
		if not preview_in_editor:
			_origin = position
			return
	_time += dt
	var omega := TAU / maxf(0.4, cycle_duration)
	var factor := 0.5 * sin(_time * omega)
	var next_pos := _origin + move_offset * factor
	var step_dt := maxf(0.0001, dt)
	var v := (next_pos - position) / step_dt
	constant_linear_velocity = v
	position = next_pos
	if Engine.is_editor_hint():
		queue_redraw()

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var base_offset := (_origin - position) if (preview_in_editor and _has_origin) else Vector2.ZERO
	var half_offset := move_offset * 0.5
	var start_local := base_offset - half_offset
	var end_local := base_offset + half_offset
	var half := size * 0.5
	# Vẽ đường dây hướng di chuyển có tâm tại chính giữa Platform và 2 mốc giới hạn 2 đầu
	draw_dashed_line(start_local, end_local, Color(0.35, 0.96, 1.0, 0.85), 2.5, 10.0)
	for endpoint in [start_local, end_local]:
		draw_circle(endpoint, 5.5, Color(1.0, 0.85, 0.28, 0.95))
		draw_rect(Rect2(endpoint - half, size), Color(0.35, 0.96, 1.0, 0.14), true)
		draw_rect(Rect2(endpoint - half, size), Color(1.0, 0.85, 0.28, 0.75), false, 1.8)

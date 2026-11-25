@tool
extends StaticBody2D
class_name R06TikiGate

## Cột Tiki bẫy sập của Đấu Trường R06:
## Ban đầu ẩn dưới mặt cát, khi Sam bước vào đấu trường sẽ mọc trồi lên chặn 2 đầu,
## và tự động hạ xuống lòng đất khi quét sạch 3 đợt quái.

@export var gate_size: Vector2 = Vector2(46.0, 660.0):
	set(v):
		gate_size = v
		_sync_shape()
		queue_redraw()

@export var start_hidden_underground: bool = true

var _is_locked: bool = false
var _base_y: float = 0.0
var _col: CollisionShape2D = null


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_base_y = position.y
	_sync_shape()
	if not Engine.is_editor_hint() and start_hidden_underground:
		position.y = _base_y + gate_size.y + 40.0
		if _col:
			_col.disabled = true
	queue_redraw()


func _sync_shape() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		add_child(_col)
	var rect := _col.shape as RectangleShape2D
	if rect == null:
		rect = RectangleShape2D.new()
		_col.shape = rect
	rect.size = gate_size
	_col.position = Vector2(0.0, -gate_size.y * 0.5)


func rise_and_lock() -> void:
	_is_locked = true
	if _col:
		_col.set_deferred("disabled", false)
	queue_redraw()
	var tw := create_tween()
	tw.tween_property(self, "position:y", _base_y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func lower_and_unlock() -> void:
	_is_locked = false
	queue_redraw()
	var tw := create_tween()
	tw.tween_property(self, "position:y", _base_y + gate_size.y + 40.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if is_instance_valid(_col):
			_col.disabled = true
	)


func _draw() -> void:
	var w := gate_size.x
	var h := gate_size.y
	var hw := w * 0.5
	# Carved dark tropical wood column
	draw_rect(Rect2(-hw, -h, w, h), Color(0.32, 0.19, 0.10, 1.0), true)
	draw_rect(Rect2(-hw + 4.0, -h, w - 12.0, h), Color(0.45, 0.27, 0.14, 1.0), true)
	draw_rect(Rect2(-hw, -h, w, h), Color(0.18, 0.10, 0.05, 1.0), false, 2.5)

	# Carved Tiki mask bands & glowing eyes every 120px
	var y_step := 120.0
	var cy := -90.0
	while cy > -h + 40.0:
		draw_rect(Rect2(-hw + 2.0, cy - 28.0, w - 4.0, 56.0), Color(0.24, 0.14, 0.08, 0.9), true)
		var eye_col := Color(1.0, 0.42, 0.18, 1.0) if _is_locked else Color(0.35, 0.85, 0.82, 0.8)
		draw_circle(Vector2(-9.0, cy - 8.0), 4.5, eye_col)
		draw_circle(Vector2(9.0, cy - 8.0), 4.5, eye_col)
		draw_rect(Rect2(-12.0, cy + 8.0, 24.0, 10.0), Color(0.88, 0.78, 0.62, 0.9), true)
		for tx in [-6.0, 0.0, 6.0]:
			draw_line(Vector2(tx, cy + 8.0), Vector2(tx, cy + 18.0), Color(0.20, 0.11, 0.06, 1.0), 1.5)
		cy -= y_step

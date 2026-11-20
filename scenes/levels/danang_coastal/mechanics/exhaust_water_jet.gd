@tool
extends Area2D
class_name ExhaustWaterJet

## Dòng nước xả từ ống xả trên trụ cầu (Room 10):
## Chu kỳ 5 giây (xả 1.5s / nghỉ 3.5s, có bọt nước báo trước 0.5s).
## Đẩy Sam trượt xuống ~2 ô (96px) khi trúng luồng nước xả.

@export var cycle_period: float = 5.0
@export var spray_duration: float = 1.5
@export var telegraph_duration: float = 0.5
@export var jet_length: float = 110.0
@export var jet_dir: Vector2 = Vector2(-1.0, 0.45)

var _timer: float = 0.0
var _is_bubbling := false
var _is_spraying := false
var _push_cooldown := 0.0

func _ready() -> void:
	var dir := jet_dir.normalized()
	if has_node("CollisionShape2D"):
		$CollisionShape2D.position = dir * (jet_length * 0.5)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var rest := maxf(1.0, cycle_period - spray_duration)
	_timer = fmod(_timer + delta, cycle_period)
	_is_bubbling = _timer >= (rest - telegraph_duration) and _timer < rest
	_is_spraying = _timer >= rest

	if _push_cooldown > 0.0:
		_push_cooldown = maxf(0.0, _push_cooldown - delta)

	if _is_spraying and _push_cooldown <= 0.0:
		for b in get_overlapping_bodies():
			if b.is_in_group("player"):
				_push_cooldown = 0.65
				b.velocity.y = maxf(b.velocity.y, 280.0)
				b.global_position.y += 48.0 # Đẩy trượt xuống đoạn trụ
				if b.has_method("reset_physics_interpolation"):
					b.reset_physics_interpolation()
				var gm := get_node_or_null("/root/GameManager")
				if gm:
					gm.notice.emit("💦 LUỒNG NƯỚC XẢ ĐẨY TRƯỢT! Nhảy tường bám lại trụ!")
				break

	queue_redraw()

func _draw() -> void:
	var d := jet_dir.normalized()
	# Miệng ống xả thép gắn vào trụ
	draw_line(Vector2.ZERO, d * 18.0, Color(0.28, 0.34, 0.42), 12.0)
	draw_circle(d * 18.0, 6.0, Color(0.15, 0.2, 0.26))
	if _is_bubbling:
		draw_circle(d * 26.0, 7.0, Color(0.65, 0.95, 1.0, 0.75))
		draw_circle(d * 38.0, 5.0, Color(0.85, 1.0, 1.0, 0.55))
	elif _is_spraying:
		draw_line(d * 18.0, d * jet_length, Color(0.35, 0.85, 1.0, 0.75), 16.0)
		draw_line(d * 18.0, d * jet_length, Color(0.88, 0.98, 1.0, 0.9), 6.0)

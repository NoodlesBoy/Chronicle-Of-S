@tool
extends StaticBody2D
class_name SecretDescentPlatform

## Sàn Cầu Sập Thứ 2 phía sau Cột Trụ 4 (gần Đầu Rồng, x ≈ 7710..7810, y = 372):
## 1. Điều kiện xuất hiện cơ chế nứt: Chỉ sau khi Sam bám tường leo lên thành công từ sập Trụ 3
##    (cờ `r10_pillar3_climb_completed` = true). Trước đó hoạt động như sàn cầu bình thường.
## 2. Điểm nhấn thị giác thu hút: Chữ cổ Rồng phát sáng màu vàng cam, nan thép bảo hộ viền vàng neon.
## 3. Thời gian sập 2.0 giây: Nếu Sam chạy nhanh qua thì không sập (tới thẳng cổng EXIT sang Map 3);
##    nếu Sam dừng lại đứng trên sàn >= 2.0s thì sàn sẽ rung lắc dữ dội và sập xuống,
##    đưa Sam rơi xuống 2 bậc đỡ gắn liền bên phải Trụ 4.

signal platform_collapsed

@export var platform_x0: float = 7710.0
@export var platform_x1: float = 7810.0
@export var platform_y: float = 372.0
@export var platform_height: float = 38.0
@export var stand_time_required: float = 2.0

var _is_unlocked := false
var _is_broken := false
var _stand_timer := 0.0
var _player_standing := false
var _player: CharacterBody2D = null
var _pulse_t := 0.0
var _shake_offset := Vector2.ZERO
var _reveal_alpha := 0.0

@onready var col_shape: CollisionShape2D = $CollisionShape2D
@onready var detect_area: Area2D = $DetectArea

func _ready() -> void:
	add_to_group("secret_descent_platforms")
	if detect_area:
		detect_area.body_entered.connect(_on_detect_body_entered)
		detect_area.body_exited.connect(_on_detect_body_exited)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get_meta("r10_pillar3_climb_completed", false)):
		_is_unlocked = true
		_reveal_alpha = 1.0
	queue_redraw()

func _physics_process(delta: float) -> void:
	_pulse_t += delta

	if Engine.is_editor_hint():
		return

	var gm := get_node_or_null("/root/GameManager")
	var climb_done: bool = gm != null and bool(gm.get_meta("r10_pillar3_climb_completed", false))
	if climb_done != _is_unlocked:
		_is_unlocked = climb_done
		if _is_unlocked:
			_reveal_alpha = 0.0
			var tw := create_tween()
			tw.tween_property(self, "_reveal_alpha", 1.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		queue_redraw()

	if _is_broken:
		return

	if _player_standing and _is_unlocked:
		_stand_timer += delta
		var progress := clampf(_stand_timer / stand_time_required, 0.0, 1.0)
		# Rung lắc tăng dần khi đứng lâu
		_shake_offset = Vector2(
			sin(_pulse_t * 35.0) * progress * 4.5,
			cos(_pulse_t * 40.0) * progress * 3.0
		)
		var cam := get_viewport().get_camera_2d()
		if cam and cam.has_method("shake") and progress > 0.4:
			cam.call("shake", progress * 5.0, 0.1)

		if _stand_timer >= stand_time_required:
			_collapse()
	else:
		_stand_timer = maxf(0.0, _stand_timer - delta * 2.0)
		_shake_offset = Vector2.ZERO

	queue_redraw()

func _on_detect_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_standing = true
		_player = body as CharacterBody2D

func _on_detect_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_standing = false
		_player = null

func _collapse() -> void:
	_is_broken = true
	_player_standing = false
	_shake_offset = Vector2.ZERO
	if col_shape:
		col_shape.set_deferred("disabled", true)

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("r10_secret_descent_collapsed", true)
		gm.notice.emit("💥 RẦM!! Sàn cầu bí mật nứt toác sập xuống! Sam rơi xuống gầm Trụ 4!")

	# Bắn hạt gạch vụn / mảnh vỡ rơi xuống
	for prop in get_tree().get_nodes_in_group("r10_bridge_props"):
		if prop.has_method("queue_redraw"):
			prop.queue_redraw()

	# Tự động khôi phục lại sàn cầu sập sau 3.0s khi Sam đã rơi xuống dưới, để khi Sam từ Khu Ẩn hút lên lại cầu vẫn có thể đi lối này xuống lại nếu cần
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(restore_platform)

func restore_platform() -> void:
	_is_broken = false
	_stand_timer = 0.0
	_shake_offset = Vector2.ZERO
	if col_shape:
		col_shape.set_deferred("disabled", false)
	queue_redraw()

	platform_collapsed.emit()
	queue_redraw()

func _draw() -> void:
	var w := platform_x1 - platform_x0
	var h := platform_height
	var pos := _shake_offset

	if _is_broken:
		# Mép sàn gãy sau khi sập
		draw_rect(Rect2(pos.x, pos.y, 8.0, h), Color(0.28, 0.22, 0.16, 0.95), true)
		draw_rect(Rect2(pos.x + w - 8.0, pos.y, 8.0, h), Color(0.28, 0.22, 0.16, 0.95), true)
		return

	if not _is_unlocked:
		# Khi chưa mở khóa: hiển thị như dầm sàn cầu bình thường
		_draw_deck_rect(Rect2(pos.x, pos.y, w, 7.0), Color(0.60, 0.56, 0.88, 0.98))
		draw_line(pos + Vector2(0.0, 1.0), pos + Vector2(w, 1.0), Color(0.80, 0.75, 0.98, 0.98), 2.0)
		_draw_deck_rect(Rect2(pos.x, pos.y + 7.5, w, h - 7.5), Color(0.18, 0.25, 0.66, 0.98))
	else:
		# Đã mở khóa: Nan thép bảo hộ viền vàng neon & cổ ngữ Rồng phát sáng cảnh báo (hiện từ từ)
		var a := 1.0 if Engine.is_editor_hint() else _reveal_alpha
		var pulse := 0.5 + 0.5 * sin(_pulse_t * 4.0)
		var rune_col := Color(1.0, 0.75 + pulse * 0.25, 0.20, 0.95 * a)

		# Nền dầm thép rạn nứt
		_draw_deck_rect(Rect2(pos.x, pos.y, w, h), Color(0.16, 0.18, 0.28, 0.98))
		# Gờ viền vàng cảnh báo
		_draw_deck_rect(Rect2(pos.x, pos.y, w, 5.0), Color(1.0, 0.82, 0.24, 0.98 * a))

		# Nan thép chéo kiểu grating
		var step := 16.0
		var gx := pos.x + 8.0
		while gx < pos.x + w - 8.0:
			draw_line(Vector2(gx, pos.y + 6.0), Vector2(gx + 12.0, pos.y + h - 4.0), Color(0.92, 0.72, 0.20, 0.65 * a), 1.5)
			gx += step

		# Vết nứt cổ ngữ Rồng phát sáng cam/vàng
		draw_line(pos + Vector2(16.0, 4.0), pos + Vector2(34.0, 18.0), rune_col, 2.2)
		draw_line(pos + Vector2(34.0, 18.0), pos + Vector2(58.0, 12.0), rune_col, 2.0)
		draw_line(pos + Vector2(58.0, 12.0), pos + Vector2(82.0, 24.0), rune_col, 2.2)

		# Đèn tín hiệu nhấp nháy 2 đầu
		draw_circle(pos + Vector2(10.0, 12.0), 3.5, Color(1.0, 0.35, 0.2, (0.9 + pulse * 0.1) * a))
		draw_circle(pos + Vector2(w - 10.0, 12.0), 3.5, Color(1.0, 0.35, 0.2, (0.9 + pulse * 0.1) * a))

		# Chỉ số đếm ngược khi Sam đứng lên
		if _player_standing:
			var remaining := maxf(0.0, stand_time_required - _stand_timer)
			var font := ThemeDB.fallback_font
			if font:
				var str_time := "⚠️ SẬP SAU: %.1fs" % remaining
				draw_string(font, pos + Vector2(w * 0.5 - 50.0, -12.0), str_time, HORIZONTAL_ALIGNMENT_CENTER, 100, 11, Color(1.0, 0.35, 0.25, 0.98))

func _draw_deck_rect(r: Rect2, col: Color) -> void:
	draw_rect(r, col, true)

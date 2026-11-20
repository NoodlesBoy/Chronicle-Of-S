@tool
extends Node2D
class_name SecretLightingController

## Hệ thống chiếu sáng Khoang Bảo Trì Bí Mật (Map 2):
## Hiển thị toàn bộ căn phòng rõ nét, ấm cúng và thoải mái, không dùng bóng tối che mắt người chơi.
## Đèn trần công nghiệp và các đèn huỳnh quang màu hổ phách/cyan phân bổ đều khắp phòng.

@export var secret_rect: Rect2 = Rect2(6660, 950, 1240, 500)
@export var cycle_duration: float = 4.0

var _elapsed: float = 0.0
var _redraw_accum: float = 0.0

func _ready() -> void:
	z_index = 5
	queue_redraw()

func _process(delta: float) -> void:
	_elapsed += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.083:
		_redraw_accum = 0.0
		queue_redraw()

func _draw() -> void:
	var pulse := 0.88 + 0.12 * sin(_elapsed * 3.0)

	# 1. Dàn đèn trần công nghiệp (Industrial Lantern Beacons) chiếu sáng rực rỡ toàn bộ trần phòng
	for i in range(5):
		var lx := secret_rect.position.x + secret_rect.size.x * (0.10 + 0.20 * float(i))
		var local_lamp := Vector2(lx, secret_rect.position.y + 40.0)
		var lamp_col := Color(1.0, 0.88, 0.45, 0.98)
		# Móc treo đèn
		draw_line(Vector2(lx, secret_rect.position.y), local_lamp, Color(0.18, 0.22, 0.28, 0.95), 2.5)
		# Chóa đèn kim loại
		draw_rect(Rect2(lx - 12.0, local_lamp.y - 6.0, 24.0, 6.0), Color(0.24, 0.28, 0.35, 0.95), true)
		# Bóng đèn phát quang
		draw_circle(local_lamp, 6.5, lamp_col)
		# Quầng sáng rộng tỏa đều ấm cúng
		draw_circle(local_lamp, 52.0 * pulse, Color(1.0, 0.85, 0.30, 0.14))
		draw_circle(local_lamp, 110.0 * pulse, Color(1.0, 0.75, 0.20, 0.06))

	# 2. Đèn led dải màu ngọc lam dẫn đường dọc vách tường
	for j in range(4):
		var ly := secret_rect.position.y + 110.0 + float(j) * 90.0
		var lcol := Color(0.35, 0.92, 1.0, 0.85 * pulse)
		draw_circle(Vector2(secret_rect.position.x + 48.0, ly), 3.5, lcol)
		draw_circle(Vector2(secret_rect.position.x + 48.0, ly), 16.0, Color(0.25, 0.85, 1.0, 0.08))
		draw_circle(Vector2(secret_rect.end.x - 48.0, ly), 3.5, lcol)
		draw_circle(Vector2(secret_rect.end.x - 48.0, ly), 16.0, Color(0.25, 0.85, 1.0, 0.08))


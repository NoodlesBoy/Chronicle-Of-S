@tool
extends Control
class_name HudVectorIcon

## Biểu tượng vector sắc nét cho HUD (thay thế hoàn toàn emoji Unicode dễ bị lỗi ô vuông trên HTML5/Web).
enum IconKind { DATA_CHIP, GLOVES, NOTICE_STAR }

@export var kind: IconKind = IconKind.DATA_CHIP:
	set(value):
		kind = value
		queue_redraw()

@export var accent_color: Color = Color(0.45, 0.95, 1.0, 1.0):
	set(value):
		accent_color = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(18, 18)
	queue_redraw()


func _draw() -> void:
	var w := size.x if size.x > 0.0 else custom_minimum_size.x
	var h := size.y if size.y > 0.0 else custom_minimum_size.y
	var cx := w * 0.5
	var cy := h * 0.5
	var s := minf(w, h)

	match kind:
		IconKind.DATA_CHIP:
			# Thẻ dữ liệu / chip bộ nhớ Hologram màu xanh lam sáng (gọn gàng, dễ nhận diện)
			var pad := s * 0.14
			var r := Rect2(pad, pad, s - pad * 2.0, s - pad * 2.0)
			# Khung chip vát góc trên phải
			var cut := s * 0.24
			var body := PackedVector2Array([
				Vector2(r.position.x, r.position.y),
				Vector2(r.end.x - cut, r.position.y),
				Vector2(r.end.x, r.position.y + cut),
				Vector2(r.end.x, r.end.y),
				Vector2(r.position.x, r.end.y),
			])
			draw_colored_polygon(body, Color(0.05, 0.14, 0.26, 0.96))
			draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[4], body[0]]), accent_color, 1.5, true)
			# Thanh dữ liệu phát sáng bên trong thẻ
			var lx0 := r.position.x + s * 0.14
			var lx1 := r.end.x - s * 0.16
			draw_line(Vector2(lx0, cy - s * 0.16), Vector2(lx1 - s * 0.10, cy - s * 0.16), Color(0.88, 1.0, 1.0, 0.95), 1.6)
			draw_line(Vector2(lx0, cy + s * 0.02), Vector2(lx1, cy + s * 0.02), accent_color, 1.6)
			draw_line(Vector2(lx0, cy + s * 0.18), Vector2(lx1 - s * 0.06, cy + s * 0.18), Color(accent_color.r, accent_color.g, accent_color.b, 0.72), 1.4)
			# Đèn LED góc dưới phải
			draw_circle(Vector2(r.end.x - s * 0.16, r.end.y - s * 0.16), 1.6, Color(1.0, 0.92, 0.42, 0.98))

		IconKind.GLOVES:
			# Biểu tượng găng tay công nghệ tăng lực đấm
			var palm := Rect2(cx - s * 0.26, cy - s * 0.04, s * 0.52, s * 0.36)
			draw_rect(palm, Color(0.08, 0.22, 0.24, 0.96), true)
			draw_rect(palm, accent_color, false, 1.4)
			for i in range(4):
				var fx := cx - s * 0.24 + float(i) * (s * 0.13)
				draw_rect(Rect2(fx, cy - s * 0.30, s * 0.10, s * 0.24), Color(1.0, 0.86, 0.32, 0.95), true)
			draw_circle(Vector2(cx, cy + s * 0.14), s * 0.10, Color(0.9, 1.0, 1.0, 0.95))

		IconKind.NOTICE_STAR:
			# Biểu tượng kim cương / sao thông báo
			var d := s * 0.38
			var pts := PackedVector2Array([
				Vector2(cx, cy - d),
				Vector2(cx + d * 0.72, cy),
				Vector2(cx, cy + d),
				Vector2(cx - d * 0.72, cy),
			])
			draw_colored_polygon(pts, accent_color)
			draw_circle(Vector2(cx, cy), d * 0.28, Color(1.0, 1.0, 0.92, 0.95))

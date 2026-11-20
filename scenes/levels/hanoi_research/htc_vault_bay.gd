@tool
extends Polygon2D

## Vòm Buồng Chứa Dữ Liệu HTC (Server Vault Bay) - Thay thế cho ô vuông đỏ cũ
var _pulse: float = 0.0

func _ready() -> void:
	color = Color(0, 0, 0, 0) # Ẩn mảng màu đặc đỏ cũ
	z_index = -5
	queue_redraw()

func _process(dt: float) -> void:
	_pulse += dt
	queue_redraw()

func _draw() -> void:
	var x0: float = 2720.0
	var x1: float = 3500.0
	var y0: float = -210.0
	var y1: float = 220.0
	if polygon.size() >= 4:
		x0 = polygon[0].x
		x1 = polygon[0].x
		y0 = polygon[0].y
		y1 = polygon[0].y
		for pt in polygon:
			x0 = minf(x0, pt.x)
			x1 = maxf(x1, pt.x)
			y0 = minf(y0, pt.y)
			y1 = maxf(y1, pt.y)
	var w: float = x1 - x0
	var h: float = y1 - y0

	# 1. Khung vòm mở thoáng đãng - KHÔNG vẽ mảng nền che lấp Background máy chủ R03

	# 2. Hai cột vòm chịu lực cảnh báo (Reinforced Vault Blast Columns)
	var col_w: float = 26.0
	var pillar_col := Color(0.12, 0.10, 0.18, 0.96)
	var alert_col := Color(1.0, 0.32, 0.38, 0.90)

	# Cột trái
	draw_rect(Rect2(x0 - 8.0, y0, col_w, h), pillar_col, true)
	draw_rect(Rect2(x0 - 8.0, y0, col_w, h), alert_col, false, 2.0)
	# Vạch cảnh báo an ninh trên cột
	for i in range(8):
		var sy: float = y0 + 35.0 + float(i) * 45.0
		draw_line(Vector2(x0 - 6.0, sy), Vector2(x0 + 16.0, sy + 14.0), Color(1.0, 0.35, 0.35, 0.45), 2.0)

	# Cột phải
	draw_rect(Rect2(x1 - 18.0, y0, col_w, h), pillar_col, true)
	draw_rect(Rect2(x1 - 18.0, y0, col_w, h), alert_col, false, 2.0)
	for i in range(8):
		var sy: float = y0 + 35.0 + float(i) * 45.0
		draw_line(Vector2(x1 - 16.0, sy), Vector2(x1 + 6.0, sy + 14.0), Color(1.0, 0.35, 0.35, 0.45), 2.0)

	# 3. Giàn dầm thép trần (Top Ceiling Girder Truss)
	draw_rect(Rect2(x0, y0, w, 28.0), Color(0.10, 0.08, 0.16, 0.95), true)
	draw_line(Vector2(x0, y0 + 28.0), Vector2(x1, y0 + 28.0), alert_col, 2.5)

	# Đèn chớp cảnh báo Mini-Boss trên giàn trần
	var blink := 0.45 + 0.55 * sin(_pulse * 4.2)
	draw_circle(Vector2(x0 + 110.0, y0 + 14.0), 7.0, Color(1.0, 0.25, 0.35, blink))
	draw_circle(Vector2(x0 + w * 0.5, y0 + 14.0), 7.0, Color(1.0, 0.25, 0.35, blink))
	draw_circle(Vector2(x1 - 110.0, y0 + 14.0), 7.0, Color(1.0, 0.25, 0.35, blink))

	# 4. Viền giới hạn đấu trường tinh tế (Sleek Arena Boundary Lines)
	draw_line(Vector2(x0 + 22.0, y1), Vector2(x1 - 22.0, y1), Color(0.85, 0.28, 0.35, 0.75), 2.0)

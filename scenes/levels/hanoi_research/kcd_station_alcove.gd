@tool
extends Polygon2D

## Vòm Trạm KCD (Tech Pavilion / Arch) - Thay thế cho ô vuông xanh cũ
var _pulse: float = 0.0

func _ready() -> void:
	color = Color(0, 0, 0, 0) # Ẩn mảng màu đặc xanh cũ
	z_index = -4
	queue_redraw()

func _process(dt: float) -> void:
	_pulse += dt
	queue_redraw()

func _draw() -> void:
	var x0: float = 3560.0
	var x1: float = 3900.0
	var y0: float = -1045.0
	var y1: float = -900.0
	if polygon.size() >= 4:
		x0 = polygon[0].x
		x1 = polygon[1].x
		y0 = polygon[0].y
		y1 = polygon[2].y
	var w: float = x1 - x0
	var h: float = y1 - y0

	# 1. Khung vòm mở thoáng đãng - KHÔNG vẽ mảng nền đặc để hòa hợp 100% với Background phòng R04

	# 2. Hai cột vòm chịu lực thanh mảnh hai bên (Left & Right Tech Columns)
	var pillar_col := Color(0.12, 0.18, 0.25, 0.96)
	var trim_col := Color(0.32, 0.88, 0.82, 0.85)
	# Cột trái
	draw_rect(Rect2(x0 - 6.0, y0 + 15.0, 14.0, h - 15.0), pillar_col, true)
	draw_rect(Rect2(x0 - 6.0, y0 + 15.0, 14.0, h - 15.0), trim_col, false, 1.5)
	draw_line(Vector2(x0 + 1.0, y0 + 25.0), Vector2(x0 + 1.0, y1 - 6.0), Color(0.4, 1.0, 0.85, 0.9), 1.5)

	# Cột phải
	draw_rect(Rect2(x1 - 8.0, y0 + 15.0, 14.0, h - 15.0), pillar_col, true)
	draw_rect(Rect2(x1 - 8.0, y0 + 15.0, 14.0, h - 15.0), trim_col, false, 1.5)
	draw_line(Vector2(x1 - 1.0, y0 + 25.0), Vector2(x1 - 1.0, y1 - 6.0), Color(0.4, 1.0, 0.85, 0.9), 1.5)

	# 3. Mái Vòm Thép Công Nghệ (Arched Canopy Roof)
	var arch_pts := PackedVector2Array()
	var num_pts := 20
	for i in range(num_pts + 1):
		var t := float(i) / float(num_pts)
		var px := x0 + t * w
		var py := (y0 + 24.0) - sin(t * PI) * 24.0
		arch_pts.append(Vector2(px, py))
	
	draw_polyline(arch_pts, Color(0.35, 0.95, 0.88, 0.95), 3.0)
	
	# Khung giàn chịu lực dưới mái vòm
	var truss_pts := PackedVector2Array()
	for i in range(num_pts + 1):
		var t := float(i) / float(num_pts)
		var px := x0 + t * w
		var py := (y0 + 36.0) - sin(t * PI) * 18.0
		truss_pts.append(Vector2(px, py))
	draw_polyline(truss_pts, Color(0.18, 0.32, 0.42, 0.85), 1.5)

	# Đèn xưởng chiếu sáng nhẹ (Warm Workshop Spotlights)
	var glow_alpha := 0.18 + 0.06 * sin(_pulse * 3.5)
	draw_circle(Vector2(x0 + w * 0.5, y0 + 30.0), 12.0, Color(0.35, 0.95, 0.85, glow_alpha * 2.0))

	# 4. Biển hiệu trạm gọn gàng trên vòm (Station Neon Sign)
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			Vector2(x0, y0 + 14.0),
			"TRẠM TRANG BỊ",
			HORIZONTAL_ALIGNMENT_CENTER,
			w,
			11,
			Color(0.45, 1.0, 0.88, 0.95)
		)

@tool
extends StaticBody2D
class_name CoastalCratePlatform

## Crate / Thùng hàng công nghiệp ven biển Đà Nẵng:
## Vừa làm chướng ngại vật/bậc đứng leo cao vững chãi cho Sam,
## vừa khớp 100% với thùng vàng kẻ sọc đen & thùng thép xanh trong hình nền R09/R08.

enum CrateStyle {
	YELLOW_HAZARD,
	BLUE_STEEL,
	WOODEN_CARGO
}

@export var style: CrateStyle = CrateStyle.YELLOW_HAZARD:
	set(v):
		style = v
		queue_redraw()

@export var crate_size: Vector2 = Vector2(68.0, 38.0):
	set(v):
		crate_size = Vector2(maxf(24.0, v.x), maxf(16.0, v.y))
		_update_collision()
		queue_redraw()

@export var is_one_way: bool = true:
	set(v):
		is_one_way = v
		_update_collision()

var _col: CollisionShape2D = null

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_update_collision()
	queue_redraw()

func _update_collision() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		add_child(_col)
	var shape := _col.shape as RectangleShape2D
	if shape == null:
		shape = RectangleShape2D.new()
		_col.shape = shape
	shape.size = crate_size
	# Đặt tâm shape tại Vector2(0, 0)
	_col.position = Vector2.ZERO
	_col.one_way_collision = is_one_way

func _draw() -> void:
	var w := crate_size.x
	var h := crate_size.y
	var hw := w * 0.5
	var hh := h * 0.5
	var r := Rect2(-hw, -hh, w, h)

	match style:
		CrateStyle.YELLOW_HAZARD:
			_draw_yellow_hazard_crate(r)
		CrateStyle.BLUE_STEEL:
			_draw_blue_steel_crate(r)
		CrateStyle.WOODEN_CARGO:
			_draw_wooden_crate(r)

func _draw_yellow_hazard_crate(r: Rect2) -> void:
	# 1. Nền vàng công nghiệp đậm
	var bg_yellow := Color(0.92, 0.74, 0.12, 0.98)
	var dk_yellow := Color(0.68, 0.52, 0.08, 0.98)
	var stripe_col := Color(0.12, 0.15, 0.20, 0.98)
	var border_col := Color(0.24, 0.28, 0.36, 0.98)
	var steel_plate := Color(0.35, 0.42, 0.52, 0.98)
	var rivet_col := Color(0.95, 0.88, 0.45, 0.98)

	draw_rect(r, bg_yellow, true)

	# 2. Các vạch sọc chéo đen cảnh báo nguy hiểm (/ / / /)
	var stripe_w := 14.0
	var step := 24.0
	var start_x := r.position.x - r.size.y
	while start_x < r.end.x:
		var p1 := Vector2(start_x, r.end.y)
		var p2 := Vector2(start_x + stripe_w, r.end.y)
		var p3 := Vector2(start_x + stripe_w + r.size.y, r.position.y)
		var p4 := Vector2(start_x + r.size.y, r.position.y)

		# Cắt gọn đa giác sọc chéo vào khung thùng
		var poly := PackedVector2Array([
			Vector2(clampf(p1.x, r.position.x, r.end.x), p1.y),
			Vector2(clampf(p2.x, r.position.x, r.end.x), p2.y),
			Vector2(clampf(p3.x, r.position.x, r.end.x), p3.y),
			Vector2(clampf(p4.x, r.position.x, r.end.x), p4.y),
		])
		if poly[0].x < poly[1].x and poly[3].x < poly[2].x:
			draw_colored_polygon(poly, stripe_col)
		start_x += step

	# 3. Gờ bóng đổ đáy & cạnh
	draw_rect(Rect2(r.position.x, r.end.y - 4.0, r.size.x, 4.0), dk_yellow, true)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 3.5), Color(1.0, 0.92, 0.45, 0.95), true)

	# 4. Viền khung sắt bảo vệ
	draw_rect(r, border_col, false, 2.0)

	# 5. Các miếng bọc góc thép chữ L có bu-lông ở 4 góc thùng
	var corner_sz := minf(12.0, minf(r.size.x * 0.25, r.size.y * 0.35))
	# Góc trên trái
	draw_rect(Rect2(r.position.x, r.position.y, corner_sz, 4.0), steel_plate, true)
	draw_rect(Rect2(r.position.x, r.position.y, 4.0, corner_sz), steel_plate, true)
	draw_circle(r.position + Vector2(2.5, 2.5), 1.2, rivet_col)
	# Góc trên phải
	draw_rect(Rect2(r.end.x - corner_sz, r.position.y, corner_sz, 4.0), steel_plate, true)
	draw_rect(Rect2(r.end.x - 4.0, r.position.y, 4.0, corner_sz), steel_plate, true)
	draw_circle(Vector2(r.end.x - 2.5, r.position.y + 2.5), 1.2, rivet_col)
	# Góc dưới trái
	draw_rect(Rect2(r.position.x, r.end.y - 4.0, corner_sz, 4.0), steel_plate, true)
	draw_rect(Rect2(r.position.x, r.end.y - corner_sz, 4.0, corner_sz), steel_plate, true)
	draw_circle(Vector2(r.position.x + 2.5, r.end.y - 2.5), 1.2, rivet_col)
	# Góc dưới phải
	draw_rect(Rect2(r.end.x - corner_sz, r.end.y - 4.0, corner_sz, 4.0), steel_plate, true)
	draw_rect(Rect2(r.end.x - 4.0, r.end.y - corner_sz, 4.0, corner_sz), steel_plate, true)
	draw_circle(r.end - Vector2(2.5, 2.5), 1.2, rivet_col)

func _draw_blue_steel_crate(r: Rect2) -> void:
	# Thùng thép xanh có khung chữ X chịu lực (như ảnh nền R09)
	var bg_blue := Color(0.14, 0.24, 0.42, 0.98)
	var dk_blue := Color(0.08, 0.14, 0.26, 0.98)
	var brace_col := Color(0.24, 0.38, 0.62, 0.98)
	var brace_edge := Color(0.38, 0.60, 0.88, 0.95)
	var border_col := Color(0.20, 0.30, 0.46, 0.98)
	var center_disk := Color(0.88, 0.72, 0.25, 0.98)

	draw_rect(r, bg_blue, true)
	draw_rect(Rect2(r.position.x, r.end.y - 4.0, r.size.x, 4.0), dk_blue, true)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 3.5), Color(0.45, 0.85, 1.0, 0.95), true)

	# Khung thép chữ X chịu tải
	var inset := 4.0
	var p_tl := r.position + Vector2(inset, inset)
	var p_br := r.end - Vector2(inset, inset)
	var p_tr := Vector2(r.end.x - inset, r.position.y + inset)
	var p_bl := Vector2(r.position.x + inset, r.end.y - inset)

	draw_line(p_tl, p_br, brace_col, 5.0)
	draw_line(p_tl, p_br, brace_edge, 1.5)
	draw_line(p_tr, p_bl, brace_col, 5.0)
	draw_line(p_tr, p_bl, brace_edge, 1.5)

	# Vòng tròn kim loại gắn bu-lông ở tâm chữ X
	var center := r.get_center()
	draw_circle(center, 6.0, dk_blue)
	draw_circle(center, 4.5, center_disk)
	draw_circle(center, 2.0, dk_blue)

	# Viền khung bảo vệ
	draw_rect(r, border_col, false, 2.2)

	# Bu lông các góc
	var corners := [r.position + Vector2(4, 4), Vector2(r.end.x - 4, r.position.y + 4), Vector2(r.position.x + 4, r.end.y - 4), r.end - Vector2(4, 4)]
	for c in corners:
		draw_circle(c, 1.6, center_disk)

func _draw_wooden_crate(r: Rect2) -> void:
	# Thùng gỗ cổ điển gia cố góc sắt
	var wood_bg := Color(0.52, 0.35, 0.20, 0.98)
	var wood_dk := Color(0.36, 0.24, 0.12, 0.98)
	var wood_hi := Color(0.72, 0.50, 0.30, 0.98)
	var iron_col := Color(0.24, 0.26, 0.30, 0.98)

	draw_rect(r, wood_bg, true)

	# Các nan gỗ ngang
	var plank_h := r.size.y / 3.0
	for pi in range(1, 3):
		var py := r.position.y + float(pi) * plank_h
		draw_line(Vector2(r.position.x, py), Vector2(r.end.x, py), wood_dk, 2.0)
		draw_line(Vector2(r.position.x, py + 1.0), Vector2(r.end.x, py + 1.0), wood_hi, 1.0)

	# Viền góc sắt
	draw_rect(r, iron_col, false, 2.5)
	# Thanh sắt chữ X
	draw_line(r.position, r.end, iron_col, 3.0)
	draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), iron_col, 3.0)

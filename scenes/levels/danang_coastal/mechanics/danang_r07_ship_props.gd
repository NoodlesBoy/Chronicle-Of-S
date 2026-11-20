@tool
extends Node2D
class_name DanangR07ShipProps

const ART = preload("res://scenes/levels/danang_coastal/mechanics/danang_realistic_art.gd")

## Trang trí kiến trúc khoang tàu 2 tầng thật (boong trên & khoang dưới hẹp) cho Room 7:
## vách thép tán đinh, khung giàn trần, cửa sổ tròn nhìn ra biển đêm, đèn treo lồng sắt, thùng hàng,
## và mặt sàn thép nhám diamond-plate công nghiệp.

@export var origin_x: float = 1536.0:
	set(value):
		origin_x = value
		_sync_overlay()
		queue_redraw()

@export var hold_width: float = 960.0:
	set(value):
		hold_width = maxf(640.0, value)
		_sync_overlay()
		queue_redraw()

@export var deck_gap_start: float = 664.0:
	set(value):
		deck_gap_start = value
		_sync_overlay()
		queue_redraw()

@export var deck_gap_end: float = 774.0:
	set(value):
		deck_gap_end = value
		_sync_overlay()
		queue_redraw()

var _time := 0.0
var _redraw_accum := 0.0
var _floor_overlay: Node2D = null

func _ready() -> void:
	_ensure_floor_overlay()
	queue_redraw()
	if not Engine.is_editor_hint() and OS.has_feature("web"):
		set_process(false)

func _ensure_floor_overlay() -> void:
	if is_instance_valid(_floor_overlay):
		return
	var existing := get_node_or_null("SteelFloorOverlay")
	if existing is Node2D:
		_floor_overlay = existing as Node2D
	else:
		_floor_overlay = _SteelFloorOverlay.new()
		_floor_overlay.name = "SteelFloorOverlay"
		_floor_overlay.z_index = 4
		add_child(_floor_overlay)
	_sync_overlay()

func _sync_overlay() -> void:
	if is_instance_valid(_floor_overlay):
		_floor_overlay.set("owner_props", self)
		_floor_overlay.queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	if not Engine.is_editor_hint():
		_redraw_accum += delta
		if _redraw_accum >= 0.083:
			_redraw_accum = 0.0
			queue_redraw()

func _draw() -> void:
	var ox := origin_x
	var w := hold_width
	# 1. Vách sau & trần khoang dưới tối thẫm tạo không gian khoang thân tàu
	draw_rect(Rect2(ox, 514.0, w, 134.0), Color(0.05, 0.07, 0.11, 0.90), true)

	# Khung sườn thép tàu dựng dọc & bu-lông dọc theo thân khoang
	var rx := 36.0
	while rx <= w - 36.0:
		var gx: float = ox + rx
		draw_rect(Rect2(gx - 8.0, 514.0, 16.0, 134.0), Color(0.11, 0.15, 0.21, 0.95), true)
		draw_rect(Rect2(gx - 8.0, 514.0, 16.0, 134.0), Color(0.26, 0.34, 0.44, 0.85), false, 1.5)
		for ry in [528.0, 560.0, 594.0, 628.0]:
			draw_circle(Vector2(gx, ry), 2.0, Color(0.55, 0.62, 0.72, 0.8))
		rx += 150.0

	# Đường ống áp suất chạy ngang sát trần khoang dưới + khớp nối đồng
	var pipe_len := maxf(240.0, deck_gap_start - 18.0)
	draw_rect(Rect2(ox + 16.0, 520.0, pipe_len, 8.0), Color(0.24, 0.28, 0.34, 0.95), true)
	draw_rect(Rect2(ox + 16.0, 520.0, pipe_len, 2.5), Color(0.48, 0.56, 0.66, 0.85), true)
	var px := 110.0
	while px < pipe_len:
		draw_rect(Rect2(ox + px - 4.0, 518.0, 8.0, 12.0), Color(0.58, 0.42, 0.20), true)
		px += 150.0

	# 2. Cửa sổ tròn (Portholes) nhìn thấy biển đêm & ánh trăng ngoài khoang
	var port_x := 115.0
	while port_x <= w - 70.0:
		if port_x < deck_gap_start - 20.0 or port_x > deck_gap_end + 20.0:
			var center := Vector2(ox + port_x, 578.0)
			draw_circle(center, 17.0, Color(0.03, 0.09, 0.17, 1.0))
			draw_arc(center, 11.0, 0.2, PI - 0.2, 12, Color(0.16, 0.48, 0.70, 0.55), 3.0)
			draw_arc(center, 17.0, 0.0, TAU, 20, Color(0.38, 0.45, 0.54, 1.0), 3.5)
			for a_i in range(6):
				var ang := float(a_i) * TAU / 6.0
				draw_circle(center + Vector2(cos(ang), sin(ang)) * 17.0, 1.5, Color(0.75, 0.78, 0.84))
		port_x += 210.0

	# 3. Đèn lồng bảo vệ bằng thép treo đung đưa dịu nhẹ trong khoang
	var lx := 190.0
	while lx <= w - 120.0:
		var sway := sin(_time * 1.9 + lx * 0.01) * 4.0
		var top_pt := Vector2(ox + lx, 514.0)
		var bulb_pt := Vector2(ox + lx + sway, 536.0)
		draw_line(top_pt, bulb_pt, Color(0.28, 0.32, 0.38), 2.0)
		draw_circle(bulb_pt, 30.0, Color(1.0, 0.78, 0.32, 0.11))
		draw_circle(bulb_pt, 12.0, Color(1.0, 0.82, 0.36, 0.28))
		draw_circle(bulb_pt, 4.5, Color(1.0, 0.94, 0.70, 0.96))
		draw_arc(bulb_pt, 6.5, 0.0, TAU, 10, Color(0.32, 0.36, 0.42), 1.4)
		lx += 270.0

	# 4. Thùng hàng & hòm thép quân dụng xếp cạnh vách khoang (nền z âm không cản đường)
	for crate_x in [52.0, 340.0, deck_gap_start - 48.0, w - 76.0]:
		if crate_x > 16.0 and crate_x < w - 40.0:
			var cr := Rect2(ox + crate_x, 616.0, 36.0, 32.0)
			draw_rect(cr, Color(0.18, 0.21, 0.26, 0.96), true)
			draw_rect(cr, Color(0.45, 0.52, 0.60, 0.9), false, 1.8)
			draw_line(cr.position, cr.end, Color(0.30, 0.36, 0.42), 1.6)
			draw_line(Vector2(cr.end.x, cr.position.y), Vector2(cr.position.x, cr.end.y), Color(0.30, 0.36, 0.42), 1.6)

	# 5. Lan can thép công nghiệp dọc boong trên tàu (y = 466..492) & khung lối xuống hầm
	var left_rail_end := maxf(40.0, deck_gap_start - 2.0)
	draw_line(Vector2(ox + 10.0, 466.0), Vector2(ox + left_rail_end, 466.0), Color(0.48, 0.56, 0.66, 0.85), 2.2)
	for rail_x in range(20, int(left_rail_end), 58):
		draw_line(Vector2(ox + float(rail_x), 466.0), Vector2(ox + float(rail_x), 492.0), Color(0.42, 0.50, 0.60, 0.85), 2.4)
	# Lan can đoạn boong phải sau lối thang
	var right_rail_start := deck_gap_end + 2.0
	if right_rail_start < w - 20.0:
		draw_line(Vector2(ox + right_rail_start, 466.0), Vector2(ox + w - 10.0, 466.0), Color(0.48, 0.56, 0.66, 0.85), 2.2)
		var rrail_x := right_rail_start + 4.0
		while rrail_x <= w - 16.0:
			draw_line(Vector2(ox + rrail_x, 466.0), Vector2(ox + rrail_x, 492.0), Color(0.42, 0.50, 0.60, 0.85), 2.4)
			rrail_x += 66.0


class _SteelFloorOverlay extends Node2D:
	var owner_props: DanangR07ShipProps = null

	func _draw() -> void:
		if not is_instance_valid(owner_props):
			return
		var ox := owner_props.origin_x
		var w := owner_props.hold_width
		var tex: Texture2D = ART.get_ship_steel_deck_texture()

		# 1. Mặt sàn kim loại sắt diamond-plate gọn gàng cho Khoang Dưới (y = 648..674, dày 26px thay vì 112px)
		var lower_rect := Rect2(ox, 648.0, w, 26.0)
		_draw_metal_slab(lower_rect, tex, 128.0)

		# 2. Mặt sàn thép cho Boong Trên Trái & Boong Trên Phải (y = 492..514)
		var gap_s := owner_props.deck_gap_start
		var gap_e := owner_props.deck_gap_end
		if gap_s > 0.0:
			_draw_metal_slab(Rect2(ox, 492.0, gap_s, 22.0), tex, 128.0)
		if gap_e < w:
			_draw_metal_slab(Rect2(ox + gap_e, 492.0, w - gap_e, 22.0), tex, 128.0)

	func _draw_metal_slab(rect: Rect2, tex: Texture2D, seam_step: float) -> void:
		if tex:
			draw_texture_rect(tex, rect, true, Color(0.95, 0.98, 1.04, 1.0))
		else:
			draw_rect(rect, Color(0.22, 0.25, 0.30, 1.0), true)

		# Ánh sáng phản chiếu kim loại ngang mép sàn trên + dải phản xạ sáng giữa tấm
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 4.0), Color(0.58, 0.64, 0.72, 0.78), true)
		draw_line(Vector2(rect.position.x, rect.position.y + 0.5), Vector2(rect.end.x, rect.position.y + 0.5), Color(0.82, 0.88, 0.95, 0.92), 1.5)
		draw_rect(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, minf(22.0, rect.size.y - 4.0)), Color(0.45, 0.52, 0.60, 0.16), true)
		draw_rect(Rect2(rect.position.x, rect.end.y - 5.0, rect.size.x, 5.0), Color(0.05, 0.07, 0.10, 0.75), true)

		# Khớp nối tấm thép hàn dọc + bu-lông chìm ở các góc
		var sx := rect.position.x + seam_step
		while sx < rect.end.x - 16.0:
			draw_line(Vector2(sx, rect.position.y + 1.0), Vector2(sx, rect.end.y - 1.0), Color(0.08, 0.10, 0.14, 0.88), 2.0)
			draw_line(Vector2(sx + 1.5, rect.position.y + 1.0), Vector2(sx + 1.5, rect.end.y - 1.0), Color(0.56, 0.62, 0.70, 0.45), 1.0)
			for side_dx in [-6.0, 7.0]:
				draw_circle(Vector2(sx + side_dx, rect.position.y + 8.0), 1.8, Color(0.10, 0.12, 0.16, 0.95))
				draw_circle(Vector2(sx + side_dx - 0.4, rect.position.y + 7.6), 1.0, Color(0.62, 0.68, 0.76, 0.80))
				if rect.size.y > 40.0:
					draw_circle(Vector2(sx + side_dx, rect.position.y + 34.0), 1.8, Color(0.10, 0.12, 0.16, 0.95))
					draw_circle(Vector2(sx + side_dx - 0.4, rect.position.y + 33.6), 1.0, Color(0.62, 0.68, 0.76, 0.80))
			sx += seam_step

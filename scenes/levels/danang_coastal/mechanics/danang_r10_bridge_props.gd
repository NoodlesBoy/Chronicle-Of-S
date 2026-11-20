@tool
extends Node2D
class_name DanangR10BridgeProps

## Vẽ trực quan Sàn đường cống đá dưới chân cầu (khớp 1:1 với ảnh nền R10 khu vực lan can vàng)
## và mặt sàn Cầu Rồng (BridgeDeckLeft / Right) trùng khớp vị trí & màu sắc sàn cầu trong hình nền R10.
## Đồng thời vẽ 4 Cột Trụ công nghệ Cầu Rồng to bản rõ nét (w = 116px), các bậc vòm sắt nhỏ màu vàng
## và dầm cầu sập tại Trụ 3 nơi Sam rơi xuống.

@export var origin_x: float = 5952.0
@export var ladder_x: float = 6120.0
@export var ladder_gap_half: float = 26.0

const TEX_PILLAR := preload("res://assets/backgrounds/danang/pillar_dragon_tech.png")

var _brittle_cracking := false
var _brittle_broken := false

func _ready() -> void:
	add_to_group("r10_bridge_props")
	queue_redraw()

func set_brittle_cracking(val: bool) -> void:
	_brittle_cracking = val
	queue_redraw()

func set_brittle_broken(val: bool) -> void:
	_brittle_broken = val
	_brittle_cracking = false
	queue_redraw()

func _draw() -> void:
	_draw_lower_culvert_stone_floor()
	_draw_tech_river_pillars()

	# Sàn cầu bên trái kéo liền mạch qua Trụ 3 tới x = 7456
	_draw_dragon_bridge_deck_segment(5952.0, ladder_x - ladder_gap_half, 372.0, 410.0)
	_draw_ladder_hatch_frame(ladder_x - ladder_gap_half, ladder_x + ladder_gap_half, 372.0, 410.0)
	_draw_dragon_bridge_deck_segment(ladder_x + ladder_gap_half, 7456.0, 372.0, 410.0)

	# Đoạn sàn cầu mục nứt lệch sang phải Trụ 3 gần Đầu Rồng (x = 7456..7548):
	var gm := get_node_or_null("/root/GameManager")
	var is_broken := _brittle_broken or (not Engine.is_editor_hint() and gm != null and bool(gm.get_meta("r10_railing_broken", false)))
	if not is_broken:
		_draw_brittle_bridge_deck_segment(7456.0, 7548.0, 372.0, 410.0)
	else:
		_draw_broken_bridge_gap_edges(7456.0, 7548.0, 372.0, 410.0)

	# Đoạn sàn cầu tiếp nối từ mép trái Trụ 4 (x = 7548) tới trước sàn bí mật (x = 7710) — nằm đè lên cổ rồng
	_draw_dragon_bridge_deck_segment(7548.0, 7710.0, 372.0, 410.0)

	# Đoạn sàn cầu tiếp nối từ sau sàn bí mật (x = 7810) kéo dài hết màn chơi tới sát tường phải (x = 8260)
	_draw_dragon_bridge_deck_segment(7810.0, 8260.0, 372.0, 410.0)

	# Sàn kè đá xám phía bên phải 2 ống thông hơi trùng khớp với nền bờ kè trong hình nền (x = 7964..8260, y = 690)
	_draw_embankment_stone_floor(7964.0, 8260.0, 690.0, 26.0)

	_draw_practice_column_details()
	_draw_golden_arch_platforms()
	_draw_collapsed_girder_pillar3()

func _draw_lower_culvert_stone_floor() -> void:
	var x0 := 5952.0
	var x1 := 6396.0
	var y0 := 690.0
	var h := 26.0

	# Nền khối đá xám xanh đậm
	draw_rect(Rect2(x0, y0, x1 - x0, h), Color(0.41, 0.44, 0.59, 0.96), true)
	draw_rect(Rect2(x0, y0 + h - 6.0, x1 - x0, 6.0), Color(0.16, 0.20, 0.36, 0.98), true)
	draw_rect(Rect2(x0, y0, x1 - x0, 4.0), Color(0.94, 0.84, 0.48, 0.95), true)
	draw_line(Vector2(x0, y0 + 4.5), Vector2(x1, y0 + 4.5), Color(0.52, 0.44, 0.40, 0.90), 1.5)

	var block_w := 44.0
	var bx := x0
	var idx := 0
	while bx < x1:
		var bw := minf(block_w, x1 - bx)
		var tone := 0.03 * float((idx % 3) - 1)
		var slab_col := Color(0.42 + tone, 0.45 + tone, 0.60 + tone, 0.94)
		draw_rect(Rect2(bx + 1.5, y0 + 5.0, maxf(2.0, bw - 3.0), h - 11.0), slab_col, true)
		draw_line(Vector2(bx, y0 + 4.0), Vector2(bx, y0 + h), Color(0.12, 0.14, 0.26, 0.92), 2.0)
		if bw > 18.0:
			var rust_x := bx + 8.0 + float((idx * 11) % 18)
			draw_colored_polygon(PackedVector2Array([
				Vector2(rust_x - 4.0, y0 + 1.0),
				Vector2(rust_x + 5.0, y0 + 1.0),
				Vector2(rust_x + 2.0, y0 + 11.0),
				Vector2(rust_x - 2.0, y0 + 9.0),
			]), Color(0.84, 0.42, 0.12, 0.88))
		bx += block_w
		idx += 1

	draw_line(Vector2(x0, y0 + h), Vector2(x1, y0 + h), Color(0.06, 0.08, 0.19, 0.98), 2.0)

	var mx0 := 6396.0
	var mx1 := 6912.0
	var my0 := 650.0
	var mh := 22.0
	draw_rect(Rect2(mx0, my0, mx1 - mx0, mh), Color(0.49, 0.48, 0.63, 0.92), true)
	draw_rect(Rect2(mx0, my0, mx1 - mx0, 3.5), Color(0.95, 0.85, 0.42, 0.92), true)
	draw_rect(Rect2(mx0, my0 + mh - 5.0, mx1 - mx0, 5.0), Color(0.14, 0.19, 0.36, 0.96), true)
	var mbx := mx0
	while mbx < mx1:
		draw_line(Vector2(mbx, my0 + 3.0), Vector2(mbx, my0 + mh), Color(0.15, 0.18, 0.30, 0.88), 1.8)
		mbx += 48.0

func _draw_dragon_bridge_deck_segment(x0: float, x1: float, y0: float, y1: float) -> void:
	if x1 <= x0:
		return
	var w := x1 - x0
	var h := y1 - y0
	draw_rect(Rect2(x0, y0, w, 7.0), Color(0.60, 0.56, 0.88, 0.98), true)
	draw_line(Vector2(x0, y0 + 1.0), Vector2(x1, y0 + 1.0), Color(0.80, 0.75, 0.98, 0.98), 2.0)
	draw_rect(Rect2(x0, y0 + 4.0, w, 3.5), Color(0.39, 0.39, 0.78, 0.98), true)

	draw_rect(Rect2(x0, y0 + 7.5, w, 9.5), Color(0.03, 0.13, 0.43, 0.98), true)
	draw_rect(Rect2(x0, y0 + 17.0, w, 12.0), Color(0.18, 0.25, 0.66, 0.98), true)
	draw_line(Vector2(x0, y0 + 23.0), Vector2(x1, y0 + 23.0), Color(0.34, 0.38, 0.82, 0.95), 2.5)
	draw_rect(Rect2(x0, y0 + 29.0, w, maxf(2.0, h - 29.0)), Color(0.02, 0.04, 0.36, 0.98), true)

	var gx := snappedf(x0, 48.0)
	if gx < x0:
		gx += 48.0
	while gx < x1 - 4.0:
		draw_line(Vector2(gx, y0 + 7.5), Vector2(gx, y1 - 2.0), Color(0.08, 0.12, 0.38, 0.85), 2.0)
		draw_circle(Vector2(gx + 6.0, y0 + 21.0), 1.6, Color(0.58, 0.62, 0.94, 0.85))
		gx += 48.0

## Vẽ đoạn sàn cầu mục lệch sang phải Trụ 3 gần Đầu Rồng (x = 7456..7548)
func _draw_brittle_bridge_deck_segment(x0: float, x1: float, y0: float, y1: float) -> void:
	var w := x1 - x0
	var h := y1 - y0
	var top_col := Color(0.88, 0.32, 0.18, 0.98) if _brittle_cracking else Color(0.50, 0.42, 0.35, 0.98)
	# Nền dầm gỗ/thép mục
	draw_rect(Rect2(x0, y0, w, 7.0), top_col, true)
	draw_line(Vector2(x0, y0 + 1.0), Vector2(x1, y0 + 1.0), Color(0.85, 0.65, 0.40, 0.98), 2.0)
	draw_rect(Rect2(x0, y0 + 7.5, w, h - 7.5), Color(0.24, 0.18, 0.12, 0.98), true)

	# Các vết nứt mục ngoằn ngoèo cảnh báo nguy hiểm
	draw_line(Vector2(x0 + 18.0, y0 + 2.0), Vector2(x0 + 36.0, y0 + 18.0), Color(0.08, 0.05, 0.03, 0.95), 2.5)
	draw_line(Vector2(x0 + 36.0, y0 + 18.0), Vector2(x0 + 52.0, y0 + 35.0), Color(0.08, 0.05, 0.03, 0.95), 2.2)
	draw_line(Vector2(x1 - 22.0, y0 + 3.0), Vector2(x1 - 38.0, y0 + 24.0), Color(0.08, 0.05, 0.03, 0.95), 2.5)

	# Gờ viền vàng/đỏ cảnh báo sàn yếu
	draw_line(Vector2(x0, y0 + 2.0), Vector2(x1, y0 + 2.0), Color(1.0, 0.65, 0.20, 0.75), 1.5)

## Vẽ 2 mép sàn cầu gãy nham nhở sau khi sàn mục đã sập xuống
func _draw_broken_bridge_gap_edges(x0: float, x1: float, y0: float, y1: float) -> void:
	var h := y1 - y0
	# Mép gãy bên trái (x0 = 7456)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0, y0),
		Vector2(x0 + 10.0, y0 + 5.0),
		Vector2(x0 + 4.0, y0 + 18.0),
		Vector2(x0 + 8.0, y0 + h),
		Vector2(x0, y0 + h)
	]), Color(0.32, 0.24, 0.16, 0.95))
	# Mép gãy bên phải (x1 = 7548)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x1, y0),
		Vector2(x1 - 9.0, y0 + 6.0),
		Vector2(x1 - 4.0, y0 + 19.0),
		Vector2(x1 - 8.0, y0 + h),
		Vector2(x1, y0 + h)
	]), Color(0.32, 0.24, 0.16, 0.95))

func _draw_ladder_hatch_frame(x0: float, x1: float, y0: float, y1: float) -> void:
	var w := x1 - x0
	draw_rect(Rect2(x0, y0, w, 8.0), Color(0.96, 0.78, 0.22, 0.95), true)
	draw_rect(Rect2(x0, y0, w, 8.0), Color(0.22, 0.14, 0.04, 0.95), false, 1.5)
	draw_rect(Rect2(x0 - 6.0, y0, 6.0, y1 - y0), Color(0.95, 0.76, 0.20, 0.95), true)
	draw_rect(Rect2(x1, y0, 6.0, y1 - y0), Color(0.95, 0.76, 0.20, 0.95), true)

func _draw_practice_column_details() -> void:
	var cx0 := 6350.0
	var cx1 := 6442.0
	var cy0 := 96.0
	var cy1 := 372.0
	var cw := cx1 - cx0
	var ch := cy1 - cy0
	var mid_cx := cx0 + cw * 0.5

	var col_gold := Color(0.98, 0.80, 0.22, 0.98)
	var col_gold_hi := Color(1.0, 0.95, 0.64, 0.95)
	var col_gold_dk := Color(0.60, 0.41, 0.08, 0.96)
	var col_outline := Color(0.16, 0.12, 0.05, 0.95)
	var col_navy := Color(0.13, 0.18, 0.34, 0.96)
	var col_navy_hi := Color(0.22, 0.29, 0.52, 0.94)
	var col_navy_dk := Color(0.08, 0.11, 0.22, 0.98)

	# 1. Nền khung tháp thép trên thành Cầu Rồng (đồng bộ với thành cầu, lan can & cột vòm vàng bên cạnh)
	draw_rect(Rect2(cx0 + 4.0, cy0 + 4.0, cw - 8.0, ch - 8.0), col_navy_dk, true)
	draw_rect(Rect2(cx0 + 10.0, cy0 + 8.0, cw - 20.0, ch - 18.0), col_navy, true)
	# Trục sống dọc thép xanh lam thành cầu ở chính giữa
	draw_rect(Rect2(mid_cx - 8.0, cy0 + 10.0, 16.0, ch - 22.0), col_navy_hi, true)
	draw_line(Vector2(mid_cx - 8.0, cy0 + 10.0), Vector2(mid_cx - 8.0, cy1 - 12.0), col_navy_dk, 1.5)
	draw_line(Vector2(mid_cx + 8.0, cy0 + 10.0), Vector2(mid_cx + 8.0, cy1 - 12.0), col_navy_dk, 1.5)

	# 2. Các khoang giàn thép vòm vàng Cầu Rồng (4 tầng ô giằng chéo + vòm cong vàng giống thành cầu)
	var bay_count := 4
	var inner_top := cy0 + 14.0
	var inner_bot := cy1 - 16.0
	var bay_h := (inner_bot - inner_top) / float(bay_count)
	var in_l := cx0 + 10.0
	var in_r := cx1 - 10.0

	for bi in range(bay_count):
		var by0 := inner_top + float(bi) * bay_h
		var by1 := by0 + bay_h
		# Giằng chéo chữ X màu vàng đồng bộ với cột giàn PracticeWallRight & vòm Cầu Rồng
		draw_line(Vector2(in_l + 2.0, by0 + 4.0), Vector2(in_r - 2.0, by1 - 4.0), col_gold_dk, 4.2)
		draw_line(Vector2(in_l + 2.0, by0 + 4.0), Vector2(in_r - 2.0, by1 - 4.0), col_gold, 2.2)
		draw_line(Vector2(in_r - 2.0, by0 + 4.0), Vector2(in_l + 2.0, by1 - 4.0), col_gold_dk, 4.2)
		draw_line(Vector2(in_r - 2.0, by0 + 4.0), Vector2(in_l + 2.0, by1 - 4.0), col_gold, 2.2)

		# Vòm sắt uốn vàng đặc trưng thành Cầu Rồng ở phần trên mỗi khoang
		var arch_pts := PackedVector2Array([
			Vector2(in_l, by0 + 18.0),
			Vector2(in_l + 10.0, by0 + 7.0),
			Vector2(mid_cx, by0 + 3.0),
			Vector2(in_r - 10.0, by0 + 7.0),
			Vector2(in_r, by0 + 18.0),
		])
		draw_polyline(arch_pts, col_gold_dk, 4.0, true)
		draw_polyline(arch_pts, col_gold, 2.2, true)
		draw_polyline(arch_pts, col_gold_hi, 1.0, true)

		# Nút giao đinh tán vàng tâm chữ X
		var center_pt := Vector2(mid_cx, (by0 + by1) * 0.5)
		draw_circle(center_pt, 4.2, col_gold_dk)
		draw_circle(center_pt, 2.6, col_gold_hi)

		# Dầm ngang mặt bích vàng ngăn giữa các khoang
		if bi > 0:
			draw_rect(Rect2(cx0 + 4.0, by0 - 4.0, cw - 8.0, 8.0), col_gold, true)
			draw_line(Vector2(cx0 + 4.0, by0 - 3.0), Vector2(cx1 - 4.0, by0 - 3.0), col_gold_hi, 1.4)
			draw_line(Vector2(cx0 + 4.0, by0 + 3.5), Vector2(cx1 - 4.0, by0 + 3.5), col_gold_dk, 1.6)
			draw_rect(Rect2(cx0 + 4.0, by0 - 4.0, cw - 8.0, 8.0), col_outline, false, 1.2)
			for rx in [cx0 + 14.0, mid_cx, cx1 - 14.0]:
				draw_circle(Vector2(rx, by0), 1.6, col_outline)

	# 3. Hai trụ biên thép chữ H màu vàng Cầu Rồng 2 bên sườn
	# Sườn trái
	draw_rect(Rect2(cx0, cy0 + 4.0, 10.0, ch - 12.0), col_gold, true)
	draw_line(Vector2(cx0 + 1.5, cy0 + 5.0), Vector2(cx0 + 1.5, cy1 - 9.0), col_gold_hi, 2.0)
	draw_line(Vector2(cx0 + 8.5, cy0 + 5.0), Vector2(cx0 + 8.5, cy1 - 9.0), col_gold_dk, 2.0)
	draw_rect(Rect2(cx0, cy0 + 4.0, 10.0, ch - 12.0), col_outline, false, 1.3)
	# Sườn phải
	draw_rect(Rect2(cx1 - 10.0, cy0 + 4.0, 10.0, ch - 12.0), col_gold, true)
	draw_line(Vector2(cx1 - 8.5, cy0 + 5.0), Vector2(cx1 - 8.5, cy1 - 9.0), col_gold_hi, 2.0)
	draw_line(Vector2(cx1 - 1.5, cy0 + 5.0), Vector2(cx1 - 1.5, cy1 - 9.0), col_gold_dk, 2.0)
	draw_rect(Rect2(cx1 - 10.0, cy0 + 4.0, 10.0, ch - 12.0), col_outline, false, 1.3)

	# Đinh tán dọc 2 trụ biên & Đèn LED lam chỉ báo bám tường dọc sườn phải (hướng đối diện cột phụ)
	for ti in range(1, 5):
		var ty := cy0 + float(ti) * 56.0
		draw_circle(Vector2(cx0 + 5.0, ty), 1.5, col_outline)
		draw_circle(Vector2(cx1 - 5.0, ty), 1.5, col_outline)
		draw_rect(Rect2(cx1 - 2.0, ty - 24.0, 4.0, 18.0), Color(0.35, 0.92, 1.0, 0.92), true)

	# 4. Chân đế thép thành cầu neo bu-lông vững chắc xuống mặt sàn Cầu Rồng (y = 372)
	draw_rect(Rect2(cx0 - 8.0, cy1 - 14.0, cw + 16.0, 14.0), col_navy_dk, true)
	draw_rect(Rect2(cx0 - 6.0, cy1 - 14.0, cw + 12.0, 5.0), col_gold, true)
	draw_line(Vector2(cx0 - 5.0, cy1 - 13.0), Vector2(cx1 + 5.0, cy1 - 13.0), col_gold_hi, 1.4)
	draw_rect(Rect2(cx0 - 8.0, cy1 - 14.0, cw + 16.0, 14.0), col_outline, false, 1.5)
	for bx_off in [-36.0, -18.0, 18.0, 36.0]:
		draw_circle(Vector2(mid_cx + bx_off, cy1 - 5.0), 2.0, col_gold_hi)
		draw_circle(Vector2(mid_cx + bx_off, cy1 - 5.0), 0.9, col_outline)

	# 5. Đỉnh cột trạm thành cầu: Ke chống vòm vàng & Bệ đỡ Hộp Điện (w = 104px)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx0 - 8.0, cy0 + 4.0),
		Vector2(cx0 + 4.0, cy0 + 4.0),
		Vector2(cx0 + 4.0, cy0 + 20.0)
	]), col_gold_dk)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx1 + 8.0, cy0 + 4.0),
		Vector2(cx1 - 4.0, cy0 + 4.0),
		Vector2(cx1 - 4.0, cy0 + 20.0)
	]), col_gold_dk)
	draw_rect(Rect2(cx0 - 8.0, cy0 - 4.0, cw + 16.0, 9.0), col_gold, true)
	draw_line(Vector2(cx0 - 6.0, cy0 - 2.5), Vector2(cx1 + 6.0, cy0 - 2.5), col_gold_hi, 1.6)
	draw_line(Vector2(cx0 - 6.0, cy0 + 3.5), Vector2(cx1 + 6.0, cy0 + 3.5), col_gold_dk, 1.5)
	draw_rect(Rect2(cx0 - 8.0, cy0 - 4.0, cw + 16.0, 9.0), col_outline, false, 1.6)
	# Đèn cầu trang trí 2 đầu đỉnh trụ giống dãy đèn cầu Rồng phía sau
	for lx in [cx0 - 4.0, cx1 + 4.0]:
		draw_circle(Vector2(lx, cy0 - 7.0), 3.0, Color(1.0, 0.96, 0.65, 0.96))
		draw_circle(Vector2(lx, cy0 - 7.0), 6.0, Color(1.0, 0.72, 0.18, 0.35))

## Vẽ các bậc vòm sắt nhỏ màu vàng lấy ý tưởng từ khung sắt uốn lượn màu vàng của Cầu Rồng
func _draw_golden_arch_platforms() -> void:
	# 1. PracticeWallRight (x = 6510..6546, y = 96..372) tạo khe kẹp 68px để Sam bật tường lên đỉnh
	_draw_golden_dragon_arch_upright(6510.0, 6546.0, 96.0, 372.0)
	# 2. CoverColumn1 (x = 6720..6756, y = 306..372)
	_draw_golden_dragon_arch_bracket(6720.0, 6756.0, 306.0, 372.0)
	# 3. CoverColumn2 (x = 6870..6906, y = 306..372)
	_draw_golden_dragon_arch_bracket(6870.0, 6906.0, 306.0, 372.0)
	# 4. CoverColumn3 (x = 7080..7116, y = 306..372)
	_draw_golden_dragon_arch_bracket(7080.0, 7116.0, 306.0, 372.0)

func _draw_golden_dragon_arch_upright(x0: float, x1: float, y0: float, y1: float) -> void:
	var w := x1 - x0
	var h := y1 - y0

	# Thân cột giàn thép vàng vững chãi
	draw_rect(Rect2(x0 + 4.0, y0 + 8.0, w - 8.0, h - 16.0), Color(0.18, 0.15, 0.08, 0.96), true)
	draw_rect(Rect2(x0 + 2.0, y0 + 6.0, 4.0, h - 12.0), Color(1.0, 0.82, 0.22, 0.98), true)
	draw_rect(Rect2(x1 - 6.0, y0 + 6.0, 4.0, h - 12.0), Color(1.0, 0.82, 0.22, 0.98), true)

	# Nan thép chữ X chịu lực đều đặn từ đỉnh tới chân
	var step := 32.0
	var cy := y0 + 10.0
	var alt := false
	while cy < y1 - 20.0:
		var next_y := minf(cy + step, y1 - 10.0)
		if alt:
			draw_line(Vector2(x0 + 4.0, cy), Vector2(x1 - 4.0, next_y), Color(0.92, 0.72, 0.18, 0.90), 2.2)
		else:
			draw_line(Vector2(x1 - 4.0, cy), Vector2(x0 + 4.0, next_y), Color(0.92, 0.72, 0.18, 0.90), 2.2)
		cy += step
		alt = !alt

	# Đèn led lam chỉ báo bám tường chạy dọc vách trái
	var py := y0 + 16.0
	while py < y1 - 18.0:
		draw_rect(Rect2(x0 - 2.0, py, 4.0, 18.0), Color(0.35, 0.92, 1.0, 0.92), true)
		py += 36.0

	# Đỉnh cột: Mũ đỡ vàng & Đèn pha cảnh báo
	draw_rect(Rect2(x0 - 3.0, y0, w + 6.0, 8.0), Color(1.0, 0.85, 0.28, 0.98), true)
	draw_circle(Vector2(x0 + w * 0.5, y0 - 4.0), 5.0, Color(1.0, 0.95, 0.5, 0.98))
	draw_circle(Vector2(x0 + w * 0.5, y0 - 4.0), 9.0, Color(1.0, 0.65, 0.15, 0.45))

	# Chân đế cột: Đế kẹp thép bám sàn cầu
	draw_rect(Rect2(x0 - 4.0, y1 - 8.0, w + 8.0, 8.0), Color(0.95, 0.78, 0.20, 0.98), true)
	draw_line(Vector2(x0 - 4.0, y1 - 8.0), Vector2(x1 + 4.0, y1 - 8.0), Color(1.0, 0.92, 0.5, 0.95), 1.5)

func _draw_golden_dragon_arch_bracket(x0: float, x1: float, y0: float, y1: float) -> void:
	var w := x1 - x0
	var h := y1 - y0

	var arch_pts := PackedVector2Array([
		Vector2(x0, y1),
		Vector2(x0 + 3.0, y0 + 14.0),
		Vector2(x0 + w * 0.5, y0 + 4.0),
		Vector2(x1 - 3.0, y0 + 14.0),
		Vector2(x1, y1),
		Vector2(x1 - 5.0, y1),
		Vector2(x1 - 7.0, y0 + 18.0),
		Vector2(x0 + w * 0.5, y0 + 10.0),
		Vector2(x0 + 7.0, y0 + 18.0),
		Vector2(x0 + 5.0, y1)
	])
	draw_colored_polygon(arch_pts, Color(1.0, 0.82, 0.22, 0.98))
	draw_rect(Rect2(x0 + 6.0, y0 + 18.0, w - 12.0, h - 22.0), Color(0.18, 0.15, 0.10, 0.90), true)

	draw_line(Vector2(x0 + 7.0, y0 + 22.0), Vector2(x1 - 7.0, y1 - 4.0), Color(0.88, 0.68, 0.16, 0.92), 2.0)
	draw_line(Vector2(x1 - 7.0, y0 + 22.0), Vector2(x0 + 7.0, y1 - 4.0), Color(0.88, 0.68, 0.16, 0.92), 2.0)

	draw_rect(Rect2(x0 - 3.0, y0, w + 6.0, 6.0), Color(1.0, 0.86, 0.25, 0.98), true)
	draw_line(Vector2(x0 - 2.0, y0 + 1.0), Vector2(x1 + 2.0, y0 + 1.0), Color(1.0, 0.98, 0.70, 0.98), 1.5)
	draw_line(Vector2(x0 - 3.0, y0 + 6.0), Vector2(x1 + 3.0, y0 + 6.0), Color(0.35, 0.22, 0.05, 0.95), 1.5)
	draw_circle(Vector2(x0 + 2.0, y0 + 3.0), 1.5, Color(0.35, 0.22, 0.05))
	draw_circle(Vector2(x1 - 2.0, y0 + 3.0), 1.5, Color(0.35, 0.22, 0.05))

	var lamp_pos := Vector2(x0 + w * 0.5, y0 - 3.0)
	draw_circle(lamp_pos, 3.5, Color(1.0, 0.96, 0.60, 0.98))
	draw_circle(lamp_pos, 7.5, Color(1.0, 0.68, 0.15, 0.40))

## Vẽ dầm cầu sập bên dưới đoạn sàn mục (x = 7456..7548, y = 804..830) nơi Sam rơi xuống để bám tường 2 trụ leo lên
func _draw_collapsed_girder_pillar3() -> void:
	var gx0 := 7456.0
	var gx1 := 7548.0
	var gy0 := 804.0
	var gy1 := 830.0
	var gw := gx1 - gx0
	var gh := gy1 - gy0

	# Nền dầm thép sập dưới đáy cống giữa Trụ 3 và Trụ 4 (rộng chuẩn 92px, khớp 1:1 không lệch)
	draw_rect(Rect2(gx0, gy0, gw, gh), Color(0.18, 0.20, 0.28, 0.98), true)
	draw_rect(Rect2(gx0, gy0, gw, 4.0), Color(0.85, 0.72, 0.30, 0.95), true)
	draw_line(Vector2(gx0, gy0 + gh), Vector2(gx1, gy0 + gh), Color(0.08, 0.10, 0.18, 0.98), 2.0)

	# Nan thép chữ X chịu lực
	draw_line(Vector2(gx0 + 8.0, gy0 + 4.0), Vector2(gx0 + gw * 0.5, gy0 + gh - 2.0), Color(0.10, 0.12, 0.18, 0.9), 2.2)
	draw_line(Vector2(gx0 + gw * 0.5, gy0 + gh - 2.0), Vector2(gx1 - 8.0, gy0 + 4.0), Color(0.10, 0.12, 0.18, 0.9), 2.2)
	draw_line(Vector2(gx0 + gw * 0.5, gy0 + 4.0), Vector2(gx0 + 8.0, gy0 + gh - 2.0), Color(0.10, 0.12, 0.18, 0.9), 2.2)
	draw_line(Vector2(gx1 - 8.0, gy0 + gh - 2.0), Vector2(gx0 + gw * 0.5, gy0 + 4.0), Color(0.10, 0.12, 0.18, 0.9), 2.2)

	# Đinh tán bu-lông 2 bên bám vào vách Trụ 3 và Trụ 4
	draw_circle(Vector2(gx0 + 6.0, gy0 + gh * 0.5), 2.8, Color(0.4, 0.85, 1.0, 0.85))
	draw_circle(Vector2(gx1 - 6.0, gy0 + gh * 0.5), 2.8, Color(1.0, 0.65, 0.2, 0.85))

## Vẽ 4 Cột Trụ công nghệ Cầu Rồng to bản rõ nét (w = 116px)
func _draw_tech_river_pillars() -> void:
	if not TEX_PILLAR:
		return

	# 4 Cột trụ công nghệ cao vượt Sông Hàn (độ rộng 116px giúp chi tiết hiển thị sắc nét):
	var pillars := [
		{"x": 6960.0, "w": 116.0, "top": 520.0, "bottom": 844.0, "has_rest_ledge": true}, # Trụ 1 (Thấp nhất)
		{"x": 7150.0, "w": 116.0, "top": 440.0, "bottom": 844.0, "has_rest_ledge": true}, # Trụ 2
		{"x": 7340.0, "w": 116.0, "top": 372.0, "bottom": 844.0, "has_rest_ledge": true}, # Trụ 3
		{"x": 7548.0, "w": 116.0, "top": 372.0, "bottom": 844.0, "has_rest_ledge": false}, # Trụ 4 (Chạm sàn cầu, chân Đầu Rồng)
	]

	for p in pillars:
		var px: float = p["x"]
		var pw: float = p["w"]
		var ptop: float = p["top"]
		var pbot: float = p["bottom"]
		var ph := pbot - ptop

		var cap_h := 38.0
		var base_h := 74.0
		var mid_h := maxf(10.0, ph - cap_h - base_h)

		# 1. Top Clamp (Khung kẹp đầu trụ vàng & 2 đèn pha cảnh báo)
		draw_texture_rect_region(
			TEX_PILLAR,
			Rect2(px, ptop, pw, cap_h),
			Rect2(0.0, 0.0, 485.0, 150.0),
			Color.WHITE
		)

		# 2. Middle Shaft (Thân cột công nghệ, dải mũi tên neon lam chỉ hướng leo lên)
		draw_texture_rect_region(
			TEX_PILLAR,
			Rect2(px, ptop + cap_h, pw, mid_h),
			Rect2(0.0, 150.0, 485.0, 550.0),
			Color.WHITE
		)

		# 3. Base Arch & Water Splash (Vòm chân đế cống nước & Bọt nước văng chân cột)
		draw_texture_rect_region(
			TEX_PILLAR,
			Rect2(px, pbot - base_h, pw, base_h + 6.0),
			Rect2(0.0, 700.0, 485.0, 324.0),
			Color.WHITE
		)

		# 4. Dải ánh sáng neon lam nổi bật ở giữa cột
		var mid_x := px + pw * 0.5
		draw_line(Vector2(mid_x, ptop + 16.0), Vector2(mid_x, pbot - 14.0), Color(0.25, 0.85, 1.0, 0.35), 8.0)
		draw_line(Vector2(mid_x, ptop + 20.0), Vector2(mid_x, pbot - 18.0), Color(0.85, 0.98, 1.0, 0.65), 2.5)

		# 5. Gờ nghỉ an toàn viền vàng trên đỉnh trụ
		if p["has_rest_ledge"]:
			draw_rect(Rect2(px + 4.0, ptop, pw - 8.0, 5.0), Color(1.0, 0.88, 0.28, 0.98), true)
			draw_line(Vector2(px + 4.0, ptop + 5.0), Vector2(px + pw - 4.0, ptop + 5.0), Color(0.24, 0.16, 0.04, 0.90), 1.5)

		# 6. Gợn sóng & bọt nước trắng xanh tiếp xúc mặt sông
		_draw_custom_ellipse(Vector2(mid_x, pbot + 2.0), pw * 0.58, 5.0, Color(0.72, 0.92, 1.0, 0.75))
		_draw_custom_ellipse(Vector2(mid_x, pbot + 4.0), pw * 0.78, 3.5, Color(0.35, 0.70, 0.95, 0.45))

func _draw_custom_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs := 16
	for i in range(segs):
		var ang := float(i) * TAU / float(segs)
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	draw_colored_polygon(pts, col)

## Vẽ bậc đá màu xám đồng nhất với bậc đứng và khớp với nền bờ kè trong hình nền (x0..x1, y0 = 690)
func _draw_embankment_stone_floor(x0: float, x1: float, y0: float, h: float) -> void:
	# Khối đá xám bê tông bờ kè vững chắc
	draw_rect(Rect2(x0, y0, x1 - x0, h), Color(0.44, 0.47, 0.52, 0.98), true)
	draw_rect(Rect2(x0, y0 + h - 6.0, x1 - x0, 6.0), Color(0.22, 0.25, 0.30, 0.98), true)
	# Mép đỉnh bậc đá xám sáng vát cạnh
	draw_rect(Rect2(x0, y0, x1 - x0, 4.0), Color(0.68, 0.72, 0.76, 0.98), true)
	draw_line(Vector2(x0, y0 + 4.5), Vector2(x1, y0 + 4.5), Color(0.28, 0.31, 0.36, 0.92), 1.5)

	# Các rãnh chia khối đá xám tự nhiên
	var block_w := 44.0
	var bx := x0
	var idx := 0
	while bx < x1:
		var bw := minf(block_w, x1 - bx)
		var tone := 0.03 * float((idx % 3) - 1)
		var slab_col := Color(0.48 + tone, 0.51 + tone, 0.56 + tone, 0.96)
		draw_rect(Rect2(bx + 1.5, y0 + 5.0, maxf(2.0, bw - 3.0), h - 11.0), slab_col, true)
		if bx > x0 + 1.0:
			draw_line(Vector2(bx, y0), Vector2(bx, y0 + h), Color(0.24, 0.27, 0.32, 0.95), 2.0)
		bx += block_w
		idx += 1

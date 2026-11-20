@tool
extends Node2D
class_name DanangR08CoastalProps

## Nghệ thuật bối cảnh & props riêng cho Room 8 (36 × 16 ô = 1728 px):
## - Đuôi tàu thép đổ nát giống R06 ở đầu màn (Sam & Neo đứng trên boong rồi nhảy xuống đường đá)
## - Địa hình đường đá ven biển nhiều lớp đá cuội & vách đá tầng dưới
## - Mỏm đá x12 đặt Mảnh Giáp Ngực + Trụ đá x18
## - Xác điện thoại SAMSUNG đời cũ hỏng (nút Home bầu dục đặc trưng, logo SAMSUNG, màn hình nứt, pin rời) rải rác trên đường đá & chất đống

@export var origin_x: float = 2496.0:
	set(value):
		origin_x = value
		queue_redraw()

var _t: float = 0.0

func _ready() -> void:
	queue_redraw()
	if not Engine.is_editor_hint() and OS.has_feature("web"):
		set_process(false)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if int(_t * 10.0) != int((_t - delta) * 10.0):
		queue_redraw()

func _draw() -> void:
	var ox: float = origin_x
	_draw_ruined_ship_stern(ox)
	_draw_coastal_stone_road_and_dike(ox)
	# Trụ đá bám sát bờ bên phải vũng nước (không che ngọn hải đăng ở bên trái)
	_draw_rock_mound(ox + 908.0, 648.0, 52.0, 144.0, false)
	# 3 Đống xác điện thoại SAMSUNG đời cũ với 3 hình dáng khác nhau (không còn rải rác dàn trải)
	_draw_three_samsung_phone_piles(ox)
	# Rào chắn chặn cuối tầng trên buộc người chơi phải xuống thang đi đường dưới sang R09
	_draw_upper_deck_end_barrier(ox)

func _draw_ruined_ship_stern(ox: float) -> void:
	# 1. KHUNG VỎ TÀU CHIẾN HẢI TẶC ĐẮM (Heavy Weathered Armored Shipwreck Hull)
	var hull_dark := Color(0.12, 0.16, 0.23, 0.98)
	var hull_mid := Color(0.20, 0.26, 0.35, 0.98)
	var keel_red := Color(0.38, 0.12, 0.12, 0.98)
	var rust_col := Color(0.40, 0.20, 0.10, 0.70)
	var rivet_col := Color(0.55, 0.65, 0.75, 0.90)

	# A. Khung đa giác thân đuôi tàu (counter-stern) x = ox - 12..ox + 245, y = 352..602 với đường cong naval mềm mại
	var stern_hull := PackedVector2Array([
		Vector2(ox - 12.0, 352.0),
		Vector2(ox + 152.0, 366.0),
		Vector2(ox + 168.0, 410.0),
		Vector2(ox + 182.0, 460.0),
		Vector2(ox + 204.0, 488.0),
		Vector2(ox + 234.0, 502.0),
		Vector2(ox + 242.0, 524.0),
		Vector2(ox + 236.0, 558.0),
		Vector2(ox + 226.0, 584.0),
		Vector2(ox + 222.0, 602.0),
		Vector2(ox - 12.0, 602.0),
	])
	draw_colored_polygon(stern_hull, hull_dark)

	# B. Lườn đáy chống hà đỏ gạch sẫm (Anti-fouling bottom) + rêu tảo biển/hàu bám
	var keel_pts := PackedVector2Array([
		Vector2(ox - 12.0, 536.0),
		Vector2(ox + 232.0, 536.0),
		Vector2(ox + 222.0, 602.0),
		Vector2(ox - 12.0, 602.0),
	])
	draw_colored_polygon(keel_pts, keel_red)
	# Mảng rêu biển & cặn muối ven chân lườn
	for rx in range(int(ox), int(ox + 220.0), 20):
		var r_h := 3.0 + float((rx * 7) % 6)
		draw_rect(Rect2(float(rx), 598.0 - r_h * 0.5, 14.0, r_h), Color(0.16, 0.32, 0.14, 0.75), true)
		draw_circle(Vector2(float(rx) + 4.0, 592.0), 1.5, Color(0.85, 0.88, 0.82, 0.80)) # Vỏ hàu bám

	# C. Các tấm giáp thép boong tàu xếp lớp (Overlapping Armored Hull Plating) với đường hàn nổi & đinh tán đôi
	var plate_ys := [400.0, 448.0, 498.0, 536.0, 570.0]
	for py in plate_ys:
		var x_end := ox + 170.0 if py < 480.0 else (ox + 240.0 if py < 520.0 else ox + 224.0)
		# Rãnh khe giáp
		draw_line(Vector2(ox - 12.0, py), Vector2(x_end, py), Color(0.06, 0.08, 0.12, 0.95), 2.2)
		draw_line(Vector2(ox - 12.0, py - 1.2), Vector2(x_end, py - 1.2), Color(0.48, 0.60, 0.75, 0.65), 1.0)
		# Hàng đinh tán dọc mối ghép
		var step := 24.0
		var riv_x := ox + 8.0
		while riv_x < x_end - 6.0:
			draw_circle(Vector2(riv_x, py - 4.5), 1.5, rivet_col)
			draw_circle(Vector2(riv_x, py - 4.5), 0.7, Color(0.08, 0.10, 0.14))
			riv_x += step

	# D. Mối nối dọc thân & vệt rỉ sét kim loại chảy loang
	for sx_v in [42.0, 94.0, 148.0, 202.0]:
		var sx: float = float(sx_v)
		var top_y := 480.0 if sx > 160.0 else 366.0
		draw_line(Vector2(ox + sx, top_y), Vector2(ox + sx, 598.0), Color(0.07, 0.09, 0.14, 0.95), 2.0)
		draw_line(Vector2(ox + sx + 1.2, top_y), Vector2(ox + sx + 1.2, 598.0), Color(0.35, 0.45, 0.58, 0.60), 1.0)
		# Vệt rỉ sét chảy dài
		draw_rect(Rect2(ox + sx + 2.0, top_y + 18.0, 7.0, 45.0), rust_col, true)

	# E. Đường gờ viền góc mạn tàu nổi khối 3D mềm mại
	draw_polyline(PackedVector2Array([
		Vector2(ox - 12.0, 352.0),
		Vector2(ox + 152.0, 366.0),
		Vector2(ox + 168.0, 410.0),
		Vector2(ox + 182.0, 460.0),
		Vector2(ox + 204.0, 488.0),
		Vector2(ox + 234.0, 502.0),
		Vector2(ox + 242.0, 524.0),
		Vector2(ox + 236.0, 558.0),
		Vector2(ox + 226.0, 584.0),
		Vector2(ox + 222.0, 602.0),
	]), Color(0.60, 0.72, 0.86, 0.95), 2.2)

	# 2. KHỐI KHOANG CHỈ HUY / CABIN ĐUÔI TÀU (Armored Command Deckhouse) bo góc mềm mại
	var cab_x := ox + 6.0
	var cab_y := 384.0
	var cab_w := 114.0
	var cab_h := 96.0
	var cab_pts := PackedVector2Array([
		Vector2(cab_x + 8.0, cab_y), Vector2(cab_x + cab_w - 8.0, cab_y),
		Vector2(cab_x + cab_w, cab_y + 8.0), Vector2(cab_x + cab_w, cab_y + cab_h),
		Vector2(cab_x, cab_y + cab_h), Vector2(cab_x, cab_y + 8.0)
	])
	draw_colored_polygon(cab_pts, hull_mid)
	draw_polyline(cab_pts + PackedVector2Array([cab_pts[0]]), Color(0.50, 0.62, 0.76, 0.90), 2.0)
	# Cửa sập kín nước (Watertight hatch) với các góc vát nhẹ
	var hatch_pts := PackedVector2Array([
		Vector2(ox + 19.0, 412.0), Vector2(ox + 45.0, 412.0),
		Vector2(ox + 48.0, 415.0), Vector2(ox + 48.0, 473.0),
		Vector2(ox + 45.0, 476.0), Vector2(ox + 19.0, 476.0),
		Vector2(ox + 16.0, 473.0), Vector2(ox + 16.0, 415.0)
	])
	draw_colored_polygon(hatch_pts, Color(0.14, 0.18, 0.25))
	draw_polyline(hatch_pts + PackedVector2Array([hatch_pts[0]]), Color(0.85, 0.70, 0.25), 1.8)
	draw_circle(Vector2(ox + 32.0, 444.0), 6.0, Color(0.75, 0.60, 0.20))
	draw_circle(Vector2(ox + 32.0, 444.0), 2.2, Color(0.12, 0.14, 0.18))

	# 3. CỬA SỔ TRÒN BỌC THÉP / ĐỒNG (Heavy Cast-Bronze Portholes)
	for px_v in [42.0, 96.0, 154.0]:
		var px: float = float(px_v)
		var py := 518.0
		# Vành đồng đúc ngoài dày
		draw_circle(Vector2(ox + px, py), 12.0, Color(0.68, 0.52, 0.22, 0.98))
		draw_circle(Vector2(ox + px, py), 9.0, Color(0.04, 0.06, 0.10, 0.98))
		# Kính cường lực phản chiếu sắc xanh biển & vệt sáng xiên
		draw_circle(Vector2(ox + px - 1.5, py - 1.5), 6.0, Color(0.20, 0.65, 0.85, 0.65))
		draw_line(Vector2(ox + px - 4.5, py - 4.5), Vector2(ox + px + 4.5, py + 4.5), Color(0.92, 0.98, 1.0, 0.75), 1.5)
		# 6 Đinh ốc bắt vành kính
		for bi in range(6):
			var bang := float(bi) * (TAU / 6.0)
			draw_circle(Vector2(ox + px + cos(bang) * 10.5, py + sin(bang) * 10.5), 1.2, Color(0.18, 0.14, 0.08))

	# 4. MẶT SÀN BOONG TRÊN TÀU (Weathered Upper Steel Deck at y = 480)
	draw_rect(Rect2(ox - 8.0, 480.0, 248.0, 18.0), Color(0.18, 0.24, 0.32), true)
	# Dải sơn cảnh báo vàng đen công nghiệp
	for i in range(16):
		var hx: float = float(i) * 16.0
		var col: Color = Color(0.92, 0.75, 0.18, 0.95) if (i % 2 == 0) else Color(0.10, 0.12, 0.16, 0.95)
		draw_rect(Rect2(ox - 8.0 + hx, 480.0, 12.0, 6.0), col, true)
	draw_line(Vector2(ox - 8.0, 486.0), Vector2(ox + 240.0, 486.0), Color(0.08, 0.10, 0.14), 1.5)

	# Lan can thép boong trên với các cọc chịu lực
	draw_line(Vector2(ox - 6.0, 448.0), Vector2(ox + 224.0, 452.0), Color(0.60, 0.70, 0.82), 2.5)
	draw_line(Vector2(ox - 6.0, 464.0), Vector2(ox + 224.0, 468.0), Color(0.42, 0.50, 0.60), 1.5)
	for rx_v in [16.0, 66.0, 116.0, 168.0, 218.0]:
		var rx: float = float(rx_v)
		draw_line(Vector2(ox + rx, 448.0), Vector2(ox + rx, 480.0), Color(0.55, 0.65, 0.78), 2.2)

	# 5. CỘT BUỒM / ĂNG-TEN TÀU HẢI TẶC VỚI CỜ SỌ ĐẦU LÂU PHẤP PHỚI
	# Thân cột thép nghiêng
	draw_line(Vector2(ox + 34.0, 384.0), Vector2(ox + 24.0, 260.0), Color(0.48, 0.56, 0.68), 4.5)
	draw_line(Vector2(ox + 24.0, 260.0), Vector2(ox + 18.0, 210.0), Color(0.38, 0.46, 0.58), 3.0)
	# Thanh xà ngang cột buồm (Yardarm)
	draw_line(Vector2(ox - 14.0, 270.0), Vector2(ox + 62.0, 274.0), Color(0.55, 0.64, 0.76), 3.0)
	# Dây chằng cáp thép cố định cột
	draw_line(Vector2(ox + 24.0, 260.0), Vector2(ox + 104.0, 384.0), Color(0.35, 0.42, 0.50, 0.70), 1.5)
	draw_line(Vector2(ox + 24.0, 260.0), Vector2(ox - 4.0, 384.0), Color(0.35, 0.42, 0.50, 0.70), 1.5)

	# Đèn báo hàng hải đỏ nhấp nháy trên đỉnh cột
	var beacon_alpha := 0.4 + 0.6 * absf(sin(_t * 3.5))
	draw_circle(Vector2(ox + 18.0, 208.0), 4.2, Color(1.0, 0.22, 0.22, beacon_alpha))
	draw_circle(Vector2(ox + 18.0, 208.0), 11.0, Color(1.0, 0.22, 0.22, beacon_alpha * 0.35))

	# Cờ Hải Tặc rách tơi tả phấp phới gió biển (Weathered Tattered Pirate Flag)
	var f_sway := sin(_t * 3.2) * 6.0
	var flag_pts := PackedVector2Array([
		Vector2(ox + 24.0, 220.0),
		Vector2(ox + 82.0 + f_sway, 226.0),
		Vector2(ox + 72.0 + f_sway * 1.1, 246.0),
		Vector2(ox + 88.0 + f_sway * 0.9, 258.0),
		Vector2(ox + 66.0 + f_sway * 0.7, 264.0),
		Vector2(ox + 24.0, 258.0),
	])
	draw_colored_polygon(flag_pts, Color(0.10, 0.08, 0.12, 0.96))
	draw_polyline(flag_pts, Color(0.75, 0.18, 0.18, 0.85), 1.5)
	# Biểu tượng Sọ đầu lâu & 2 thanh kiếm chéo trên cờ
	var sk_c := Vector2(ox + 50.0 + f_sway * 0.5, 242.0)
	draw_circle(sk_c, 5.5, Color(0.92, 0.90, 0.84, 0.95))
	draw_circle(sk_c + Vector2(-1.8, -0.8), 1.4, Color(0.10, 0.08, 0.10))
	draw_circle(sk_c + Vector2(1.8, -0.8), 1.4, Color(0.10, 0.08, 0.10))
	draw_line(sk_c + Vector2(-6.0, 4.5), sk_c + Vector2(6.0, -4.5), Color(0.90, 0.88, 0.82), 1.6)
	draw_line(sk_c + Vector2(-6.0, -4.5), sk_c + Vector2(6.0, 4.5), Color(0.90, 0.88, 0.82), 1.6)

	# 6. BẬC THANG THÉP CÔNG NGHIỆP XUỐNG ĐƯỜNG ĐÁ (x = ox + 228..276, y = 544..600)
	draw_rect(Rect2(ox + 228.0, 544.0, 48.0, 56.0), Color(0.14, 0.18, 0.24), true)
	draw_rect(Rect2(ox + 228.0, 544.0, 48.0, 8.0), Color(0.85, 0.68, 0.18), true)
	draw_rect(Rect2(ox + 228.0, 544.0, 48.0, 56.0), Color(0.45, 0.55, 0.68), false, 1.8)
	draw_line(Vector2(ox + 228.0, 572.0), Vector2(ox + 276.0, 572.0), Color(0.55, 0.65, 0.78), 2.0)
	# Tay vịn lan can bậc thang
	draw_line(Vector2(ox + 228.0, 536.0), Vector2(ox + 276.0, 590.0), Color(0.70, 0.78, 0.88), 2.4)


func py_v(_x: float) -> float:
	return 518.0

func _draw_coastal_stone_road_and_dike(ox: float) -> void:
	# Nền đường đá ven biển tự nhiên sát khít mép dưới màn hình (y = 600..672):
	# 1) StoneRoadLeft (0..672, y = 600..672)
	_draw_rocky_strata_band(ox, 672.0, 600.0, 672.0, false)
	# Vách bậc đá hai bên vũng nước (y = 600..672)
	draw_rect(Rect2(ox + 660.0, 600.0, 14.0, 72.0), Color(0.14, 0.17, 0.22, 0.98), true)
	draw_rect(Rect2(ox + 958.0, 600.0, 14.0, 72.0), Color(0.14, 0.17, 0.22, 0.98), true)
	# 2) ShallowPuddleBed (672..960, y = 648..672) - đáy đá ngập nước
	_draw_rocky_strata_band(ox + 672.0, 288.0, 648.0, 672.0, true)
	# 3) StoneRoadRight (960..1344, y = 600..672)
	_draw_rocky_strata_band(ox + 960.0, 384.0, 600.0, 672.0, false)
	# 4) Kè bê tông & đá hộc Trạm Đê (1344..1728, y = 552..672)
	draw_rect(Rect2(ox + 1344.0, 552.0, 384.0, 120.0), Color(0.15, 0.18, 0.23, 0.98), true)
	for i in range(8):
		var bx: float = ox + 1344.0 + float(i) * 48.0
		draw_rect(Rect2(bx + 2.0, 554.0, 44.0, 26.0), Color(0.28, 0.34, 0.42, 0.92), true)
		draw_line(Vector2(bx + 2.0, 553.0), Vector2(bx + 46.0, 553.0), Color(0.55, 0.72, 0.85, 0.85), 2.0)
		draw_rect(Rect2(bx + 4.0, 586.0, 40.0, 36.0), Color(0.20, 0.25, 0.32, 0.90), true)
		draw_rect(Rect2(bx + 4.0, 628.0, 40.0, 38.0), Color(0.14, 0.18, 0.24, 0.92), true)
		draw_line(Vector2(bx, 552.0), Vector2(bx, 670.0), Color(0.08, 0.10, 0.14, 0.9), 2.0)
	# Vát đá nối lên mặt Trạm Đê
	draw_colored_polygon(PackedVector2Array([
		Vector2(ox + 1318.0, 600.0), Vector2(ox + 1344.0, 552.0), Vector2(ox + 1344.0, 600.0),
	]), Color(0.24, 0.28, 0.35))
	draw_line(Vector2(ox + 1318.0, 600.0), Vector2(ox + 1344.0, 552.0), Color(0.52, 0.66, 0.78), 2.0)

	# Cọc gỗ/đá chắn sóng dọc mép đường đá ven biển
	for px_v in [292.0, 468.0, 1020.0, 1218.0]:
		var px: float = ox + float(px_v)
		draw_rect(Rect2(px - 4.0, 574.0, 8.0, 26.0), Color(0.26, 0.30, 0.36), true)
		draw_rect(Rect2(px - 4.0, 578.0, 8.0, 5.0), Color(0.88, 0.68, 0.18), true)

func _draw_rocky_strata_band(x_start: float, width: float, y_top: float, y_bot: float, wet: bool) -> void:
	var h: float = maxf(16.0, y_bot - y_top)
	# Lớp đá nền dày đặc xuống sát mép dưới khung hình
	draw_rect(Rect2(x_start, y_top, width, h), Color(0.11, 0.13, 0.17, 0.98) if not wet else Color(0.08, 0.12, 0.17, 0.98), true)
	if h > 36.0:
		# Hàng đá hộc tầng dưới (y_top + 24 .. y_bot)
		var sub_x: float = x_start
		var sub_idx: int = 0
		while sub_x < x_start + width:
			var sw: float = clampf(38.0 + fmod(float(sub_idx * 23 + 11), 24.0), 28.0, x_start + width - sub_x)
			var sc: Color = Color(0.16, 0.19, 0.24, 0.95) if (sub_idx % 2 == 0) else Color(0.13, 0.16, 0.21, 0.95)
			draw_rect(Rect2(sub_x + 2.0, y_top + 22.0, maxf(4.0, sw - 4.0), h - 26.0), sc, true)
			draw_line(Vector2(sub_x, y_top + 20.0), Vector2(sub_x, y_bot - 2.0), Color(0.06, 0.08, 0.11, 0.9), 2.0)
			sub_x += sw
			sub_idx += 1
	draw_line(Vector2(x_start, y_bot - 1.5), Vector2(x_start + width, y_bot - 1.5), Color(0.05, 0.07, 0.10, 0.92), 2.5)

	# Lớp đá lát mặt đường bờ biển gồ ghề tự nhiên dọc mặt trên
	var cursor_x: float = x_start
	var idx: int = 0
	while cursor_x < x_start + width:
		var stone_w: float = clampf(26.0 + fmod(float(idx * 17 + 7), 22.0), 22.0, x_start + width - cursor_x)
		var stone_h: float = minf(h - 5.0, 13.0 + fmod(float(idx * 13), 6.0))
		var col_stone: Color = Color(0.26, 0.29, 0.35) if (idx % 3 == 0) else (Color(0.21, 0.24, 0.29) if (idx % 3 == 1) else Color(0.30, 0.33, 0.38))
		if wet:
			col_stone = col_stone.lerp(Color(0.12, 0.24, 0.34), 0.45)
		var pts := PackedVector2Array([
			Vector2(cursor_x + 1.0, y_top),
			Vector2(cursor_x + stone_w - 1.0, y_top),
			Vector2(cursor_x + stone_w - 2.0, y_top + stone_h),
			Vector2(cursor_x + stone_w * 0.5, y_top + stone_h + 2.0),
			Vector2(cursor_x + 2.0, y_top + stone_h - 1.0),
		])
		draw_colored_polygon(pts, col_stone)
		draw_line(Vector2(cursor_x + 2.0, y_top + 1.0), Vector2(cursor_x + stone_w - 2.0, y_top + 1.0), Color(0.46, 0.54, 0.64, 0.72), 1.6)
		# Vết nứt giữa các phiến đá & rêu ẩm ven biển
		draw_line(Vector2(cursor_x, y_top), Vector2(cursor_x + 2.0, y_top + stone_h + 2.0), Color(0.06, 0.08, 0.11, 0.9), 1.5)
		if wet or idx % 5 == 2:
			draw_line(Vector2(cursor_x + 4.0, y_top + 2.0), Vector2(cursor_x + 14.0, y_top + 2.0), Color(0.18, 0.38, 0.32, 0.65), 2.0)
		cursor_x += stone_w
		idx += 1

func _draw_rock_mound(x_left: float, y_base: float, width: float, height: float, is_armor_rock: bool) -> void:
	# Mỏm đá ven biển gồ ghề (x12 đặt Mảnh Giáp Ngực & trụ đá x18)
	var y_top: float = y_base - height
	var mound := PackedVector2Array([
		Vector2(x_left - 8.0, y_base),
		Vector2(x_left + 4.0, y_top + 12.0),
		Vector2(x_left + 16.0, y_top),
		Vector2(x_left + width - 16.0, y_top),
		Vector2(x_left + width - 3.0, y_top + 14.0),
		Vector2(x_left + width + 8.0, y_base),
	])
	draw_colored_polygon(mound, Color(0.17, 0.20, 0.25, 0.98))
	draw_colored_polygon(PackedVector2Array([
		Vector2(x_left + 16.0, y_top),
		Vector2(x_left + width - 16.0, y_top),
		Vector2(x_left + width * 0.78, y_top + height * 0.45),
		Vector2(x_left + width * 0.22, y_top + height * 0.40),
	]), Color(0.25, 0.29, 0.35, 0.95))
	draw_polyline(PackedVector2Array([mound[0], mound[1], mound[2], mound[3], mound[4], mound[5]]), Color(0.45, 0.54, 0.64, 0.85), 2.0)
	# Vết nứt đá
	draw_line(Vector2(x_left + width * 0.35, y_top + 6.0), Vector2(x_left + width * 0.42, y_base - 8.0), Color(0.08, 0.10, 0.14, 0.85), 1.8)
	draw_line(Vector2(x_left + width * 0.65, y_top + 14.0), Vector2(x_left + width * 0.58, y_base - 6.0), Color(0.08, 0.10, 0.14, 0.85), 1.6)
	if is_armor_rock:
		# Bệ đá phẳng hơi hắt sáng xanh-vàng nơi đặt Mảnh Giáp Ngực ở x12
		var cx: float = x_left + width * 0.5
		draw_rect(Rect2(cx - 28.0, y_top - 4.0, 56.0, 6.0), Color(0.32, 0.38, 0.46), true)
		draw_line(Vector2(cx - 26.0, y_top - 4.0), Vector2(cx + 26.0, y_top - 4.0), Color(0.95, 0.82, 0.36, 0.9), 2.0)

func _draw_three_samsung_phone_piles(ox: float) -> void:
	var pebble_blue := Color(0.16, 0.24, 0.38)
	var charcoal_dk := Color(0.14, 0.16, 0.22)
	var pearl_silver := Color(0.58, 0.62, 0.68)
	var copper_gold := Color(0.52, 0.40, 0.22)

	# --- ĐỐNG 1 (ox + 300..404): Hình nêm dốc tam giác thoải từ trái lên phải ---
	# Nền đá mạt và rác điện tử hữu cơ
	_draw_ewaste_mound_base(PackedVector2Array([
		Vector2(ox + 290.0, 600.0),
		Vector2(ox + 320.0, 578.0),
		Vector2(ox + 362.0, 558.0),
		Vector2(ox + 396.0, 552.0),
		Vector2(ox + 412.0, 600.0),
	]))
	# Mảnh bo mạch vỡ & pin rơi rải rác
	_draw_circuit_scrap(Vector2(ox + 312.0, 592.0), Vector2(16.0, 8.0), 0.35)
	_draw_loose_battery(Vector2(ox + 332.0, 595.0), 0.42, 0.65)
	_draw_circuit_scrap(Vector2(ox + 372.0, 584.0), Vector2(14.0, 7.0), -0.25)
	_draw_loose_battery(Vector2(ox + 402.0, 596.0), -0.65, 0.60)

	for entry1 in [
		{"p": Vector2(314.0, 590.0), "a": 1.15, "s": 0.64, "c": charcoal_dk, "v": 1},
		{"p": Vector2(338.0, 586.0), "a": 0.72, "s": 0.68, "c": pebble_blue, "v": 0},
		{"p": Vector2(364.0, 588.0), "a": -1.10, "s": 0.66, "c": pearl_silver, "v": 2},
		{"p": Vector2(388.0, 589.0), "a": 0.95, "s": 0.68, "c": charcoal_dk, "v": 0},
		{"p": Vector2(334.0, 574.0), "a": 1.25, "s": 0.64, "c": pearl_silver, "v": 1},
		{"p": Vector2(358.0, 571.0), "a": -0.58, "s": 0.68, "c": pebble_blue, "v": 2},
		{"p": Vector2(384.0, 572.0), "a": 0.44, "s": 0.66, "c": charcoal_dk, "v": 1},
		{"p": Vector2(366.0, 560.0), "a": 1.08, "s": 0.62, "c": pebble_blue, "v": 0},
		{"p": Vector2(388.0, 557.0), "a": -0.35, "s": 0.64, "c": pearl_silver, "v": 1},
	]:
		_draw_old_samsung_phone(Vector2(ox + float(entry1["p"].x), float(entry1["p"].y)), float(entry1["a"]), float(entry1["s"]), entry1["c"], int(entry1["v"]))
	# Dây cáp sạc USB đứt vắt ngang đống 1
	draw_polyline(PackedVector2Array([
		Vector2(ox + 298.0, 598.0), Vector2(ox + 332.0, 582.0),
		Vector2(ox + 360.0, 576.0), Vector2(ox + 386.0, 564.0)
	]), Color(0.25, 0.30, 0.38, 0.95), 2.0)

	# --- ĐỐNG 2 (ox + 500..652): Gò vòm rộng CŨ NÁT NHẤT (nơi đặt Mảnh Giáp Ngực ở x12) ---
	_draw_ewaste_mound_base(PackedVector2Array([
		Vector2(ox + 492.0, 600.0),
		Vector2(ox + 506.0, 572.0),
		Vector2(ox + 532.0, 548.0),
		Vector2(ox + 566.0, 540.0),
		Vector2(ox + 604.0, 542.0),
		Vector2(ox + 638.0, 564.0),
		Vector2(ox + 656.0, 600.0),
	]))
	# Rải rác bo mạch, dây cáp cầu vồng & pin Samsung rỉ
	_draw_circuit_scrap(Vector2(ox + 514.0, 588.0), Vector2(18.0, 9.0), 0.45)
	_draw_loose_battery(Vector2(ox + 536.0, 596.0), -0.32, 0.70)
	_draw_circuit_scrap(Vector2(ox + 580.0, 586.0), Vector2(22.0, 8.0), -0.15)
	_draw_loose_battery(Vector2(ox + 624.0, 594.0), 0.78, 0.68)
	_draw_circuit_scrap(Vector2(ox + 642.0, 590.0), Vector2(15.0, 7.0), 0.85)

	for entry2 in [
		{"p": Vector2(516.0, 590.0), "a": -0.95, "s": 0.68, "c": copper_gold, "v": 2},
		{"p": Vector2(540.0, 590.0), "a": 1.32, "s": 0.66, "c": charcoal_dk, "v": 1},
		{"p": Vector2(566.0, 590.0), "a": -0.40, "s": 0.70, "c": pebble_blue, "v": 0},
		{"p": Vector2(592.0, 590.0), "a": 0.88, "s": 0.66, "c": pearl_silver, "v": 2},
		{"p": Vector2(616.0, 590.0), "a": -1.25, "s": 0.68, "c": copper_gold, "v": 1},
		{"p": Vector2(638.0, 591.0), "a": 0.64, "s": 0.64, "c": charcoal_dk, "v": 0},
		{"p": Vector2(526.0, 573.0), "a": 0.52, "s": 0.66, "c": pebble_blue, "v": 1},
		{"p": Vector2(552.0, 573.0), "a": -0.78, "s": 0.70, "c": copper_gold, "v": 2},
		{"p": Vector2(578.0, 573.0), "a": 1.42, "s": 0.68, "c": pearl_silver, "v": 0},
		{"p": Vector2(604.0, 573.0), "a": -0.32, "s": 0.68, "c": charcoal_dk, "v": 2},
		{"p": Vector2(626.0, 575.0), "a": 0.96, "s": 0.64, "c": pebble_blue, "v": 1},
		{"p": Vector2(540.0, 556.0), "a": -0.48, "s": 0.64, "c": pearl_silver, "v": 2},
		{"p": Vector2(564.0, 554.0), "a": 0.25, "s": 0.68, "c": charcoal_dk, "v": 0},
		{"p": Vector2(588.0, 554.0), "a": -0.22, "s": 0.66, "c": pebble_blue, "v": 2},
		{"p": Vector2(610.0, 557.0), "a": 0.65, "s": 0.64, "c": copper_gold, "v": 1},
		{"p": Vector2(558.0, 543.0), "a": 1.18, "s": 0.60, "c": copper_gold, "v": 1},
		{"p": Vector2(594.0, 543.0), "a": -1.12, "s": 0.60, "c": pebble_blue, "v": 0},
	]:
		_draw_old_samsung_phone(Vector2(ox + float(entry2["p"].x), float(entry2["p"].y)), float(entry2["a"]), float(entry2["s"]), entry2["c"], int(entry2["v"]))

	# Dây đồng rỉ và cáp bẹ bung ra từ lòng đống
	draw_line(Vector2(ox + 516.0, 572.0), Vector2(ox + 546.0, 546.0), Color(0.85, 0.48, 0.22, 0.95), 1.8)
	draw_line(Vector2(ox + 598.0, 544.0), Vector2(ox + 636.0, 574.0), Color(0.85, 0.48, 0.22, 0.95), 1.8)

	# --- ĐỐNG 3 (ox + 1200..1312): Đống tháp 2 chóp nhọn lệch góc cạnh trước Trạm Đê ---
	_draw_ewaste_mound_base(PackedVector2Array([
		Vector2(ox + 1192.0, 600.0),
		Vector2(ox + 1212.0, 572.0),
		Vector2(ox + 1228.0, 558.0),
		Vector2(ox + 1246.0, 570.0),
		Vector2(ox + 1276.0, 530.0),
		Vector2(ox + 1298.0, 554.0),
		Vector2(ox + 1316.0, 600.0),
	]))
	_draw_circuit_scrap(Vector2(ox + 1208.0, 592.0), Vector2(14.0, 7.0), -0.30)
	_draw_loose_battery(Vector2(ox + 1238.0, 595.0), 0.55, 0.65)
	_draw_circuit_scrap(Vector2(ox + 1270.0, 586.0), Vector2(18.0, 8.0), 0.20)
	_draw_loose_battery(Vector2(ox + 1308.0, 596.0), -0.72, 0.60)

	for entry3 in [
		{"p": Vector2(1212.0, 589.0), "a": -0.70, "s": 0.66, "c": pebble_blue, "v": 0},
		{"p": Vector2(1236.0, 590.0), "a": 1.48, "s": 0.64, "c": charcoal_dk, "v": 2},
		{"p": Vector2(1262.0, 589.0), "a": -0.25, "s": 0.68, "c": pearl_silver, "v": 1},
		{"p": Vector2(1288.0, 589.0), "a": 0.38, "s": 0.70, "c": pebble_blue, "v": 0},
		{"p": Vector2(1302.0, 590.0), "a": -1.15, "s": 0.60, "c": charcoal_dk, "v": 2},
		{"p": Vector2(1226.0, 571.0), "a": 0.28, "s": 0.64, "c": pearl_silver, "v": 1},
		{"p": Vector2(1254.0, 573.0), "a": -0.82, "s": 0.64, "c": copper_gold, "v": 2},
		{"p": Vector2(1278.0, 569.0), "a": 0.16, "s": 0.70, "c": charcoal_dk, "v": 0},
		{"p": Vector2(1296.0, 571.0), "a": -0.42, "s": 0.64, "c": pebble_blue, "v": 1},
		{"p": Vector2(1274.0, 548.0), "a": -0.18, "s": 0.66, "c": pearl_silver, "v": 2},
		{"p": Vector2(1288.0, 552.0), "a": 0.45, "s": 0.62, "c": charcoal_dk, "v": 1},
		{"p": Vector2(1276.0, 536.0), "a": 0.24, "s": 0.58, "c": pebble_blue, "v": 0},
	]:
		_draw_old_samsung_phone(Vector2(ox + float(entry3["p"].x), float(entry3["p"].y)), float(entry3["a"]), float(entry3["s"]), entry3["c"], int(entry3["v"]))

## Vẽ khối nền rác điện tử hữu cơ (E-waste Rubble Mound) với góc lượn tự nhiên
func _draw_ewaste_mound_base(pts: PackedVector2Array) -> void:
	# Khối nền đất đá + tro bụi linh kiện sẫm màu với đường viền bo cong mượt mà tự nhiên
	var smooth_pts := PackedVector2Array()
	if pts.size() >= 3:
		var n := pts.size()
		for i in range(n):
			var p0 := pts[posmod(i - 1, n)]
			var p1 := pts[i]
			var p2 := pts[posmod(i + 1, n)]
			smooth_pts.append(p1.lerp(p0, 0.28))
			smooth_pts.append(p1.lerp((p0 + p2) * 0.5, 0.10))
			smooth_pts.append(p1.lerp(p2, 0.28))
	else:
		smooth_pts = pts

	draw_colored_polygon(smooth_pts, Color(0.10, 0.12, 0.16, 0.98))
	draw_polyline(smooth_pts + PackedVector2Array([smooth_pts[0]]), Color(0.35, 0.42, 0.52, 0.65), 1.4)
	# Mảng sỏi vụn & chip bán dẫn li ti
	for i in range(pts.size() - 1):
		var p_mid := (pts[i] + pts[i + 1]) * 0.5
		draw_circle(p_mid + Vector2(2.0, -3.0), 1.8, Color(0.48, 0.55, 0.65, 0.7))
		draw_circle(p_mid + Vector2(-3.0, -2.0), 1.4, Color(0.25, 0.55, 0.35, 0.7)) # Mảnh bo xanh

## Vẽ mảnh bo mạch điện tử vụn nát (Circuit Board Scrap)
func _draw_circuit_scrap(pos: Vector2, sz: Vector2, angle: float) -> void:
	draw_set_transform(pos, angle, Vector2.ONE)
	# Phiến PCB xanh lục công nghiệp
	draw_rect(Rect2(-sz.x * 0.5, -sz.y * 0.5, sz.x, sz.y), Color(0.08, 0.32, 0.18, 0.95), true)
	draw_rect(Rect2(-sz.x * 0.5, -sz.y * 0.5, sz.x, sz.y), Color(0.20, 0.60, 0.35, 0.85), false, 1.0)
	# Đường mạch đồng vàng kim (Copper traces)
	draw_line(Vector2(-sz.x * 0.4, 0.0), Vector2(sz.x * 0.4, 0.0), Color(0.92, 0.78, 0.25, 0.90), 1.0)
	draw_circle(Vector2(-sz.x * 0.2, 0.0), 1.2, Color(0.95, 0.85, 0.30))
	draw_circle(Vector2(sz.x * 0.2, 0.0), 1.2, Color(0.95, 0.85, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Vẽ viên pin rời Samsung kinh điển (Classic Removable Lithium-Ion Battery)
func _draw_loose_battery(pos: Vector2, angle: float, scl: float) -> void:
	draw_set_transform(pos, angle, Vector2(scl, scl))
	var bw := 11.0
	var bh := 16.0
	# Thân pin bọc màng đen mờ
	draw_rect(Rect2(-bw * 0.5, -bh * 0.5, bw, bh), Color(0.12, 0.14, 0.18, 0.98), true)
	draw_rect(Rect2(-bw * 0.5, -bh * 0.5, bw, bh), Color(0.40, 0.45, 0.52, 0.90), false, 1.0)
	# Nhãn trắng bạc mặt trước
	draw_rect(Rect2(-bw * 0.5 + 1.2, -bh * 0.5 + 3.0, bw - 2.4, bh - 5.0), Color(0.78, 0.82, 0.88, 0.95), true)
	# 3 Chấu đồng tiếp xúc vàng óng ở góc đỉnh (+, -, T)
	draw_rect(Rect2(-bw * 0.5 + 1.5, -bh * 0.5, 2.0, 1.5), Color(0.95, 0.82, 0.25), true)
	draw_rect(Rect2(-bw * 0.5 + 4.5, -bh * 0.5, 2.0, 1.5), Color(0.95, 0.82, 0.25), true)
	draw_rect(Rect2(-bw * 0.5 + 7.5, -bh * 0.5, 2.0, 1.5), Color(0.95, 0.82, 0.25), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Vẽ chi tiết 1 chiếc điện thoại SAMSUNG đời cũ chân thực (Galaxy S3/S4/S5/Note Pebble Design)
func _draw_old_samsung_phone(center: Vector2, angle: float, scl: float, body_col: Color, damage_variant: int) -> void:
	draw_set_transform(center, angle, Vector2(scl, scl))

	var hw: float = 9.5
	var hh: float = 16.0

	# 1. Thân máy hình sỏi cuội bo tròn đặc trưng (Pebble body shape với các góc cong mềm mại)
	var body_pts := PackedVector2Array([
		Vector2(-hw + 3.4, -hh), Vector2(hw - 3.4, -hh),
		Vector2(hw - 0.9, -hh + 1.8), Vector2(hw, -hh + 4.2),
		Vector2(hw, hh - 4.2), Vector2(hw - 0.9, hh - 1.8),
		Vector2(hw - 3.4, hh), Vector2(-hw + 3.4, hh),
		Vector2(-hw + 0.9, hh - 1.8), Vector2(-hw, hh - 4.2),
		Vector2(-hw, -hh + 4.2), Vector2(-hw + 0.9, -hh + 1.8),
	])
	draw_colored_polygon(body_pts, body_col)

	# 2. Khung viền kim loại Benzen mạ Crom sáng bóng (Chrome Bezel Ring) bo tròn
	draw_polyline(body_pts + PackedVector2Array([body_pts[0]]), Color(0.82, 0.88, 0.95, 0.85), 1.2)
	draw_line(Vector2(-hw + 3.4, -hh + 0.8), Vector2(hw - 3.4, -hh + 0.8), Color(1.0, 1.0, 1.0, 0.80), 0.9) # Vệt chói crom

	# 3. Màn hình kính Gorilla Glass 16:9 với viền bezel trên dưới dày
	var screen_rect := Rect2(-hw + 1.8, -hh + 4.2, (hw - 1.8) * 2.0, (hh - 4.6) * 2.0)
	draw_rect(screen_rect, Color(0.04, 0.05, 0.08, 0.98), true)
	# Vệt bóng gương phản chiếu trên mặt kính
	draw_line(Vector2(-hw + 2.5, -hh + 5.0), Vector2(hw - 2.5, hh - 5.0), Color(1.0, 1.0, 1.0, 0.10), 2.2)

	if damage_variant == 0:
		# Màn AMOLED vỡ mạng nhện + vệt loang ngọc bích hỏng
		var glow_a: float = 0.35 + 0.25 * sin(_t * 7.0)
		draw_rect(Rect2(-3.0, -7.0, 2.2, 14.0), Color(0.20, 0.98, 0.75, glow_a), true)
		# Vết nứt kính li ti mảnh mai mềm mại
		draw_line(Vector2(-5.5, -8.0), Vector2(4.5, 2.5), Color(0.85, 0.92, 1.0, 0.50), 0.75)
		draw_line(Vector2(-5.5, -8.0), Vector2(-2.0, 6.5), Color(0.85, 0.92, 1.0, 0.45), 0.65)
		draw_line(Vector2(-5.5, -8.0), Vector2(6.0, -4.5), Color(0.85, 0.92, 1.0, 0.45), 0.65)
		draw_line(Vector2(4.5, 2.5), Vector2(7.0, 8.0), Color(0.85, 0.92, 1.0, 0.40), 0.60)

	elif damage_variant == 1:
		# Màn nứt chéo mảnh + sọc nhiễu hồng tím AMOLED chết
		draw_line(Vector2(-6.5, -9.0), Vector2(6.0, 8.5), Color(0.88, 0.94, 1.0, 0.50), 0.75)
		draw_line(Vector2(4.5, -6.0), Vector2(-4.5, 5.5), Color(0.88, 0.94, 1.0, 0.45), 0.65)
		draw_line(Vector2(-hw + 2.0, 3.0), Vector2(hw - 2.0, 3.0), Color(0.95, 0.25, 0.70, 0.60), 1.2)

	else:
		# Mặt lưng bung nắp để lộ khoang pin chữ nhật + các chân đồng tiếp xúc
		draw_rect(Rect2(-6.5, -10.0, 13.0, 20.0), Color(0.08, 0.10, 0.14), true)
		draw_rect(Rect2(-5.0, -5.5, 10.0, 14.0), Color(0.28, 0.32, 0.38), true)
		draw_rect(Rect2(-5.0, -5.5, 10.0, 14.0), Color(0.70, 0.75, 0.82), false, 0.9)
		# Chấu pin đồng
		draw_rect(Rect2(-3.5, -5.5, 1.8, 1.2), Color(0.95, 0.82, 0.25), true)
		draw_rect(Rect2(-0.8, -5.5, 1.8, 1.2), Color(0.95, 0.82, 0.25), true)
		draw_rect(Rect2(1.8, -5.5, 1.8, 1.2), Color(0.95, 0.82, 0.25), true)
		# Cụm camera vuông & đèn flash LED phía trên
		draw_rect(Rect2(-2.8, -9.5, 5.6, 3.0), Color(0.18, 0.20, 0.24), true)
		draw_rect(Rect2(-2.8, -9.5, 5.6, 3.0), Color(0.75, 0.80, 0.88), false, 0.8)
		draw_circle(Vector2(0.0, -8.0), 1.2, Color(0.05, 0.08, 0.12)) # Ống kính camera

	if damage_variant != 2:
		# Khe loa thoại kim loại trên + chấm cảm biến tiệm cận + logo SAMSUNG
		draw_line(Vector2(-3.0, -hh + 1.8), Vector2(3.0, -hh + 1.8), Color(0.78, 0.84, 0.90), 1.2)
		draw_circle(Vector2(4.8, -hh + 1.8), 0.8, Color(0.20, 0.25, 0.32)) # Cảm biến
		draw_circle(Vector2(-4.8, -hh + 1.8), 0.8, Color(0.20, 0.45, 0.70, 0.8)) # Đèn LED thông báo

		var font := ThemeDB.fallback_font
		if font:
			draw_string(font, Vector2(-8.0, -hh + 3.8), "SAMSUNG", HORIZONTAL_ALIGNMENT_CENTER, 16, 3, Color(0.88, 0.94, 1.0, 0.95))

		# NÚT HOME BẦU DỤC KIM LOẠI ĐẶC TRƯNG SAMSUNG CỔ ĐIỂN
		draw_rect(Rect2(-3.5, hh - 3.4, 7.0, 2.4), Color(0.18, 0.22, 0.28), true)
		draw_rect(Rect2(-3.5, hh - 3.4, 7.0, 2.4), Color(0.85, 0.90, 0.98), false, 1.0) # Viền crom quanh nút Home
		# 2 Phím cảm ứng (Back & Multitask) phát sáng trắng mờ 2 bên nút Home
		draw_circle(Vector2(-6.0, hh - 2.2), 0.7, Color(0.75, 0.85, 0.98, 0.80))
		draw_circle(Vector2(6.0, hh - 2.2), 0.7, Color(0.75, 0.85, 0.98, 0.80))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_ip67_puddle_marker(px: float, py: float) -> void:
	draw_rect(Rect2(px - 2.0, py - 42.0, 4.0, 42.0), Color(0.28, 0.34, 0.42), true)
	draw_rect(Rect2(px - 18.0, py - 62.0, 36.0, 22.0), Color(0.06, 0.14, 0.24, 0.95), true)
	draw_rect(Rect2(px - 18.0, py - 62.0, 36.0, 22.0), Color(0.28, 0.88, 1.0, 0.90), false, 1.6)
	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, Vector2(px - 13.0, py - 47.0), "IP67", HORIZONTAL_ALIGNMENT_CENTER, 28, 10, Color(0.45, 0.96, 1.0))

func _draw_upper_deck_end_barrier(ox: float) -> void:
	# Rào chắn thép + biển cảnh báo ở cuối tầng trên (x = ox + 1676, y = 230..424)
	var bx: float = ox + 1676.0
	var by_top: float = 230.0
	var by_bot: float = 424.0
	var h: float = by_bot - by_top

	# 1. Trụ thép chính thẳng đứng
	draw_rect(Rect2(bx - 6.0, by_top, 12.0, h), Color(0.18, 0.22, 0.28), true)
	draw_rect(Rect2(bx - 6.0, by_top, 12.0, h), Color(0.45, 0.55, 0.68), false, 1.5)

	# 2. Các thanh ngang giằng & lưới bảo vệ
	for i in range(5):
		var y_cross: float = by_top + 16.0 + i * 42.0
		draw_line(Vector2(bx - 14.0, y_cross), Vector2(bx + 14.0, y_cross), Color(0.32, 0.38, 0.46), 3.0)
		# Vạch vàng đen cảnh báo nguy hiểm
		var stripe_col: Color = Color(0.96, 0.78, 0.12) if (i % 2 == 0) else Color(0.12, 0.14, 0.18)
		draw_line(Vector2(bx - 10.0, y_cross), Vector2(bx + 10.0, y_cross), stripe_col, 2.0)

	# 3. Đèn tín hiệu đỏ chớp ở đỉnh rào chắn
	var blink_alpha: float = 0.5 + 0.5 * sin(_t * 4.0)
	draw_circle(Vector2(bx, by_top + 6.0), 5.0, Color(1.0, 0.2, 0.2, blink_alpha * 0.9))
	draw_circle(Vector2(bx, by_top + 6.0), 2.2, Color(1.0, 0.85, 0.85))

	# 4. Biển chỉ dẫn hướng xuống thang [LỐI ĐI ⬇]
	draw_rect(Rect2(bx - 28.0, by_top + 70.0, 56.0, 24.0), Color(0.10, 0.14, 0.20, 0.92), true)
	draw_rect(Rect2(bx - 28.0, by_top + 70.0, 56.0, 24.0), Color(0.24, 0.82, 1.0, 0.9), false, 1.5)
	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, Vector2(bx - 26.0, by_top + 86.0), "XUỐNG THANG ⬇", HORIZONTAL_ALIGNMENT_CENTER, 52, 6, Color(0.9, 0.96, 1.0))


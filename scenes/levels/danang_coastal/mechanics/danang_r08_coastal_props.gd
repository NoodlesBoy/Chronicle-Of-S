@tool
extends Node2D
class_name DanangR08CoastalProps

const PROPS_ART := preload("res://scenes/levels/danang_coastal/mechanics/coastal_props_art.gd")
const PHONE_PALETTE := [
	Color(0.16, 0.24, 0.38), Color(0.14, 0.16, 0.22),
	Color(0.58, 0.62, 0.68), Color(0.52, 0.40, 0.22),
]

const PILES_DATA := [
	{
		"mound": [Vector2(290, 600), Vector2(320, 578), Vector2(362, 558), Vector2(396, 552), Vector2(412, 600)],
		"scraps": [[Vector2(312, 592), Vector2(16, 8), 0.35], [Vector2(372, 584), Vector2(14, 7), -0.25]],
		"batts": [[Vector2(332, 595), 0.42, 0.65], [Vector2(402, 596), -0.65, 0.60]],
		"phones": [
			[314, 590, 1.15, 0.64, 1, 1], [338, 586, 0.72, 0.68, 0, 0], [364, 588, -1.10, 0.66, 2, 2],
			[388, 589, 0.95, 0.68, 1, 0], [334, 574, 1.25, 0.64, 2, 1], [358, 571, -0.58, 0.68, 0, 2],
			[384, 572, 0.44, 0.66, 1, 1], [366, 560, 1.08, 0.62, 0, 0], [388, 557, -0.35, 0.64, 2, 1],
		],
	},
	{
		"mound": [Vector2(492, 600), Vector2(506, 572), Vector2(532, 548), Vector2(566, 540), Vector2(604, 542), Vector2(638, 564), Vector2(656, 600)],
		"scraps": [[Vector2(514, 588), Vector2(18, 9), 0.45], [Vector2(580, 586), Vector2(22, 8), -0.15], [Vector2(642, 590), Vector2(15, 7), 0.85]],
		"batts": [[Vector2(536, 596), -0.32, 0.70], [Vector2(624, 594), 0.78, 0.68]],
		"phones": [
			[516, 590, -0.95, 0.68, 3, 2], [540, 590, 1.32, 0.66, 1, 1], [566, 590, -0.40, 0.70, 0, 0],
			[592, 590, 0.88, 0.66, 2, 2], [616, 590, -1.25, 0.68, 3, 1], [638, 591, 0.64, 0.64, 1, 0],
			[526, 573, 0.52, 0.66, 0, 1], [552, 573, -0.78, 0.70, 3, 2], [578, 573, 1.42, 0.68, 2, 0],
			[604, 573, -0.32, 0.68, 1, 2], [626, 575, 0.96, 0.64, 0, 1], [540, 556, -0.48, 0.64, 2, 2],
			[564, 554, 0.25, 0.68, 1, 0], [588, 554, -0.22, 0.66, 0, 2], [610, 557, 0.65, 0.64, 3, 1],
			[558, 543, 1.18, 0.60, 3, 1], [594, 543, -1.12, 0.60, 0, 0],
		],
	},
	{
		"mound": [Vector2(1192, 600), Vector2(1212, 572), Vector2(1228, 558), Vector2(1246, 570), Vector2(1276, 530), Vector2(1298, 554), Vector2(1316, 600)],
		"scraps": [[Vector2(1208, 592), Vector2(14, 7), -0.30], [Vector2(1270, 586), Vector2(18, 8), 0.20]],
		"batts": [[Vector2(1238, 595), 0.55, 0.65], [Vector2(1308, 596), -0.72, 0.60]],
		"phones": [
			[1212, 589, -0.70, 0.66, 0, 0], [1236, 590, 1.48, 0.64, 1, 2], [1262, 589, -0.25, 0.68, 2, 1],
			[1288, 589, 0.38, 0.70, 0, 0], [1302, 590, -1.15, 0.60, 1, 2], [1226, 571, 0.28, 0.64, 2, 1],
			[1254, 573, -0.82, 0.64, 3, 2], [1278, 569, 0.16, 0.70, 1, 0], [1296, 571, -0.42, 0.64, 0, 1],
			[1274, 548, -0.18, 0.66, 2, 2], [1288, 552, 0.45, 0.62, 1, 1], [1276, 536, 0.24, 0.58, 0, 0],
		],
	},
]

@export var origin_x: float = 2496.0:
	set(value):
		origin_x = value
		queue_redraw()

var _t := 0.0

func _ready() -> void:
	queue_redraw()
	if not Engine.is_editor_hint() and OS.has_feature("web"):
		set_process(false)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	if int(_t * 6.0) != int((_t - delta) * 6.0):
		queue_redraw()

func _draw() -> void:
	var ox := origin_x
	_draw_ruined_ship_stern(ox)
	_draw_coastal_stone_road_and_dike(ox)
	_draw_rock_mound(ox + 908.0, 648.0, 52.0, 144.0, false)
	_draw_three_samsung_phone_piles(ox)
	_draw_upper_deck_end_barrier(ox)

func _draw_ruined_ship_stern(ox: float) -> void:
	var hull_outline := PackedVector2Array([
		Vector2(ox - 12, 352), Vector2(ox + 152, 366), Vector2(ox + 168, 410), Vector2(ox + 182, 460),
		Vector2(ox + 204, 488), Vector2(ox + 234, 502), Vector2(ox + 242, 524), Vector2(ox + 236, 558),
		Vector2(ox + 226, 584), Vector2(ox + 222, 602),
	])
	var stern_hull := PackedVector2Array(hull_outline)
	stern_hull.append(Vector2(ox - 12, 602))
	draw_colored_polygon(stern_hull, Color(0.12, 0.16, 0.23, 0.98))
	draw_colored_polygon(PackedVector2Array([Vector2(ox - 12, 536), Vector2(ox + 232, 536), Vector2(ox + 222, 602), Vector2(ox - 12, 602)]), Color(0.38, 0.12, 0.12, 0.98))
	for rx in range(int(ox), int(ox + 220.0), 20):
		var rh := 3.0 + float((rx * 7) % 6)
		draw_rect(Rect2(float(rx), 598.0 - rh * 0.5, 14.0, rh), Color(0.16, 0.32, 0.14, 0.75), true)
		draw_circle(Vector2(float(rx) + 4.0, 592.0), 1.5, Color(0.85, 0.88, 0.82, 0.80))
	for py in [400.0, 448.0, 498.0, 536.0, 570.0]:
		var x_end := ox + (170.0 if py < 480.0 else (240.0 if py < 520.0 else 224.0))
		draw_line(Vector2(ox - 12, py), Vector2(x_end, py), Color(0.06, 0.08, 0.12, 0.95), 2.2)
		draw_line(Vector2(ox - 12, py - 1.2), Vector2(x_end, py - 1.2), Color(0.48, 0.60, 0.75, 0.65), 1.0)
		var riv_x := ox + 8.0
		while riv_x < x_end - 6.0:
			draw_circle(Vector2(riv_x, py - 4.5), 1.5, Color(0.55, 0.65, 0.75, 0.90))
			draw_circle(Vector2(riv_x, py - 4.5), 0.7, Color(0.08, 0.10, 0.14))
			riv_x += 24.0
	for sx in [42.0, 94.0, 148.0, 202.0]:
		var top_y := 480.0 if sx > 160.0 else 366.0
		draw_line(Vector2(ox + sx, top_y), Vector2(ox + sx, 598.0), Color(0.07, 0.09, 0.14, 0.95), 2.0)
		draw_line(Vector2(ox + sx + 1.2, top_y), Vector2(ox + sx + 1.2, 598.0), Color(0.35, 0.45, 0.58, 0.60), 1.0)
		draw_rect(Rect2(ox + sx + 2.0, top_y + 18.0, 7.0, 45.0), Color(0.40, 0.20, 0.10, 0.70), true)
	draw_polyline(hull_outline, Color(0.60, 0.72, 0.86, 0.95), 2.2)

	var cab_pts := PackedVector2Array([Vector2(ox + 14, 384), Vector2(ox + 112, 384), Vector2(ox + 120, 392), Vector2(ox + 120, 480), Vector2(ox + 6, 480), Vector2(ox + 6, 392)])
	draw_colored_polygon(cab_pts, Color(0.20, 0.26, 0.35, 0.98))
	draw_polyline(cab_pts + PackedVector2Array([cab_pts[0]]), Color(0.50, 0.62, 0.76, 0.90), 2.0)
	var hatch := PackedVector2Array([Vector2(ox + 19, 412), Vector2(ox + 45, 412), Vector2(ox + 48, 415), Vector2(ox + 48, 473), Vector2(ox + 45, 476), Vector2(ox + 19, 476), Vector2(ox + 16, 473), Vector2(ox + 16, 415)])
	draw_colored_polygon(hatch, Color(0.14, 0.18, 0.25))
	draw_polyline(hatch + PackedVector2Array([hatch[0]]), Color(0.85, 0.70, 0.25), 1.8)
	draw_circle(Vector2(ox + 32, 444), 6.0, Color(0.75, 0.60, 0.20))
	draw_circle(Vector2(ox + 32, 444), 2.2, Color(0.12, 0.14, 0.18))

	for px in [42.0, 96.0, 154.0]:
		var pc := Vector2(ox + px, 518.0)
		draw_circle(pc, 12.0, Color(0.68, 0.52, 0.22, 0.98))
		draw_circle(pc, 9.0, Color(0.04, 0.06, 0.10, 0.98))
		draw_circle(pc - Vector2(1.5, 1.5), 6.0, Color(0.20, 0.65, 0.85, 0.65))
		draw_line(pc - Vector2(4.5, 4.5), pc + Vector2(4.5, 4.5), Color(0.92, 0.98, 1.0, 0.75), 1.5)
		for bi in range(6):
			var ba := float(bi) * (TAU / 6.0)
			draw_circle(pc + Vector2(cos(ba), sin(ba)) * 10.5, 1.2, Color(0.18, 0.14, 0.08))

	draw_rect(Rect2(ox - 8, 480, 248, 18), Color(0.18, 0.24, 0.32), true)
	for i in range(16):
		draw_rect(Rect2(ox - 8 + float(i) * 16.0, 480, 12, 6), Color(0.92, 0.75, 0.18, 0.95) if (i % 2 == 0) else Color(0.10, 0.12, 0.16, 0.95), true)
	draw_line(Vector2(ox - 8, 486), Vector2(ox + 240, 486), Color(0.08, 0.10, 0.14), 1.5)
	draw_line(Vector2(ox - 6, 448), Vector2(ox + 224, 452), Color(0.60, 0.70, 0.82), 2.5)
	draw_line(Vector2(ox - 6, 464), Vector2(ox + 224, 468), Color(0.42, 0.50, 0.60), 1.5)
	for rx in [16.0, 66.0, 116.0, 168.0, 218.0]:
		draw_line(Vector2(ox + rx, 448), Vector2(ox + rx, 480), Color(0.55, 0.65, 0.78), 2.2)

	draw_line(Vector2(ox + 34, 384), Vector2(ox + 24, 260), Color(0.48, 0.56, 0.68), 4.5)
	draw_line(Vector2(ox + 24, 260), Vector2(ox + 18, 210), Color(0.38, 0.46, 0.58), 3.0)
	draw_line(Vector2(ox - 14, 270), Vector2(ox + 62, 274), Color(0.55, 0.64, 0.76), 3.0)
	draw_line(Vector2(ox + 24, 260), Vector2(ox + 104, 384), Color(0.35, 0.42, 0.50, 0.70), 1.5)
	draw_line(Vector2(ox + 24, 260), Vector2(ox - 4, 384), Color(0.35, 0.42, 0.50, 0.70), 1.5)
	var ba_a := 0.4 + 0.6 * absf(sin(_t * 3.5))
	draw_circle(Vector2(ox + 18, 208), 4.2, Color(1.0, 0.22, 0.22, ba_a))
	draw_circle(Vector2(ox + 18, 208), 11.0, Color(1.0, 0.22, 0.22, ba_a * 0.35))
	var fs := sin(_t * 3.2) * 6.0
	var flag := PackedVector2Array([Vector2(ox + 24, 220), Vector2(ox + 82 + fs, 226), Vector2(ox + 72 + fs * 1.1, 246), Vector2(ox + 88 + fs * 0.9, 258), Vector2(ox + 66 + fs * 0.7, 264), Vector2(ox + 24, 258)])
	draw_colored_polygon(flag, Color(0.10, 0.08, 0.12, 0.96))
	draw_polyline(flag, Color(0.75, 0.18, 0.18, 0.85), 1.5)
	var sk := Vector2(ox + 50.0 + fs * 0.5, 242.0)
	draw_circle(sk, 5.5, Color(0.92, 0.90, 0.84, 0.95))
	draw_circle(sk + Vector2(-1.8, -0.8), 1.4, Color(0.10, 0.08, 0.10))
	draw_circle(sk + Vector2(1.8, -0.8), 1.4, Color(0.10, 0.08, 0.10))
	draw_line(sk + Vector2(-6, 4.5), sk + Vector2(6, -4.5), Color(0.90, 0.88, 0.82), 1.6)
	draw_line(sk + Vector2(-6, -4.5), sk + Vector2(6, 4.5), Color(0.90, 0.88, 0.82), 1.6)

	draw_rect(Rect2(ox + 228, 544, 48, 56), Color(0.14, 0.18, 0.24), true)
	draw_rect(Rect2(ox + 228, 544, 48, 8), Color(0.85, 0.68, 0.18), true)
	draw_rect(Rect2(ox + 228, 544, 48, 56), Color(0.45, 0.55, 0.68), false, 1.8)
	draw_line(Vector2(ox + 228, 572), Vector2(ox + 276, 572), Color(0.55, 0.65, 0.78), 2.0)
	draw_line(Vector2(ox + 228, 536), Vector2(ox + 276, 590), Color(0.70, 0.78, 0.88), 2.4)

func _draw_coastal_stone_road_and_dike(ox: float) -> void:
	PROPS_ART.draw_rocky_strata_band(self, ox, 672.0, 600.0, 672.0, false, 5, 2)
	draw_rect(Rect2(ox + 660, 600, 14, 72), Color(0.14, 0.17, 0.22, 0.98), true)
	draw_rect(Rect2(ox + 958, 600, 14, 72), Color(0.14, 0.17, 0.22, 0.98), true)
	PROPS_ART.draw_rocky_strata_band(self, ox + 672.0, 288.0, 648.0, 672.0, true, 5, 2)
	PROPS_ART.draw_rocky_strata_band(self, ox + 960.0, 384.0, 600.0, 672.0, false, 5, 2)
	draw_rect(Rect2(ox + 1344, 552, 384, 120), Color(0.15, 0.18, 0.23, 0.98), true)
	for i in range(8):
		var bx := ox + 1344.0 + float(i) * 48.0
		draw_rect(Rect2(bx + 2, 554, 44, 26), Color(0.28, 0.34, 0.42, 0.92), true)
		draw_line(Vector2(bx + 2, 553), Vector2(bx + 46, 553), Color(0.55, 0.72, 0.85, 0.85), 2.0)
		draw_rect(Rect2(bx + 4, 586, 40, 36), Color(0.20, 0.25, 0.32, 0.90), true)
		draw_rect(Rect2(bx + 4, 628, 40, 38), Color(0.14, 0.18, 0.24, 0.92), true)
		draw_line(Vector2(bx, 552), Vector2(bx, 670), Color(0.08, 0.10, 0.14, 0.9), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(ox + 1318, 600), Vector2(ox + 1344, 552), Vector2(ox + 1344, 600)]), Color(0.24, 0.28, 0.35))
	draw_line(Vector2(ox + 1318, 600), Vector2(ox + 1344, 552), Color(0.52, 0.66, 0.78), 2.0)
	for px in [292.0, 468.0, 1020.0, 1218.0]:
		draw_rect(Rect2(ox + px - 4, 574, 8, 26), Color(0.26, 0.30, 0.36), true)
		draw_rect(Rect2(ox + px - 4, 578, 8, 5), Color(0.88, 0.68, 0.18), true)

func _draw_rock_mound(x_left: float, y_base: float, width: float, height: float, is_armor_rock: bool) -> void:
	var y_top := y_base - height
	var mound := PackedVector2Array([
		Vector2(x_left - 8, y_base), Vector2(x_left + 4, y_top + 12), Vector2(x_left + 16, y_top),
		Vector2(x_left + width - 16, y_top), Vector2(x_left + width - 3, y_top + 14), Vector2(x_left + width + 8, y_base),
	])
	draw_colored_polygon(mound, Color(0.17, 0.20, 0.25, 0.98))
	draw_colored_polygon(PackedVector2Array([Vector2(x_left + 16, y_top), Vector2(x_left + width - 16, y_top), Vector2(x_left + width * 0.78, y_top + height * 0.45), Vector2(x_left + width * 0.22, y_top + height * 0.40)]), Color(0.25, 0.29, 0.35, 0.95))
	draw_polyline(mound, Color(0.45, 0.54, 0.64, 0.85), 2.0)
	draw_line(Vector2(x_left + width * 0.35, y_top + 6), Vector2(x_left + width * 0.42, y_base - 8), Color(0.08, 0.10, 0.14, 0.85), 1.8)
	draw_line(Vector2(x_left + width * 0.65, y_top + 14), Vector2(x_left + width * 0.58, y_base - 6), Color(0.08, 0.10, 0.14, 0.85), 1.6)
	if is_armor_rock:
		var cx := x_left + width * 0.5
		draw_rect(Rect2(cx - 28, y_top - 4, 56, 6), Color(0.32, 0.38, 0.46), true)
		draw_line(Vector2(cx - 26, y_top - 4), Vector2(cx + 26, y_top - 4), Color(0.95, 0.82, 0.36, 0.9), 2.0)

func _draw_three_samsung_phone_piles(ox: float) -> void:
	for pile in PILES_DATA:
		var pts := PackedVector2Array()
		for p in pile["mound"]:
			pts.append(Vector2(ox + p.x, p.y))
		_draw_ewaste_mound_base(pts)
		for s in pile["scraps"]:
			_draw_circuit_scrap(Vector2(ox + s[0].x, s[0].y), s[1], s[2])
		for b in pile["batts"]:
			_draw_loose_battery(Vector2(ox + b[0].x, b[0].y), b[1], b[2])
		for ph in pile["phones"]:
			_draw_old_samsung_phone(Vector2(ox + float(ph[0]), float(ph[1])), float(ph[2]), float(ph[3]), PHONE_PALETTE[int(ph[4])], int(ph[5]))
	draw_polyline(PackedVector2Array([Vector2(ox + 298, 598), Vector2(ox + 332, 582), Vector2(ox + 360, 576), Vector2(ox + 386, 564)]), Color(0.25, 0.30, 0.38, 0.95), 2.0)
	draw_line(Vector2(ox + 516, 572), Vector2(ox + 546, 546), Color(0.85, 0.48, 0.22, 0.95), 1.8)
	draw_line(Vector2(ox + 598, 544), Vector2(ox + 636, 574), Color(0.85, 0.48, 0.22, 0.95), 1.8)

func _draw_ewaste_mound_base(pts: PackedVector2Array) -> void:
	var smooth := PackedVector2Array()
	if pts.size() >= 3:
		var n := pts.size()
		for i in range(n):
			var p0 := pts[posmod(i - 1, n)]
			var p1 := pts[i]
			var p2 := pts[posmod(i + 1, n)]
			smooth.append(p1.lerp(p0, 0.28))
			smooth.append(p1.lerp((p0 + p2) * 0.5, 0.10))
			smooth.append(p1.lerp(p2, 0.28))
	else:
		smooth = pts
	draw_colored_polygon(smooth, Color(0.10, 0.12, 0.16, 0.98))
	draw_polyline(smooth + PackedVector2Array([smooth[0]]), Color(0.35, 0.42, 0.52, 0.65), 1.4)
	for i in range(pts.size() - 1):
		var pm := (pts[i] + pts[i + 1]) * 0.5
		draw_circle(pm + Vector2(2, -3), 1.8, Color(0.48, 0.55, 0.65, 0.7))
		draw_circle(pm + Vector2(-3, -2), 1.4, Color(0.25, 0.55, 0.35, 0.7))

func _draw_circuit_scrap(pos: Vector2, sz: Vector2, angle: float) -> void:
	draw_set_transform(pos, angle, Vector2.ONE)
	var r := Rect2(-sz * 0.5, sz)
	draw_rect(r, Color(0.08, 0.32, 0.18, 0.95), true)
	draw_rect(r, Color(0.20, 0.60, 0.35, 0.85), false, 1.0)
	draw_line(Vector2(-sz.x * 0.4, 0), Vector2(sz.x * 0.4, 0), Color(0.92, 0.78, 0.25, 0.90), 1.0)
	draw_circle(Vector2(-sz.x * 0.2, 0), 1.2, Color(0.95, 0.85, 0.30))
	draw_circle(Vector2(sz.x * 0.2, 0), 1.2, Color(0.95, 0.85, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_loose_battery(pos: Vector2, angle: float, scl: float) -> void:
	draw_set_transform(pos, angle, Vector2(scl, scl))
	draw_rect(Rect2(-5.5, -8, 11, 16), Color(0.12, 0.14, 0.18, 0.98), true)
	draw_rect(Rect2(-5.5, -8, 11, 16), Color(0.40, 0.45, 0.52, 0.90), false, 1.0)
	draw_rect(Rect2(-4.3, -5, 8.6, 11), Color(0.78, 0.82, 0.88, 0.95), true)
	for cx in [-4.0, -1.0, 2.0]:
		draw_rect(Rect2(cx, -8, 2.0, 1.5), Color(0.95, 0.82, 0.25), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_old_samsung_phone(center: Vector2, angle: float, scl: float, body_col: Color, damage_variant: int) -> void:
	draw_set_transform(center, angle, Vector2(scl, scl))
	var hw := 9.5
	var hh := 16.0
	var body := PackedVector2Array([
		Vector2(-6.1, -16), Vector2(6.1, -16), Vector2(8.6, -14.2), Vector2(9.5, -11.8),
		Vector2(9.5, 11.8), Vector2(8.6, 14.2), Vector2(6.1, 16), Vector2(-6.1, 16),
		Vector2(-8.6, 14.2), Vector2(-9.5, 11.8), Vector2(-9.5, -11.8), Vector2(-8.6, -14.2),
	])
	draw_colored_polygon(body, body_col)
	draw_polyline(body + PackedVector2Array([body[0]]), Color(0.82, 0.88, 0.95, 0.85), 1.2)
	draw_line(Vector2(-6.1, -15.2), Vector2(6.1, -15.2), Color(1, 1, 1, 0.80), 0.9)
	draw_rect(Rect2(-7.7, -11.8, 15.4, 22.8), Color(0.04, 0.05, 0.08, 0.98), true)
	draw_line(Vector2(-7.0, -11.0), Vector2(7.0, 11.0), Color(1, 1, 1, 0.10), 2.2)
	if damage_variant == 0:
		draw_rect(Rect2(-3, -7, 2.2, 14), Color(0.20, 0.98, 0.75, 0.35 + 0.25 * sin(_t * 7.0)), true)
		draw_line(Vector2(-5.5, -8), Vector2(4.5, 2.5), Color(0.85, 0.92, 1.0, 0.50), 0.75)
		draw_line(Vector2(-5.5, -8), Vector2(-2, 6.5), Color(0.85, 0.92, 1.0, 0.45), 0.65)
		draw_line(Vector2(-5.5, -8), Vector2(6, -4.5), Color(0.85, 0.92, 1.0, 0.45), 0.65)
		draw_line(Vector2(4.5, 2.5), Vector2(7, 8), Color(0.85, 0.92, 1.0, 0.40), 0.60)
	elif damage_variant == 1:
		draw_line(Vector2(-6.5, -9), Vector2(6, 8.5), Color(0.88, 0.94, 1.0, 0.50), 0.75)
		draw_line(Vector2(4.5, -6), Vector2(-4.5, 5.5), Color(0.88, 0.94, 1.0, 0.45), 0.65)
		draw_line(Vector2(-7.5, 3), Vector2(7.5, 3), Color(0.95, 0.25, 0.70, 0.60), 1.2)
	else:
		draw_rect(Rect2(-6.5, -10, 13, 20), Color(0.08, 0.10, 0.14), true)
		draw_rect(Rect2(-5, -5.5, 10, 14), Color(0.28, 0.32, 0.38), true)
		draw_rect(Rect2(-5, -5.5, 10, 14), Color(0.70, 0.75, 0.82), false, 0.9)
		for cx in [-3.5, -0.8, 1.8]:
			draw_rect(Rect2(cx, -5.5, 1.8, 1.2), Color(0.95, 0.82, 0.25), true)
		draw_rect(Rect2(-2.8, -9.5, 5.6, 3.0), Color(0.18, 0.20, 0.24), true)
		draw_rect(Rect2(-2.8, -9.5, 5.6, 3.0), Color(0.75, 0.80, 0.88), false, 0.8)
		draw_circle(Vector2(0, -8), 1.2, Color(0.05, 0.08, 0.12))
	if damage_variant != 2:
		draw_line(Vector2(-3, -14.2), Vector2(3, -14.2), Color(0.78, 0.84, 0.90), 1.2)
		draw_circle(Vector2(4.8, -14.2), 0.8, Color(0.20, 0.25, 0.32))
		draw_circle(Vector2(-4.8, -14.2), 0.8, Color(0.20, 0.45, 0.70, 0.8))
		if ThemeDB.fallback_font:
			draw_string(ThemeDB.fallback_font, Vector2(-8, -12.2), "SAMSUNG", HORIZONTAL_ALIGNMENT_CENTER, 16, 3, Color(0.88, 0.94, 1.0, 0.95))
		draw_rect(Rect2(-3.5, 12.6, 7, 2.4), Color(0.18, 0.22, 0.28), true)
		draw_rect(Rect2(-3.5, 12.6, 7, 2.4), Color(0.85, 0.90, 0.98), false, 1.0)
		draw_circle(Vector2(-6, 13.8), 0.7, Color(0.75, 0.85, 0.98, 0.80))
		draw_circle(Vector2(6, 13.8), 0.7, Color(0.75, 0.85, 0.98, 0.80))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_upper_deck_end_barrier(ox: float) -> void:
	var bx := ox + 1676.0
	draw_rect(Rect2(bx - 6, 230, 12, 194), Color(0.18, 0.22, 0.28), true)
	draw_rect(Rect2(bx - 6, 230, 12, 194), Color(0.45, 0.55, 0.68), false, 1.5)
	for i in range(5):
		var yc := 246.0 + float(i) * 42.0
		draw_line(Vector2(bx - 14, yc), Vector2(bx + 14, yc), Color(0.32, 0.38, 0.46), 3.0)
		draw_line(Vector2(bx - 10, yc), Vector2(bx + 10, yc), Color(0.96, 0.78, 0.12) if (i % 2 == 0) else Color(0.12, 0.14, 0.18), 2.0)
	draw_circle(Vector2(bx, 236), 5.0, Color(1.0, 0.2, 0.2, (0.5 + 0.5 * sin(_t * 4.0)) * 0.9))
	draw_circle(Vector2(bx, 236), 2.2, Color(1.0, 0.85, 0.85))
	draw_rect(Rect2(bx - 28, 300, 56, 24), Color(0.10, 0.14, 0.20, 0.92), true)
	draw_rect(Rect2(bx - 28, 300, 56, 24), Color(0.24, 0.82, 1.0, 0.9), false, 1.5)
	if ThemeDB.fallback_font:
		draw_string(ThemeDB.fallback_font, Vector2(bx - 26, 316), Loc.t("XUỐNG THANG ⬇"), HORIZONTAL_ALIGNMENT_CENTER, 52, 6, Color(0.9, 0.96, 1.0))

@tool
extends Node2D
class_name R06TropicalBeachProps

## Trang trí cảnh quan Bãi Biển Nhiệt Đới Đầy Nắng cho R06:
## Cây dừa nghiêng đung đưa theo gió, ô dù bãi biển, ván lướt sóng,
## cọc cầu gỗ bắc qua đầm nước ngọc lam, đuốc tiki ở Đấu Trường Chặt Chém,
## và bọt sóng vỗ bờ cát vàng.

var _time: float = 0.0
var _redraw_accum: float = 0.0

const PALM_SPECS := [
	{"x": 85.0, "y": 600.0, "h": 215.0, "lean": -24.0, "coconuts": true},
	{"x": 620.0, "y": 600.0, "h": 240.0, "lean": 30.0, "coconuts": true},
	{"x": 1080.0, "y": 600.0, "h": 210.0, "lean": -20.0, "coconuts": true},
	{"x": 2080.0, "y": 560.0, "h": 225.0, "lean": -24.0, "coconuts": true},
	{"x": 2580.0, "y": 560.0, "h": 200.0, "lean": 22.0, "coconuts": true},
	{"x": 4480.0, "y": 560.0, "h": 240.0, "lean": -28.0, "coconuts": true},
	{"x": 5880.0, "y": 560.0, "h": 245.0, "lean": 28.0, "coconuts": true},
	{"x": 6480.0, "y": 560.0, "h": 215.0, "lean": -22.0, "coconuts": true},
	{"x": 7500.0, "y": 420.0, "h": 210.0, "lean": -24.0, "coconuts": true},
	{"x": 8180.0, "y": 200.0, "h": 205.0, "lean": 22.0, "coconuts": true},
]

const PIER_POST_XS := [
	1270.0, 1410.0, 2810.0, 2950.0, 3445.0, 3595.0, 4085.0, 4235.0, 7040.0, 7180.0
]

const TIKI_TORCH_POSITIONS := [
	Vector2(4550.0, 560.0),
	Vector2(4820.0, 400.0),
	Vector2(5480.0, 400.0),
	Vector2(5780.0, 560.0),
]

const COCONUT_OFFSETS := [Vector2(-7, 5), Vector2(6, 7), Vector2(0, 10)]
const FROND_ANGLES := [-2.75, -2.15, -1.55, -0.95, -0.35, 0.22, 2.85]
const FOAM_SPANS := [[1150, 2000], [2650, 4400], [6600, 7350]]
const UMBRELLA_SPECS := [
	{"pos": Vector2(260.0, 600.0), "c1": Color(0.96, 0.28, 0.24), "c2": Color(1.0, 0.98, 0.92)},
	{"pos": Vector2(960.0, 600.0), "c1": Color(0.14, 0.68, 0.94), "c2": Color(1.0, 0.96, 0.72)},
	{"pos": Vector2(2240.0, 560.0), "c1": Color(0.98, 0.52, 0.16), "c2": Color(1.0, 0.98, 0.92)},
]
const SURFBOARD_SPECS := [
	{"pos": Vector2(315.0, 600.0), "tilt": -0.18, "body": Color(0.10, 0.80, 0.88), "stripe": Color(1.0, 0.86, 0.22)},
	{"pos": Vector2(4620.0, 560.0), "tilt": 0.14, "body": Color(0.98, 0.45, 0.18), "stripe": Color(1.0, 0.95, 0.82)},
	{"pos": Vector2(6240.0, 560.0), "tilt": -0.15, "body": Color(0.18, 0.84, 0.64), "stripe": Color(1.0, 0.95, 0.82)},
]


func _ready() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_redraw_accum += delta
	var interval := 0.066 if OS.has_feature("web") else 0.05
	if _redraw_accum >= interval:
		_redraw_accum = 0.0
		queue_redraw()


func _get_visible_x_range(margin: float) -> Vector2:
	if Engine.is_editor_hint():
		return Vector2(-1e9, 1e9)
	var vp := get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var rect := vp.get_visible_rect()
	var inv := get_global_transform_with_canvas().affine_inverse()
	var x0 := (inv * rect.position).x
	var x1 := (inv * (rect.position + Vector2(rect.size.x, 0.0))).x
	return Vector2(minf(x0, x1) - margin, maxf(x0, x1) + margin)


func _draw() -> void:
	var vis := _get_visible_x_range(260.0)
	var min_x := vis.x
	var max_x := vis.y
	_draw_pier_pilings(min_x, max_x)
	for spec in PALM_SPECS:
		var px: float = spec["x"]
		if px >= min_x and px <= max_x:
			_draw_palm_tree(Vector2(px, spec["y"]), spec["h"], spec["lean"], spec["coconuts"])
	for u in UMBRELLA_SPECS:
		var up: Vector2 = u["pos"]
		if up.x >= min_x and up.x <= max_x:
			_draw_beach_umbrella(up, u["c1"], u["c2"])
	for s in SURFBOARD_SPECS:
		var sp: Vector2 = s["pos"]
		if sp.x >= min_x and sp.x <= max_x:
			_draw_surfboard(sp, s["tilt"], s["body"], s["stripe"])
	for pos in TIKI_TORCH_POSITIONS:
		if pos.x >= min_x and pos.x <= max_x:
			_draw_tiki_torch(pos)
	_draw_shore_foam(min_x, max_x)


func _draw_pier_pilings(min_x: float, max_x: float) -> void:
	for px in PIER_POST_XS:
		if px < min_x or px > max_x:
			continue
		var top_y := 468.0
		var bot_y := 740.0
		draw_rect(Rect2(px - 8.0, top_y, 16.0, bot_y - top_y), Color(0.36, 0.22, 0.12, 0.95), true)
		draw_rect(Rect2(px - 8.0, top_y, 5.0, bot_y - top_y), Color(0.52, 0.34, 0.20, 0.95), true)
		draw_rect(Rect2(px - 10.0, top_y + 12.0, 20.0, 8.0), Color(0.76, 0.64, 0.42, 0.95), true)


func _draw_palm_tree(base: Vector2, height: float, lean: float, has_coconuts: bool) -> void:
	var sway := sin(_time * 1.8 + base.x * 0.01) * 7.0
	var segs := 8
	var prev := base
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var next := Vector2(
			base.x + lean * t * t + sway * t * t,
			base.y - height * t
		)
		var w := lerpf(16.0, 7.0, t)
		draw_line(prev, next, Color(0.45, 0.29, 0.15, 0.98), w)
		draw_line(prev + Vector2(-w * 0.2, 0.0), next + Vector2(-w * 0.2, 0.0), Color(0.62, 0.42, 0.22, 0.70), w * 0.35)
		prev = next

	var crown := prev
	if has_coconuts:
		for c_off in COCONUT_OFFSETS:
			draw_circle(crown + c_off, 6.5, Color(0.32, 0.18, 0.08, 1.0))
			draw_circle(crown + c_off + Vector2(-1.5, -1.5), 2.2, Color(0.52, 0.34, 0.18, 0.8))

	# Lush tropical fronds
	for idx in range(FROND_ANGLES.size()):
		var ang: float = FROND_ANGLES[idx] + sin(_time * 2.2 + float(idx) + base.x * 0.02) * 0.06
		var length := 66.0 + float((idx % 3) * 10)
		var mid := crown + Vector2(cos(ang), sin(ang) * 0.75) * (length * 0.52)
		var tip := crown + Vector2(cos(ang), sin(ang) * 0.75 + 0.22) * length
		var col_dark := Color(0.10, 0.50, 0.20, 0.96)
		var col_bright := Color(0.24, 0.74, 0.28, 0.96)
		draw_line(crown, mid, col_dark, 8.0)
		draw_line(mid, tip, col_bright, 5.0)
		draw_line(crown, tip, Color(0.42, 0.86, 0.36, 0.65), 2.2)


func _draw_beach_umbrella(base: Vector2, c1: Color, c2: Color) -> void:
	var pole_top := base + Vector2(6.0, -78.0)
	draw_line(base, pole_top, Color(0.86, 0.82, 0.74), 4.0)
	for i in range(4):
		var x0 := pole_top.x - 42.0 + float(i) * 21.0
		var x1 := x0 + 21.0
		var col := c1 if i % 2 == 0 else c2
		var pts := PackedVector2Array([
			pole_top + Vector2(0.0, -8.0),
			Vector2(x1, pole_top.y + 14.0),
			Vector2(x0, pole_top.y + 14.0)
		])
		draw_colored_polygon(pts, col)


func _draw_surfboard(base: Vector2, tilt: float, body_col: Color, stripe_col: Color) -> void:
	var dir := Vector2(sin(tilt), -cos(tilt))
	var perp := Vector2(-dir.y, dir.x)
	var p0 := base + dir * 2.0
	var p_mid := base + dir * 32.0
	var p_tip := base + dir * 58.0
	var poly := PackedVector2Array([
		p0 - perp * 7.0,
		p_mid - perp * 11.0,
		p_tip,
		p_mid + perp * 11.0,
		p0 + perp * 7.0
	])
	draw_colored_polygon(poly, body_col)
	draw_line(p0, p_tip - dir * 4.0, stripe_col, 4.0)


func _draw_tiki_torch(base: Vector2) -> void:
	var top := base + Vector2(0.0, -56.0)
	draw_line(base, top, Color(0.42, 0.25, 0.12), 6.0)
	draw_rect(Rect2(top.x - 7.0, top.y - 6.0, 14.0, 12.0), Color(0.26, 0.16, 0.10), true)
	var flicker := sin(_time * 12.0 + base.x) * 2.5
	draw_circle(top + Vector2(0.0, -14.0), 14.0 + flicker * 0.4, Color(1.0, 0.62, 0.16, 0.25))
	draw_circle(top + Vector2(flicker * 0.3, -13.0), 7.5, Color(1.0, 0.52, 0.12, 0.92))
	draw_circle(top + Vector2(flicker * 0.2, -12.0), 4.0, Color(1.0, 0.94, 0.48, 0.98))


func _draw_shore_foam(min_x: float, max_x: float) -> void:
	var wave := sin(_time * 2.6) * 6.0
	for span in FOAM_SPANS:
		var s0: int = span[0]
		var s1: int = span[1]
		if float(s1) < min_x or float(s0) > max_x:
			continue
		var wx: int = s0
		if float(wx) < min_x:
			wx += int(floorf((min_x - float(wx)) / 60.0)) * 60
		while wx < s1 and float(wx) <= max_x:
			var y := 656.0 + sin(_time * 3.0 + float(wx) * 0.03) * 2.5
			draw_line(Vector2(float(wx) + wave, y), Vector2(float(wx + 32) + wave, y), Color(0.88, 0.99, 1.0, 0.80), 3.0)
			wx += 60

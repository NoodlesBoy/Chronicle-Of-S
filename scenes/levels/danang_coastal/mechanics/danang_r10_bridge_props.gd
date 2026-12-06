@tool
extends Node2D
class_name DanangR10BridgeProps

@export var origin_x: float = 5952.0
@export var ladder_x: float = 6120.0
@export var ladder_gap_half: float = 26.0

const TEX_PILLAR := preload("res://assets/backgrounds/danang/pillar_dragon_tech.png")
const PILLARS := [
	[6960.0, 116.0, 520.0, 844.0, true], [7150.0, 116.0, 440.0, 844.0, true],
	[7340.0, 116.0, 372.0, 844.0, true], [7548.0, 116.0, 372.0, 844.0, false],
]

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
	_draw_stone_floor_band(5952.0, 6396.0, 690.0, 26.0, Color(0.41, 0.44, 0.59, 0.96), Color(0.16, 0.20, 0.36, 0.98), Color(0.94, 0.84, 0.48, 0.95), Color(0.12, 0.14, 0.26, 0.92), true)
	draw_line(Vector2(5952, 716), Vector2(6396, 716), Color(0.06, 0.08, 0.19, 0.98), 2.0)
	_draw_stone_floor_band(6396.0, 6912.0, 650.0, 22.0, Color(0.49, 0.48, 0.63, 0.92), Color(0.14, 0.19, 0.36, 0.96), Color(0.95, 0.85, 0.42, 0.92), Color(0.15, 0.18, 0.30, 0.88), false, 48.0, false)
	_draw_tech_river_pillars()

	_draw_dragon_bridge_deck_segment(5952.0, ladder_x - ladder_gap_half, 372.0, 410.0)
	_draw_ladder_hatch_frame(ladder_x - ladder_gap_half, ladder_x + ladder_gap_half, 372.0, 410.0)
	_draw_dragon_bridge_deck_segment(ladder_x + ladder_gap_half, 7456.0, 372.0, 410.0)
	var gm := get_node_or_null("/root/GameManager")
	var is_broken := _brittle_broken or (not Engine.is_editor_hint() and gm != null and bool(gm.get_meta("r10_railing_broken", false)))
	if not is_broken:
		_draw_brittle_bridge_deck_segment(7456.0, 7548.0, 372.0, 410.0)
	else:
		_draw_broken_bridge_gap_edges(7456.0, 7548.0, 372.0, 410.0)
	_draw_dragon_bridge_deck_segment(7548.0, 7710.0, 372.0, 410.0)
	_draw_dragon_bridge_deck_segment(7810.0, 8260.0, 372.0, 410.0)
	_draw_stone_floor_band(7964.0, 8260.0, 690.0, 26.0, Color(0.44, 0.47, 0.52, 0.98), Color(0.22, 0.25, 0.30, 0.98), Color(0.68, 0.72, 0.76, 0.98), Color(0.24, 0.27, 0.32, 0.95), false)
	_draw_practice_column_details()
	_draw_golden_arch_platforms()
	_draw_collapsed_girder_pillar3()

func _draw_stone_floor_band(x0: float, x1: float, y0: float, h: float, base_c: Color, bot_c: Color, top_c: Color, seam_c: Color, rust: bool, block_w: float = 44.0, draw_slabs: bool = true) -> void:
	draw_rect(Rect2(x0, y0, x1 - x0, h), base_c, true)
	draw_rect(Rect2(x0, y0 + h - 6.0, x1 - x0, 6.0), bot_c, true)
	draw_rect(Rect2(x0, y0, x1 - x0, 4.0), top_c, true)
	draw_line(Vector2(x0, y0 + 4.5), Vector2(x1, y0 + 4.5), seam_c, 1.5)
	var bx := x0
	var idx := 0
	while bx < x1:
		var bw := minf(block_w, x1 - bx)
		if draw_slabs:
			var t := 0.03 * float((idx % 3) - 1)
			draw_rect(Rect2(bx + 1.5, y0 + 5.0, maxf(2.0, bw - 3.0), h - 11.0), Color(base_c.r + t, base_c.g + t, base_c.b + t, 0.95), true)
		if bx > x0 + 1.0 or rust:
			draw_line(Vector2(bx, y0 + (4.0 if rust else 0.0)), Vector2(bx, y0 + h), seam_c, 2.0)
		if rust and bw > 18.0:
			var rx := bx + 8.0 + float((idx * 11) % 18)
			draw_colored_polygon(PackedVector2Array([Vector2(rx - 4, y0 + 1), Vector2(rx + 5, y0 + 1), Vector2(rx + 2, y0 + 11), Vector2(rx - 2, y0 + 9)]), Color(0.84, 0.42, 0.12, 0.88))
		bx += block_w
		idx += 1

func _draw_dragon_bridge_deck_segment(x0: float, x1: float, y0: float, y1: float) -> void:
	if x1 <= x0:
		return
	var w := x1 - x0
	draw_rect(Rect2(x0, y0, w, 7.0), Color(0.60, 0.56, 0.88, 0.98), true)
	draw_line(Vector2(x0, y0 + 1.0), Vector2(x1, y0 + 1.0), Color(0.80, 0.75, 0.98, 0.98), 2.0)
	draw_rect(Rect2(x0, y0 + 4.0, w, 3.5), Color(0.39, 0.39, 0.78, 0.98), true)
	draw_rect(Rect2(x0, y0 + 7.5, w, 9.5), Color(0.03, 0.13, 0.43, 0.98), true)
	draw_rect(Rect2(x0, y0 + 17.0, w, 12.0), Color(0.18, 0.25, 0.66, 0.98), true)
	draw_line(Vector2(x0, y0 + 23.0), Vector2(x1, y0 + 23.0), Color(0.34, 0.38, 0.82, 0.95), 2.5)
	draw_rect(Rect2(x0, y0 + 29.0, w, maxf(2.0, (y1 - y0) - 29.0)), Color(0.02, 0.04, 0.36, 0.98), true)
	var gx := snappedf(x0, 48.0)
	if gx < x0:
		gx += 48.0
	while gx < x1 - 4.0:
		draw_line(Vector2(gx, y0 + 7.5), Vector2(gx, y1 - 2.0), Color(0.08, 0.12, 0.38, 0.85), 2.0)
		draw_circle(Vector2(gx + 6.0, y0 + 21.0), 1.6, Color(0.58, 0.62, 0.94, 0.85))
		gx += 48.0

func _draw_brittle_bridge_deck_segment(x0: float, x1: float, y0: float, y1: float) -> void:
	draw_rect(Rect2(x0, y0, x1 - x0, 7.0), Color(0.88, 0.32, 0.18, 0.98) if _brittle_cracking else Color(0.50, 0.42, 0.35, 0.98), true)
	draw_line(Vector2(x0, y0 + 1.0), Vector2(x1, y0 + 1.0), Color(0.85, 0.65, 0.40, 0.98), 2.0)
	draw_rect(Rect2(x0, y0 + 7.5, x1 - x0, (y1 - y0) - 7.5), Color(0.24, 0.18, 0.12, 0.98), true)
	draw_line(Vector2(x0 + 18, y0 + 2), Vector2(x0 + 36, y0 + 18), Color(0.08, 0.05, 0.03, 0.95), 2.5)
	draw_line(Vector2(x0 + 36, y0 + 18), Vector2(x0 + 52, y0 + 35), Color(0.08, 0.05, 0.03, 0.95), 2.2)
	draw_line(Vector2(x1 - 22, y0 + 3), Vector2(x1 - 38, y0 + 24), Color(0.08, 0.05, 0.03, 0.95), 2.5)
	draw_line(Vector2(x0, y0 + 2.0), Vector2(x1, y0 + 2.0), Color(1.0, 0.65, 0.20, 0.75), 1.5)

func _draw_broken_bridge_gap_edges(x0: float, x1: float, y0: float, y1: float) -> void:
	var h := y1 - y0
	draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x0 + 10, y0 + 5), Vector2(x0 + 4, y0 + 18), Vector2(x0 + 8, y0 + h), Vector2(x0, y0 + h)]), Color(0.32, 0.24, 0.16, 0.95))
	draw_colored_polygon(PackedVector2Array([Vector2(x1, y0), Vector2(x1 - 9, y0 + 6), Vector2(x1 - 4, y0 + 19), Vector2(x1 - 8, y0 + h), Vector2(x1, y0 + h)]), Color(0.32, 0.24, 0.16, 0.95))

func _draw_ladder_hatch_frame(x0: float, x1: float, y0: float, y1: float) -> void:
	draw_rect(Rect2(x0, y0, x1 - x0, 8.0), Color(0.96, 0.78, 0.22, 0.95), true)
	draw_rect(Rect2(x0, y0, x1 - x0, 8.0), Color(0.22, 0.14, 0.04, 0.95), false, 1.5)
	draw_rect(Rect2(x0 - 6.0, y0, 6.0, y1 - y0), Color(0.95, 0.76, 0.20, 0.95), true)
	draw_rect(Rect2(x1, y0, 6.0, y1 - y0), Color(0.95, 0.76, 0.20, 0.95), true)

func _draw_practice_column_details() -> void:
	var cx0 := 6350.0; var cx1 := 6442.0; var cy0 := 96.0; var cy1 := 372.0
	var cw := 92.0; var ch := 276.0; var mid := 6396.0
	var gold := Color(0.98, 0.80, 0.22, 0.98); var ghi := Color(1.0, 0.95, 0.64, 0.95)
	var gdk := Color(0.60, 0.41, 0.08, 0.96); var outl := Color(0.16, 0.12, 0.05, 0.95)
	var ndk := Color(0.08, 0.11, 0.22, 0.98)
	draw_rect(Rect2(cx0 + 4, cy0 + 4, cw - 8, ch - 8), ndk, true)
	draw_rect(Rect2(cx0 + 10, cy0 + 8, cw - 20, ch - 18), Color(0.13, 0.18, 0.34, 0.96), true)
	draw_rect(Rect2(mid - 8, cy0 + 10, 16, ch - 22), Color(0.22, 0.29, 0.52, 0.94), true)
	draw_line(Vector2(mid - 8, cy0 + 10), Vector2(mid - 8, cy1 - 12), ndk, 1.5)
	draw_line(Vector2(mid + 8, cy0 + 10), Vector2(mid + 8, cy1 - 12), ndk, 1.5)
	var bay_h := (ch - 30.0) / 4.0
	for bi in range(4):
		var by0 := cy0 + 14.0 + float(bi) * bay_h
		var by1 := by0 + bay_h
		for p in [[Vector2(cx0 + 12, by0 + 4), Vector2(cx1 - 12, by1 - 4)], [Vector2(cx1 - 12, by0 + 4), Vector2(cx0 + 12, by1 - 4)]]:
			draw_line(p[0], p[1], gdk, 4.2)
			draw_line(p[0], p[1], gold, 2.2)
		var arch := PackedVector2Array([Vector2(cx0 + 10, by0 + 18), Vector2(cx0 + 20, by0 + 7), Vector2(mid, by0 + 3), Vector2(cx1 - 20, by0 + 7), Vector2(cx1 - 10, by0 + 18)])
		draw_polyline(arch, gdk, 4.0, true)
		draw_polyline(arch, gold, 2.2, true)
		draw_polyline(arch, ghi, 1.0, true)
		draw_circle(Vector2(mid, (by0 + by1) * 0.5), 4.2, gdk)
		draw_circle(Vector2(mid, (by0 + by1) * 0.5), 2.6, ghi)
		if bi > 0:
			draw_rect(Rect2(cx0 + 4, by0 - 4, cw - 8, 8), gold, true)
			draw_line(Vector2(cx0 + 4, by0 - 3), Vector2(cx1 - 4, by0 - 3), ghi, 1.4)
			draw_line(Vector2(cx0 + 4, by0 + 3.5), Vector2(cx1 - 4, by0 + 3.5), gdk, 1.6)
			draw_rect(Rect2(cx0 + 4, by0 - 4, cw - 8, 8), outl, false, 1.2)
			for rx in [cx0 + 14.0, mid, cx1 - 14.0]:
				draw_circle(Vector2(rx, by0), 1.6, outl)
	for sx in [cx0, cx1 - 10.0]:
		draw_rect(Rect2(sx, cy0 + 4, 10, ch - 12), gold, true)
		draw_line(Vector2(sx + 1.5, cy0 + 5), Vector2(sx + 1.5, cy1 - 9), ghi, 2.0)
		draw_line(Vector2(sx + 8.5, cy0 + 5), Vector2(sx + 8.5, cy1 - 9), gdk, 2.0)
		draw_rect(Rect2(sx, cy0 + 4, 10, ch - 12), outl, false, 1.3)
	for ti in range(1, 5):
		var ty := cy0 + float(ti) * 56.0
		draw_circle(Vector2(cx0 + 5, ty), 1.5, outl)
		draw_circle(Vector2(cx1 - 5, ty), 1.5, outl)
		draw_rect(Rect2(cx1 - 2, ty - 24, 4, 18), Color(0.35, 0.92, 1.0, 0.92), true)
	draw_rect(Rect2(cx0 - 8, cy1 - 14, cw + 16, 14), ndk, true)
	draw_rect(Rect2(cx0 - 6, cy1 - 14, cw + 12, 5), gold, true)
	draw_line(Vector2(cx0 - 5, cy1 - 13), Vector2(cx1 + 5, cy1 - 13), ghi, 1.4)
	draw_rect(Rect2(cx0 - 8, cy1 - 14, cw + 16, 14), outl, false, 1.5)
	for bo in [-36.0, -18.0, 18.0, 36.0]:
		draw_circle(Vector2(mid + bo, cy1 - 5), 2.0, ghi)
		draw_circle(Vector2(mid + bo, cy1 - 5), 0.9, outl)
	draw_colored_polygon(PackedVector2Array([Vector2(cx0 - 8, cy0 + 4), Vector2(cx0 + 4, cy0 + 4), Vector2(cx0 + 4, cy0 + 20)]), gdk)
	draw_colored_polygon(PackedVector2Array([Vector2(cx1 + 8, cy0 + 4), Vector2(cx1 - 4, cy0 + 4), Vector2(cx1 - 4, cy0 + 20)]), gdk)
	draw_rect(Rect2(cx0 - 8, cy0 - 4, cw + 16, 9), gold, true)
	draw_line(Vector2(cx0 - 6, cy0 - 2.5), Vector2(cx1 + 6, cy0 - 2.5), ghi, 1.6)
	draw_line(Vector2(cx0 - 6, cy0 + 3.5), Vector2(cx1 + 6, cy0 + 3.5), gdk, 1.5)
	draw_rect(Rect2(cx0 - 8, cy0 - 4, cw + 16, 9), outl, false, 1.6)
	for lx in [cx0 - 4.0, cx1 + 4.0]:
		draw_circle(Vector2(lx, cy0 - 7), 3.0, Color(1.0, 0.96, 0.65, 0.96))
		draw_circle(Vector2(lx, cy0 - 7), 6.0, Color(1.0, 0.72, 0.18, 0.35))

func _draw_golden_arch_platforms() -> void:
	_draw_golden_dragon_arch_upright(6510.0, 6546.0, 96.0, 372.0)
	for bx in [6720.0, 6870.0, 7080.0]:
		_draw_golden_dragon_arch_bracket(bx, bx + 36.0, 306.0, 372.0)

func _draw_golden_dragon_arch_upright(x0: float, x1: float, y0: float, y1: float) -> void:
	var w := x1 - x0; var h := y1 - y0
	draw_rect(Rect2(x0 + 4, y0 + 8, w - 8, h - 16), Color(0.18, 0.15, 0.08, 0.96), true)
	draw_rect(Rect2(x0 + 2, y0 + 6, 4, h - 12), Color(1.0, 0.82, 0.22, 0.98), true)
	draw_rect(Rect2(x1 - 6, y0 + 6, 4, h - 12), Color(1.0, 0.82, 0.22, 0.98), true)
	var cy := y0 + 10.0
	var alt := false
	while cy < y1 - 20.0:
		var ny := minf(cy + 32.0, y1 - 10.0)
		draw_line(Vector2(x0 + 4 if alt else x1 - 4, cy), Vector2(x1 - 4 if alt else x0 + 4, ny), Color(0.92, 0.72, 0.18, 0.90), 2.2)
		cy += 32.0
		alt = !alt
	var py := y0 + 16.0
	while py < y1 - 18.0:
		draw_rect(Rect2(x0 - 2, py, 4, 18), Color(0.35, 0.92, 1.0, 0.92), true)
		py += 36.0
	draw_rect(Rect2(x0 - 3, y0, w + 6, 8), Color(1.0, 0.85, 0.28, 0.98), true)
	draw_circle(Vector2(x0 + w * 0.5, y0 - 4), 5.0, Color(1.0, 0.95, 0.5, 0.98))
	draw_circle(Vector2(x0 + w * 0.5, y0 - 4), 9.0, Color(1.0, 0.65, 0.15, 0.45))
	draw_rect(Rect2(x0 - 4, y1 - 8, w + 8, 8), Color(0.95, 0.78, 0.20, 0.98), true)
	draw_line(Vector2(x0 - 4, y1 - 8), Vector2(x1 + 4, y1 - 8), Color(1.0, 0.92, 0.5, 0.95), 1.5)

func _draw_golden_dragon_arch_bracket(x0: float, x1: float, y0: float, y1: float) -> void:
	var w := x1 - x0; var h := y1 - y0; var mx := x0 + w * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0, y1), Vector2(x0 + 3, y0 + 14), Vector2(mx, y0 + 4), Vector2(x1 - 3, y0 + 14), Vector2(x1, y1),
		Vector2(x1 - 5, y1), Vector2(x1 - 7, y0 + 18), Vector2(mx, y0 + 10), Vector2(x0 + 7, y0 + 18), Vector2(x0 + 5, y1)
	]), Color(1.0, 0.82, 0.22, 0.98))
	draw_rect(Rect2(x0 + 6, y0 + 18, w - 12, h - 22), Color(0.18, 0.15, 0.10, 0.90), true)
	draw_line(Vector2(x0 + 7, y0 + 22), Vector2(x1 - 7, y1 - 4), Color(0.88, 0.68, 0.16, 0.92), 2.0)
	draw_line(Vector2(x1 - 7, y0 + 22), Vector2(x0 + 7, y1 - 4), Color(0.88, 0.68, 0.16, 0.92), 2.0)
	draw_rect(Rect2(x0 - 3, y0, w + 6, 6), Color(1.0, 0.86, 0.25, 0.98), true)
	draw_line(Vector2(x0 - 2, y0 + 1), Vector2(x1 + 2, y0 + 1), Color(1.0, 0.98, 0.70, 0.98), 1.5)
	draw_line(Vector2(x0 - 3, y0 + 6), Vector2(x1 + 3, y0 + 6), Color(0.35, 0.22, 0.05, 0.95), 1.5)
	draw_circle(Vector2(x0 + 2, y0 + 3), 1.5, Color(0.35, 0.22, 0.05))
	draw_circle(Vector2(x1 - 2, y0 + 3), 1.5, Color(0.35, 0.22, 0.05))
	draw_circle(Vector2(mx, y0 - 3), 3.5, Color(1.0, 0.96, 0.60, 0.98))
	draw_circle(Vector2(mx, y0 - 3), 7.5, Color(1.0, 0.68, 0.15, 0.40))

func _draw_collapsed_girder_pillar3() -> void:
	var gx0 := 7456.0; var gx1 := 7548.0; var gy0 := 804.0; var gy1 := 830.0
	var gw := 92.0; var gh := 26.0; var mid := gx0 + 46.0
	draw_rect(Rect2(gx0, gy0, gw, gh), Color(0.18, 0.20, 0.28, 0.98), true)
	draw_rect(Rect2(gx0, gy0, gw, 4.0), Color(0.85, 0.72, 0.30, 0.95), true)
	draw_line(Vector2(gx0, gy1), Vector2(gx1, gy1), Color(0.08, 0.10, 0.18, 0.98), 2.0)
	for l in [[Vector2(gx0 + 8, gy0 + 4), Vector2(mid, gy1 - 2)], [Vector2(mid, gy1 - 2), Vector2(gx1 - 8, gy0 + 4)], [Vector2(mid, gy0 + 4), Vector2(gx0 + 8, gy1 - 2)], [Vector2(gx1 - 8, gy1 - 2), Vector2(mid, gy0 + 4)]]:
		draw_line(l[0], l[1], Color(0.10, 0.12, 0.18, 0.9), 2.2)
	draw_circle(Vector2(gx0 + 6, gy0 + 13), 2.8, Color(0.4, 0.85, 1.0, 0.85))
	draw_circle(Vector2(gx1 - 6, gy0 + 13), 2.8, Color(1.0, 0.65, 0.2, 0.85))

func _draw_tech_river_pillars() -> void:
	if not TEX_PILLAR:
		return
	for p in PILLARS:
		var px: float = p[0]; var pw: float = p[1]; var ptop: float = p[2]; var pbot: float = p[3]
		var mid_h := maxf(10.0, (pbot - ptop) - 112.0)
		draw_texture_rect_region(TEX_PILLAR, Rect2(px, ptop, pw, 38.0), Rect2(0, 0, 485, 150), Color.WHITE)
		draw_texture_rect_region(TEX_PILLAR, Rect2(px, ptop + 38.0, pw, mid_h), Rect2(0, 150, 485, 550), Color.WHITE)
		draw_texture_rect_region(TEX_PILLAR, Rect2(px, pbot - 74.0, pw, 80.0), Rect2(0, 700, 485, 324), Color.WHITE)
		var mx := px + pw * 0.5
		draw_line(Vector2(mx, ptop + 16), Vector2(mx, pbot - 14), Color(0.25, 0.85, 1.0, 0.35), 8.0)
		draw_line(Vector2(mx, ptop + 20), Vector2(mx, pbot - 18), Color(0.85, 0.98, 1.0, 0.65), 2.5)
		if p[4]:
			draw_rect(Rect2(px + 4, ptop, pw - 8, 5), Color(1.0, 0.88, 0.28, 0.98), true)
			draw_line(Vector2(px + 4, ptop + 5), Vector2(px + pw - 4, ptop + 5), Color(0.24, 0.16, 0.04, 0.90), 1.5)
		_draw_custom_ellipse(Vector2(mx, pbot + 2), pw * 0.58, 5.0, Color(0.72, 0.92, 1.0, 0.75))
		_draw_custom_ellipse(Vector2(mx, pbot + 4), pw * 0.78, 3.5, Color(0.35, 0.70, 0.95, 0.45))

func _draw_custom_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(16):
		var ang := float(i) * TAU / 16.0
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	draw_colored_polygon(pts, col)

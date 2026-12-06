@tool
extends Node2D
class_name DanangR09CoastalProps

## Bối cảnh mặt sàn đường kè đá, đá chắn sóng & cây cỏ ven biển cho Room 9 (Boss iPhone 6).
const PROPS_ART := preload("res://scenes/levels/danang_coastal/mechanics/coastal_props_art.gd")

@export var origin_x: float = 4224.0:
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
	if int(_t * 6.0) != int((_t - delta) * 6.0):
		queue_redraw()

func _draw() -> void:
	var ox := origin_x
	var fy := 552.0
	PROPS_ART.draw_rocky_strata_band(self, ox, 1728.0, fy, 600.0, false, 4, 1)
	for r in [
		[42.0, 48.0, 36.0, Color(0.25, 0.29, 0.35)], [82.0, 56.0, 24.0, Color(0.20, 0.23, 0.28)], [128.0, 38.0, 18.0, Color(0.28, 0.33, 0.40)],
		[1560.0, 64.0, 42.0, Color(0.22, 0.26, 0.32)], [1618.0, 52.0, 28.0, Color(0.27, 0.32, 0.38)], [1664.0, 44.0, 20.0, Color(0.18, 0.22, 0.27)],
	]:
		_draw_single_rock(ox + float(r[0]), fy, float(r[1]), float(r[2]), r[3])
	for px_v in [220.0, 520.0, 1180.0, 1460.0]:
		var px := ox + float(px_v)
		draw_rect(Rect2(px - 5.0, fy - 12.0, 10.0, 24.0), Color(0.22, 0.26, 0.32), true)
		draw_rect(Rect2(px - 5.0, fy - 12.0, 10.0, 4.0), Color(0.85, 0.65, 0.18), true)
		draw_rect(Rect2(px - 5.0, fy - 12.0, 10.0, 24.0), Color(0.40, 0.48, 0.58), false, 1.2)
	for pb in [[60.0, -6.0, 1.1], [115.0, -4.0, 0.85], [1545.0, -8.0, 1.0], [1640.0, -5.0, 1.15]]:
		_draw_palm_bush(ox + float(pb[0]), fy + float(pb[1]), float(pb[2]))
	for gt in [[95.0, 1.0], [145.0, 0.8], [235.0, 0.9], [505.0, 0.75], [1165.0, 0.85], [1475.0, 0.9], [1595.0, 1.1], [1680.0, 0.8]]:
		_draw_grass_tuft(ox + float(gt[0]), fy - 2.0, float(gt[1]))

func _draw_single_rock(rx: float, fy: float, rw: float, rh: float, col: Color) -> void:
	var ty := fy - rh * 0.45
	var by := fy + rh * 0.55
	draw_colored_polygon(PackedVector2Array([
		Vector2(rx - rw * 0.5, by), Vector2(rx - rw * 0.42, ty + rh * 0.3), Vector2(rx - rw * 0.15, ty),
		Vector2(rx + rw * 0.25, ty + rh * 0.1), Vector2(rx + rw * 0.5, by - rh * 0.1), Vector2(rx + rw * 0.45, by),
	]), col)
	draw_line(Vector2(rx - rw * 0.15, ty), Vector2(rx + rw * 0.25, ty + rh * 0.1), Color(0.6, 0.72, 0.85, 0.8), 2.0)
	draw_line(Vector2(rx - rw * 0.42, ty + rh * 0.3), Vector2(rx - rw * 0.15, ty), Color(0.45, 0.55, 0.68, 0.7), 1.5)

func _draw_palm_bush(pos_x: float, pos_y: float, scl: float) -> void:
	var angles := [-0.85, -0.55, -0.25, 0.1, 0.45, 0.75]
	for i in range(angles.size()):
		var ang: float = angles[i] + sin(_t * 2.0 + float(i) * 0.7) * 0.08
		var ll := (30.0 + fmod(float(i * 7), 12.0)) * scl
		var end_pt := Vector2(pos_x + sin(ang) * ll, pos_y - cos(ang) * ll)
		var mid_pt := Vector2(pos_x + sin(ang * 0.7) * (ll * 0.55), pos_y - cos(ang * 0.7) * (ll * 0.55))
		draw_line(Vector2(pos_x, pos_y), mid_pt, Color(0.12, 0.38, 0.18, 0.95), 3.2 * scl)
		draw_line(mid_pt, end_pt, Color(0.20, 0.58, 0.26, 0.95), 2.4 * scl)
		var norm := Vector2(-cos(ang), -sin(ang)).normalized() * (5.5 * scl)
		draw_line(mid_pt - norm, mid_pt + norm, Color(0.38, 0.82, 0.35, 0.95), 1.8 * scl)
		draw_circle(end_pt, 2.0 * scl, Color(0.38, 0.82, 0.35, 0.95))

func _draw_grass_tuft(pos_x: float, pos_y: float, scl: float) -> void:
	for k in range(5):
		var ang := -0.55 + float(k) * 0.28 + sin(_t * 3.0 + float(k)) * 0.06
		var bh := (14.0 + fmod(float(k * 5), 8.0)) * scl
		var tip := Vector2(pos_x + sin(ang) * (bh * 0.6), pos_y - cos(ang) * bh)
		draw_line(Vector2(pos_x + (float(k) - 2.0) * 2.5, pos_y), tip, Color(0.25, 0.65, 0.32, 0.95), 1.8 * scl)
		draw_circle(tip, 1.2 * scl, Color(0.50, 0.88, 0.42, 0.95))

@tool
extends RefCounted
class_name CoastalPropsArt

## Shared procedural stone dike / strata renderer used by Danang R08 & R09 coastal rooms.
static func draw_rocky_strata_band(canvas: CanvasItem, x_start: float, width: float, y_top: float, y_bot: float, wet: bool = false, moss_stride: int = 5, moss_rem: int = 2) -> void:
	var h := maxf(16.0, y_bot - y_top)
	canvas.draw_rect(Rect2(x_start, y_top, width, h), Color(0.08, 0.12, 0.17, 0.98) if wet else Color(0.11, 0.13, 0.17, 0.98), true)
	if h > 30.0:
		var sub_x := x_start
		var sub_idx := 0
		while sub_x < x_start + width:
			var sw := clampf(38.0 + fmod(float(sub_idx * 23 + 11), 24.0), 28.0, x_start + width - sub_x)
			var sc := Color(0.16, 0.19, 0.24, 0.96) if (sub_idx % 2 == 0) else Color(0.13, 0.16, 0.21, 0.96)
			canvas.draw_rect(Rect2(sub_x + 2.0, y_top + 20.0, maxf(4.0, sw - 4.0), h - 24.0), sc, true)
			canvas.draw_line(Vector2(sub_x, y_top + 19.0), Vector2(sub_x, y_bot - 2.0), Color(0.06, 0.08, 0.11, 0.92), 2.0)
			sub_x += sw
			sub_idx += 1
	canvas.draw_line(Vector2(x_start, y_bot - 1.5), Vector2(x_start + width, y_bot - 1.5), Color(0.05, 0.07, 0.10, 0.94), 2.5)
	var cx := x_start
	var idx := 0
	var rim_c := Color(0.46, 0.54, 0.64, 0.72) if wet else Color(0.52, 0.62, 0.74, 0.74)
	while cx < x_start + width:
		var sw := clampf(26.0 + fmod(float(idx * 17 + 7), 22.0), 22.0, x_start + width - cx)
		var sh := minf(h - 5.0, 13.0 + fmod(float(idx * 13), 6.0))
		var cs := Color(0.25, 0.29, 0.35) if (idx % 3 == 0) else (Color(0.20, 0.23, 0.28) if (idx % 3 == 1) else Color(0.30, 0.33, 0.38))
		if wet:
			cs = cs.lerp(Color(0.12, 0.24, 0.34), 0.45)
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(cx + 1.0, y_top), Vector2(cx + sw - 1.0, y_top),
			Vector2(cx + sw - 2.0, y_top + sh), Vector2(cx + sw * 0.5, y_top + sh + 2.0), Vector2(cx + 2.0, y_top + sh - 1.0),
		]), cs)
		canvas.draw_line(Vector2(cx + 2.0, y_top + 1.0), Vector2(cx + sw - 2.0, y_top + 1.0), rim_c, 1.6)
		canvas.draw_line(Vector2(cx, y_top), Vector2(cx + 2.0, y_top + sh + 2.0), Color(0.06, 0.08, 0.11, 0.9), 1.5)
		if wet or (idx % moss_stride == moss_rem):
			canvas.draw_line(Vector2(cx + 4.0, y_top + 2.0), Vector2(cx + 15.0, y_top + 2.0), Color(0.18, 0.40, 0.32, 0.68), 2.0)
		cx += sw
		idx += 1

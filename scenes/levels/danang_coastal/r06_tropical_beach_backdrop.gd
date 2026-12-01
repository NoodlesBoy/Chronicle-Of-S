@tool
extends Node2D
class_name R06TropicalBeachBackdrop

## Khung cảnh nền bãi biển nhiệt đới đầy nắng với hiệu ứng Parallax nhiều lớp:
## Bầu trời xanh rực rỡ, mặt trời chói chang + tia nắng, mây trôi, đảo xa,
## đại dương ngọc lam lấp lánh và hàng dừa ven bờ.

@export var level_width: float = 8400.0
@export var sky_top_y: float = -260.0
@export var horizon_y: float = 460.0
@export var bottom_y: float = 820.0

var _time: float = 0.0
var _redraw_accum: float = 0.0
var _sky_layer: _SkyLayerDraw = null
var _ocean_layer: _OceanLayerDraw = null
var _palms_layer: _FarPalmsDraw = null


func _ready() -> void:
	_build_parallax_layers()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_redraw_accum += delta
	var interval := 0.066 if OS.has_feature("web") else 0.05
	if _redraw_accum < interval:
		return
	_redraw_accum = 0.0
	if is_instance_valid(_sky_layer):
		_sky_layer.anim_time = _time
		_sky_layer.queue_redraw()
	if is_instance_valid(_ocean_layer):
		_ocean_layer.anim_time = _time
		_ocean_layer.queue_redraw()
	if is_instance_valid(_palms_layer):
		_palms_layer.anim_time = _time
		_palms_layer.queue_redraw()


func _build_parallax_layers() -> void:
	for child in get_children():
		child.queue_free()

	var p_sky := Parallax2D.new()
	p_sky.name = "SkyParallax"
	p_sky.scroll_scale = Vector2(0.06, 0.04)
	p_sky.z_index = -30
	add_child(p_sky)
	_sky_layer = _SkyLayerDraw.new()
	_sky_layer.level_width = level_width
	_sky_layer.sky_top_y = sky_top_y
	_sky_layer.horizon_y = horizon_y
	p_sky.add_child(_sky_layer)

	var p_ocean := Parallax2D.new()
	p_ocean.name = "OceanParallax"
	p_ocean.scroll_scale = Vector2(0.24, 0.10)
	p_ocean.z_index = -25
	add_child(p_ocean)
	_ocean_layer = _OceanLayerDraw.new()
	_ocean_layer.level_width = level_width
	_ocean_layer.horizon_y = horizon_y
	_ocean_layer.bottom_y = bottom_y
	p_ocean.add_child(_ocean_layer)

	var p_palms := Parallax2D.new()
	p_palms.name = "FarPalmsParallax"
	p_palms.scroll_scale = Vector2(0.45, 0.16)
	p_palms.z_index = -20
	add_child(p_palms)
	_palms_layer = _FarPalmsDraw.new()
	_palms_layer.level_width = level_width
	_palms_layer.horizon_y = horizon_y
	p_palms.add_child(_palms_layer)


static func _visible_x_range(node: CanvasItem, margin: float) -> Vector2:
	if Engine.is_editor_hint():
		return Vector2(-1e9, 1e9)
	var vp := node.get_viewport()
	if vp == null:
		return Vector2(-1e9, 1e9)
	var rect := vp.get_visible_rect()
	var inv := node.get_global_transform_with_canvas().affine_inverse()
	var x0 := (inv * rect.position).x
	var x1 := (inv * (rect.position + Vector2(rect.size.x, 0.0))).x
	return Vector2(minf(x0, x1) - margin, maxf(x0, x1) + margin)


class _SkyLayerDraw extends Node2D:
	const CLOUD_XS := [160.0, 520.0, 940.0, 1380.0, 1820.0, 2240.0, 2680.0, 3150.0, 3620.0, 4100.0, 4600.0, 5100.0]
	const ISLAND_XS := [280.0, 1420.0, 2550.0, 3700.0]
	var level_width: float = 4200.0
	var sky_top_y: float = -260.0
	var horizon_y: float = 460.0
	var anim_time: float = 0.0

	func _draw() -> void:
		var span := level_width + 600.0
		var x0 := -300.0
		var vis := R06TropicalBeachBackdrop._visible_x_range(self, 160.0)
		var min_x := vis.x
		var max_x := vis.y
		# Sky vertical gradient bands
		var band3_top := sky_top_y + 440.0
		var band4_top := horizon_y - 100.0
		var rx0 := maxf(x0, min_x)
		var rx1 := minf(x0 + span, max_x)
		var rspan := maxf(0.0, rx1 - rx0)
		if rspan > 0.0:
			draw_rect(Rect2(rx0, sky_top_y, rspan, 240.0), Color(0.11, 0.56, 0.94, 1.0), true)
			draw_rect(Rect2(rx0, sky_top_y + 240.0, rspan, 200.0), Color(0.28, 0.74, 0.98, 1.0), true)
			draw_rect(Rect2(rx0, band3_top, rspan, maxf(180.0, band4_top - band3_top + 4.0)), Color(0.58, 0.88, 0.99, 1.0), true)
			draw_rect(Rect2(rx0, band4_top, rspan, 120.0), Color(0.95, 0.96, 0.82, 1.0), true)

		# Radiant tropical sun
		var sun_pos := Vector2(680.0, 58.0)
		if sun_pos.x + 600.0 >= min_x and sun_pos.x - 600.0 <= max_x:
			draw_circle(sun_pos, 150.0, Color(1.0, 0.95, 0.65, 0.14))
			draw_circle(sun_pos, 96.0, Color(1.0, 0.94, 0.58, 0.28))
			draw_circle(sun_pos, 56.0, Color(1.0, 0.96, 0.78, 0.95))
			draw_circle(sun_pos, 44.0, Color(1.0, 0.99, 0.92, 1.0))

			# Rotating sunbeams
			for i in range(8):
				var ang := anim_time * 0.07 + float(i) * (TAU / 8.0)
				var dir := Vector2(cos(ang), sin(ang))
				var perp := Vector2(-dir.y, dir.x)
				var p1 := sun_pos + dir * 64.0 - perp * 12.0
				var p2 := sun_pos + dir * 64.0 + perp * 12.0
				var p3 := sun_pos + dir * 560.0 + perp * 58.0
				var p4 := sun_pos + dir * 560.0 - perp * 58.0
				draw_colored_polygon(PackedVector2Array([p1, p2, p3, p4]), Color(1.0, 0.97, 0.78, 0.07))

		# Fluffy drifting clouds
		for idx in range(CLOUD_XS.size()):
			var cx := fposmod(CLOUD_XS[idx] + anim_time * (8.0 + float(idx % 3) * 3.0), span) + x0
			if cx + 90.0 < min_x or cx - 90.0 > max_x:
				continue
			var cy := 70.0 + float((idx * 47) % 150)
			var s := 0.85 + float(idx % 3) * 0.25
			_draw_cloud(Vector2(cx, cy), s)

		# Distant tropical island silhouettes on horizon
		for island_x in ISLAND_XS:
			if island_x + 520.0 < min_x or island_x > max_x:
				continue
			var island_pts := PackedVector2Array([
				Vector2(island_x, horizon_y), Vector2(island_x + 120.0, horizon_y - 54.0),
				Vector2(island_x + 250.0, horizon_y - 78.0),
				Vector2(island_x + 390.0, horizon_y - 38.0), Vector2(island_x + 520.0, horizon_y)
			])
			draw_colored_polygon(island_pts, Color(0.24, 0.62, 0.72, 0.52))

	func _draw_cloud(pos: Vector2, s: float) -> void:
		var c_main := Color(1.0, 1.0, 1.0, 0.88)
		var c_soft := Color(0.95, 0.98, 1.0, 0.60)
		draw_circle(pos + Vector2(-28.0, 8.0) * s, 22.0 * s, c_soft)
		draw_circle(pos + Vector2(28.0, 10.0) * s, 20.0 * s, c_soft)
		draw_circle(pos, 28.0 * s, c_main)
		draw_circle(pos + Vector2(-18.0, 4.0) * s, 20.0 * s, c_main)
		draw_circle(pos + Vector2(20.0, 5.0) * s, 19.0 * s, c_main)


class _OceanLayerDraw extends Node2D:
	var level_width: float = 4200.0
	var horizon_y: float = 460.0
	var bottom_y: float = 820.0
	var anim_time: float = 0.0

	func _draw() -> void:
		var span := level_width + 800.0
		var x0 := -400.0
		var vis := R06TropicalBeachBackdrop._visible_x_range(self, 140.0)
		var rx0 := maxf(x0, vis.x)
		var rx1 := minf(x0 + span, vis.y)
		var rspan := maxf(0.0, rx1 - rx0)
		if rspan <= 0.0:
			return
		# Deep turquoise to bright shallow aqua bands
		draw_rect(Rect2(rx0, horizon_y, rspan, 65.0), Color(0.04, 0.48, 0.74, 1.0), true)
		draw_rect(Rect2(rx0, horizon_y + 65.0, rspan, 85.0), Color(0.06, 0.62, 0.80, 1.0), true)
		draw_rect(Rect2(rx0, horizon_y + 150.0, rspan, bottom_y - (horizon_y + 150.0)), Color(0.12, 0.76, 0.84, 1.0), true)

		# Horizon shimmer line
		draw_line(Vector2(rx0, horizon_y + 1.0), Vector2(rx1, horizon_y + 1.0), Color(0.85, 0.98, 1.0, 0.70), 2.0)

		# Sparkling sunlight glints & wave crests (culled to visible viewport span)
		for row in range(6):
			var wy := horizon_y + 18.0 + float(row) * 28.0
			var step_x := 88.0 + float(row) * 18.0
			var drift := sin(anim_time * 1.4 + float(row)) * 18.0
			var wx := x0 + float((row * 53) % 70)
			if wx < rx0 - 60.0:
				wx += floorf((rx0 - 60.0 - wx) / step_x) * step_x
			while wx < rx1 + 60.0 and wx < x0 + span:
				var len_w := 24.0 + float((int(wx) * 7) % 20)
				var alpha := 0.30 + 0.25 * sin(anim_time * 2.5 + wx * 0.02)
				draw_line(Vector2(wx + drift, wy), Vector2(wx + drift + len_w, wy), Color(0.92, 0.99, 1.0, clampf(alpha, 0.12, 0.65)), 2.2)
				wx += step_x


class _FarPalmsDraw extends Node2D:
	const CLUSTERS := [120.0, 460.0, 880.0, 1340.0, 1780.0, 2180.0, 2600.0, 3080.0, 3540.0, 3980.0, 4420.0]
	var level_width: float = 4200.0
	var horizon_y: float = 460.0
	var anim_time: float = 0.0

	func _draw() -> void:
		var vis := R06TropicalBeachBackdrop._visible_x_range(self, 160.0)
		var min_x := vis.x
		var max_x := vis.y
		# Distant lush headlands & swaying palm silhouettes
		for idx in range(CLUSTERS.size()):
			var bx: float = CLUSTERS[idx]
			if bx < min_x or bx > max_x:
				continue
			var by: float = horizon_y + 92.0
			var sway := sin(anim_time * 1.5 + float(idx) * 0.9) * 5.0
			var h := 95.0 + float((idx * 23) % 40)
			var lean := -18.0 if idx % 2 == 0 else 20.0
			var top := Vector2(bx + lean + sway, by - h)
			draw_line(Vector2(bx, by), top, Color(0.14, 0.36, 0.34, 0.72), 7.0)
			for f in range(5):
				var ang := -PI * 0.85 + float(f) * 0.45 + sway * 0.015
				var tip := top + Vector2(cos(ang), sin(ang) * 0.55) * 44.0
				draw_line(top, tip, Color(0.12, 0.44, 0.36, 0.78), 4.0)

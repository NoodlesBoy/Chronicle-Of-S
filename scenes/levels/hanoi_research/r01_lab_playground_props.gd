@tool
extends Node2D

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

## Vẽ hệ thống cáp treo trần, dầm đỡ chữ I, lan can an toàn và máy móc thí nghiệm
## gắn trực tiếp vào các Platform & Bệ đỡ trong phòng R01 để tạo không gian Phòng Thí Nghiệm chân thực.

@export var ceiling_y: float = 400.0:
	set(value):
		ceiling_y = value
		queue_redraw()

@export var floor_y: float = 1140.0:
	set(value):
		floor_y = value
		queue_redraw()

@export var show_suspension_cables: bool = true:
	set(value):
		show_suspension_cables = value
		queue_redraw()

@export var show_lab_equipment: bool = true:
	set(value):
		show_lab_equipment = value
		queue_redraw()

var _pulse_time: float = 0.0
var _redraw_accum: float = 0.0
var _cached_platforms: Array[Dictionary] = []
var _platforms_cached := false

func _ready() -> void:
	_rebuild_platform_cache()
	queue_redraw()

func _rebuild_platform_cache() -> void:
	_cached_platforms.clear()
	var parent_zone := get_parent()
	if parent_zone == null:
		return
	for child in parent_zone.get_children():
		if child == self or not (child is StaticBody2D):
			continue
		if not ("size" in child):
			continue
		var p_size: Vector2 = child.get("size")
		if p_size.x < 80.0 or p_size.y > 60.0:
			continue
		var is_moving := "move_offset" in child
		_cached_platforms.append({
			"node": child,
			"pos": (child as Node2D).position,
			"size": p_size,
			"is_moving": is_moving,
			"move_offset": child.get("move_offset") if is_moving else Vector2.ZERO
		})
	_platforms_cached = true

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_pulse_time += dt
	_redraw_accum += dt
	var step := 0.14 if OS.has_feature("web") else 0.05
	if _redraw_accum >= step:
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
	var parent_zone := get_parent()
	if parent_zone == null:
		return
	if Engine.is_editor_hint() or not _platforms_cached:
		_rebuild_platform_cache()

	var vis := _get_visible_x_range(360.0)
	var min_x := vis.x
	var max_x := vis.y
	var pulse: float = 0.72 + 0.28 * sin(_pulse_time * 3.2)

	# 1. Vẽ cáp treo, chân chống chữ I và lan can bảo hộ cho từng Platform tĩnh trong R01
	if show_suspension_cables:
		for item in _cached_platforms:
			if not item["is_moving"]:
				var px: float = item["pos"].x
				var half_w: float = item["size"].x * 0.5
				if px + half_w < min_x or px - half_w > max_x:
					continue
				_draw_platform_lab_rigging(item["pos"], item["size"], pulse)

	# 2. Vẽ các cụm thiết bị phòng thí nghiệm và trạm máy chủ trên các bệ chính (đã bỏ biển báo Sector)
	if show_lab_equipment:
		_draw_podium_lab_stations(pulse)

func _draw_moving_platform_rail(center_pos: Vector2, offset: Vector2, pulse: float) -> void:
	var half_offset: Vector2 = offset * 0.5
	var start_pos: Vector2 = center_pos - half_offset
	var end_pos: Vector2 = center_pos + half_offset
	var rail_col := Color(0.10, 0.18, 0.28, 0.92)
	var glow_col := Color(0.32, 0.92, 1.0, 0.72 * pulse)
	draw_line(start_pos, end_pos, rail_col, 8.0)
	draw_line(start_pos, end_pos, glow_col, 2.0)
	for pt in [start_pos, end_pos]:
		SURFACE_ART.plate(self, Rect2(pt.x - 8.0, pt.y - 8.0, 16.0, 16.0), Color(0.14, 0.22, 0.34, 0.96))
		draw_circle(pt, 4.0, Color(1.0, 0.82, 0.28, 0.95 * pulse))

func _draw_platform_lab_rigging(p_pos: Vector2, p_size: Vector2, pulse: float) -> void:
	var half_w: float = p_size.x * 0.5
	var half_h: float = p_size.y * 0.5
	var left_x: float = p_pos.x - half_w
	var right_x: float = p_pos.x + half_w
	var top_y: float = p_pos.y - half_h
	var bot_y: float = p_pos.y + half_h

	var strut_col := Color(0.32, 0.45, 0.56, 0.92)
	var cable_col := Color(0.42, 0.64, 0.78, 0.72)
	var neon_col := Color(0.22, 0.64, 0.86, 0.85 * pulse)

	# Dầm thép đỡ bên dưới mặt sàn (Under-truss girder)
	SURFACE_ART.plate(self, Rect2(left_x + 8.0, bot_y, p_size.x - 16.0, 8.0), strut_col)
	draw_line(Vector2(left_x + 12.0, bot_y + 4.0), Vector2(right_x - 12.0, bot_y + 4.0), neon_col, 1.5)

	# Nếu Platform ở tầng thấp (gần sàn chính <= 150px) VÀ không nằm trên vực không đáy (x = 236..3220): Vẽ chân trụ thép chống xuống sàn
	var over_bio_abyss: bool = p_pos.x > 236.0 and p_pos.x < 3220.0
	var dist_to_floor: float = floor_y - bot_y
	if not over_bio_abyss and dist_to_floor > 20.0 and dist_to_floor <= 155.0:
		for side in [-1.0, 1.0]:
			var sx: float = p_pos.x + side * (half_w - 26.0)
			SURFACE_ART.plate(self, Rect2(sx - 5.0, bot_y + 6.0, 10.0, dist_to_floor - 6.0), strut_col)
			draw_line(Vector2(sx, bot_y + 8.0), Vector2(sx, floor_y - 4.0), Color(0.22, 0.62, 0.82, 0.45), 1.5)
			# Chân đế bắt vít xuống sàn
			SURFACE_ART.plate(self, Rect2(sx - 14.0, floor_y - 8.0, 28.0, 8.0), Color(0.12, 0.20, 0.30, 0.95))
	else:
		# Nếu Platform ở tầng trung / tầng cao hoặc nằm trên vực: Vẽ cáp treo chịu lực nối lên trần phòng thí nghiệm
		var dist_to_ceil: float = top_y - ceiling_y
		if dist_to_ceil > 30.0 and dist_to_ceil < 680.0:
			for side in [-1.0, 1.0]:
				var cx: float = p_pos.x + side * (half_w - 24.0)
				draw_line(Vector2(cx, ceiling_y), Vector2(cx, top_y), cable_col, 2.0)
				# Khớp nối tăng đơ cáp
				SURFACE_ART.plate(self, Rect2(cx - 4.0, top_y - 14.0, 8.0, 14.0), strut_col)
				draw_circle(Vector2(cx, top_y - 8.0), 2.5, neon_col)

	# Lan can bảo hộ phòng thí nghiệm (Safety Handrails) ở 2 đầu Platform dài
	if p_size.x >= 300.0:
		var rail_h: float = 22.0
		var rail_col := Color(0.24, 0.68, 0.86, 0.42)
		for side in [-1.0, 1.0]:
			var rx0: float = p_pos.x + side * (half_w - 10.0)
			var rx1: float = p_pos.x + side * (half_w - 68.0)
			draw_line(Vector2(rx0, top_y), Vector2(rx0, top_y - rail_h), strut_col, 3.0)
			draw_line(Vector2(rx1, top_y), Vector2(rx1, top_y - rail_h), strut_col, 3.0)
			draw_line(Vector2(rx0, top_y - rail_h), Vector2(rx1, top_y - rail_h), rail_col, 2.2)
			draw_line(Vector2(rx0, top_y - rail_h * 0.5), Vector2(rx1, top_y - rail_h * 0.5), Color(rail_col.r, rail_col.g, rail_col.b, 0.24), 1.4)
			draw_circle(Vector2(rx0, top_y - rail_h), 2.8, neon_col)

func _draw_bay_signboards(pulse: float) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return

	# Các bảng điện tử treo trần định danh 4 Phân Khu của Phòng Thí Nghiệm R01
	var signs: Array[Dictionary] = [
		{"x": -3480.0, "y": 465.0, "code": "SECTOR R01-D", "title": "← CỔNG AN NINH · BUỒNG BÁO ĐỘNG", "col": Color(1.0, 0.76, 0.28, 0.95)},
		{"x": -500.0, "y": 445.0, "code": "SECTOR R01-C", "title": "ĐÀI QUAN SÁT NGẦM VIỆN NGHIÊN CỨU", "col": Color(0.38, 0.92, 1.0, 0.95)},
		{"x": 1980.0, "y": 465.0, "code": "SECTOR R01-B", "title": "KHU LƯU TRỮ MẪU THỬ NGHIỆM 'S'", "col": Color(0.75, 0.58, 1.0, 0.95)},
		{"x": 4480.0, "y": 465.0, "code": "SECTOR R01-A", "title": "BUỒNG TRÙNG SINH TRUNG TÂM →", "col": Color(0.35, 0.98, 0.82, 0.95)}
	]

	for s in signs:
		var sx: float = float(s["x"])
		var sy: float = float(s["y"])
		var scol: Color = s["col"]
		var bw: float = 340.0
		var bh: float = 50.0
		var brect := Rect2(sx - bw * 0.5, sy, bw, bh)

		# Thanh treo lên trần
		draw_line(Vector2(sx - 120.0, ceiling_y), Vector2(sx - 120.0, sy), Color(0.16, 0.28, 0.42, 0.85), 3.0)
		draw_line(Vector2(sx + 120.0, ceiling_y), Vector2(sx + 120.0, sy), Color(0.16, 0.28, 0.42, 0.85), 3.0)

		# Khung bảng điện tử
		SURFACE_ART.plate(self, brect, Color(0.04, 0.08, 0.14, 0.94))
		draw_rect(brect, Color(scol.r, scol.g, scol.b, 0.78 * pulse), false, 2.0)
		draw_string(font, Vector2(brect.position.x, sy + 19.0), str(s["code"]), HORIZONTAL_ALIGNMENT_CENTER, bw, 12, Color(scol.r, scol.g, scol.b, 0.85))
		draw_string(font, Vector2(brect.position.x, sy + 39.0), str(s["title"]), HORIZONTAL_ALIGNMENT_CENTER, bw, 14, Color(0.92, 0.98, 1.0, 0.95))

func _draw_podium_lab_stations(pulse: float) -> void:
	# Cọc đèn cảnh báo ở hai đầu vực tại Khu Mẫu Thử S (x = 236 .. 3220)
	_draw_bio_abyss_hazard_pit(236.0, 3220.0, pulse)

func _draw_bio_abyss_hazard_pit(x_left: float, x_right: float, pulse: float) -> void:
	# Textured crimson hazard beacons marking the abyss lip cleanly
	var alert_col := Color(1.0, 0.24, 0.30, 1.0)
	for edge_x in [x_left - 18.0, x_right + 18.0]:
		draw_rect(Rect2(edge_x - 6.0, floor_y - 42.0, 12.0, 42.0), Color(0.10, 0.13, 0.20, 0.96))
		var lamp := Vector2(edge_x, floor_y - 46.0)
		VFX_ART.draw_soft_light(self, lamp, Vector2(68.0, 68.0), alert_col, 0.34 * pulse)
		VFX_ART.draw_optical_flare(self, lamp, Vector2(54.0, 16.0), 0.0, alert_col, 0.78 * pulse)
		draw_rect(Rect2(lamp - Vector2(3.0, 2.0), Vector2(6.0, 4.0)), Color(1.0, 0.85, 0.80, 0.96))


func _draw_holo_terminal(base_pos: Vector2, accent: Color, pulse: float) -> void:
	# Chân bàn điều khiển (vỏ trắng sáng phòng thí nghiệm)
	SURFACE_ART.plate(self, Rect2(base_pos.x - 28.0, base_pos.y - 34.0, 56.0, 34.0), Color(0.92, 0.94, 0.97, 0.98))
	draw_rect(Rect2(base_pos.x - 28.0, base_pos.y - 34.0, 56.0, 34.0), Color(0.22, 0.52, 0.72, 0.95), false, 1.8)
	# Màn hình nghiêng + hình chiếu Hologram lơ lửng
	var holo_rect := Rect2(base_pos.x - 34.0, base_pos.y - 78.0, 68.0, 36.0)
	draw_rect(holo_rect, Color(0.18, 0.52, 0.72, 0.22 * pulse), true)
	draw_rect(holo_rect, Color(0.16, 0.54, 0.78, 0.92 * pulse), false, 1.8)
	# Sóng dữ liệu trên màn hình
	for i in range(4):
		var ly: float = holo_rect.position.y + 8.0 + float(i) * 7.0
		var lw: float = 24.0 + fmod(float(i * 17), 30.0)
		draw_line(Vector2(holo_rect.position.x + 8.0, ly), Vector2(holo_rect.position.x + 8.0 + lw, ly), Color(0.12, 0.52, 0.76, 0.92), 2.0)

func _draw_mini_specimen_pod(base_pos: Vector2, accent: Color, pulse: float) -> void:
	SURFACE_ART.plate(self, Rect2(base_pos.x - 26.0, base_pos.y - 12.0, 52.0, 12.0), Color(0.10, 0.16, 0.26, 0.98))
	draw_rect(Rect2(base_pos.x - 20.0, base_pos.y - 82.0, 40.0, 70.0), Color(accent.r, accent.g, accent.b, 0.22 * pulse), true)
	draw_rect(Rect2(base_pos.x - 20.0, base_pos.y - 82.0, 40.0, 70.0), accent, false, 2.0)
	SURFACE_ART.plate(self, Rect2(base_pos.x - 24.0, base_pos.y - 90.0, 48.0, 8.0), Color(0.12, 0.18, 0.28, 0.98))
	draw_circle(Vector2(base_pos.x, base_pos.y - 46.0 + sin(_pulse_time * 2.6) * 4.0), 9.0, Color(accent.r, accent.g, accent.b, 0.85))

func _draw_reactor_capacitor_bank(base_pos: Vector2, pulse: float) -> void:
	for i in [-1, 0, 1]:
		var cx: float = base_pos.x + float(i) * 38.0
		SURFACE_ART.plate(self, Rect2(cx - 12.0, base_pos.y - 68.0, 24.0, 68.0), Color(0.09, 0.15, 0.24, 0.96))
		draw_rect(Rect2(cx - 12.0, base_pos.y - 68.0, 24.0, 68.0), Color(0.95, 0.72, 0.22, 0.85), false, 1.8)
		draw_rect(Rect2(cx - 6.0, base_pos.y - 56.0, 12.0, 44.0), Color(0.28, 0.90, 1.0, 0.65 * pulse), true)

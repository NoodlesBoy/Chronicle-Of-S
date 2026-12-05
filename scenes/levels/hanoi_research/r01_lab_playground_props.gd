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

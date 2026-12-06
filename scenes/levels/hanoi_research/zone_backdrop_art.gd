@tool
extends Node2D

const NEW_BG_TEXTURES = preload("res://scenes/levels/hanoi_research/new_bg_textures.gd")

@export_enum("R01", "R02", "SECRET", "R03", "R04", "R05") var zone_type: String = "R01":
	set(value):
		zone_type = value
		queue_redraw()

@export var zone_rect: Rect2 = Rect2(0, 0, 2000, 900):
	set(value):
		zone_rect = value
		queue_redraw()

## Bật để dùng bộ Background Concept mới cho R01..R05; tắt để quay về bộ Background cũ.
@export var use_new_concept_bg: bool = true:
	set(value):
		use_new_concept_bg = value
		queue_redraw()

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	var x0: float = zone_rect.position.x
	var y0: float = zone_rect.position.y
	var w: float = zone_rect.size.x
	var h: float = zone_rect.size.y
	var x1: float = x0 + w
	var y1: float = y0 + h

	if use_new_concept_bg and zone_type in ["R01", "R02", "SECRET", "R03", "R04", "R05"]:
		var tex: Texture2D = NEW_BG_TEXTURES.get_zone_texture(zone_type)
		if tex != null:
			_draw_new_concept_backdrop(tex, x0, y0, x1, y1, w, h)
			return

	_draw_legacy_zone_fallback(x0, y0, x1, y1, w, h)

const LEGACY_ZONE_PALETTES := {
	"R01": [Color(0.03, 0.07, 0.15, 0.98), Color(0.06, 0.04, 0.16, 0.99), Color(0.16, 0.36, 0.56, 0.20), Color(0.48, 0.26, 0.88, 0.65)],
	"R02": [Color(0.03, 0.10, 0.14, 0.98), Color(0.02, 0.05, 0.08, 0.99), Color(0.12, 0.45, 0.50, 0.22), Color(0.28, 0.95, 0.82, 0.75)],
	"SECRET": [Color(0.09, 0.02, 0.16, 0.98), Color(0.03, 0.005, 0.08, 0.99), Color(0.45, 0.16, 0.68, 0.18), Color(0.75, 0.26, 0.96, 0.55)],
	"R03": [Color(0.015, 0.06, 0.14, 0.98), Color(0.01, 0.03, 0.08, 0.99), Color(0.18, 0.72, 0.92, 0.20), Color(0.22, 0.92, 0.72, 0.75)],
	"R04": [Color(0.04, 0.11, 0.12, 0.98), Color(0.07, 0.08, 0.05, 0.99), Color(0.22, 0.45, 0.38, 0.20), Color(1.0, 0.88, 0.28, 0.75)],
	"R05": [Color(0.02, 0.05, 0.15, 0.98), Color(0.05, 0.12, 0.24, 0.99), Color(0.35, 0.82, 1.0, 0.22), Color(0.38, 0.92, 1.0, 0.85)],
}

func _draw_legacy_zone_fallback(x0: float, y0: float, x1: float, y1: float, w: float, h: float) -> void:
	var pal: Array = LEGACY_ZONE_PALETTES.get(zone_type, LEGACY_ZONE_PALETTES["R01"])
	_draw_gradient_box(x0, y0, x1, y1, pal[0], pal[1])
	_draw_lab_wall_grid(x0, y0, x1, y1, 150.0, 130.0, pal[2])
	draw_rect(Rect2(x0, y0 + 54.0, w, 22.0), Color(0.10, 0.20, 0.30, 0.92), true)
	draw_line(Vector2(x0, y0 + 76.0), Vector2(x1, y0 + 76.0), pal[3], 2.5)
	_draw_room_industrial_perimeter(x0, y0, x1, y1, w, h, zone_type)

func _draw_gradient_box(x0: float, y0: float, x1: float, y1: float, top_col: Color, bot_col: Color) -> void:
	var pts := PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
	var cols := PackedColorArray([top_col, top_col, bot_col, bot_col])
	draw_polygon(pts, cols)

func _draw_new_concept_backdrop(tex: Texture2D, x0: float, y0: float, x1: float, y1: float, w: float, h: float) -> void:
	# 1. Base dark tint
	draw_rect(Rect2(x0, y0, w, h), Color(0.02, 0.04, 0.09, 1.0), true)

	# 2. Vẽ 1 ảnh nền duy nhất trải dài liền mạch từ đầu đến cuối phòng
	draw_texture_rect(tex, Rect2(x0, y0, w, h), false, Color(0.96, 0.98, 1.0, 0.98))

	# 3. Mép chuyển tiếp mềm mại hòa vào nền trời bên ngoài
	_draw_gradient_box(x0, y0, x1, y0 + minf(90.0, h * 0.12), Color(0.01, 0.03, 0.08, 0.55), Color(0.01, 0.03, 0.08, 0.0))
	_draw_gradient_box(x0, y1 - minf(100.0, h * 0.14), x1, y1, Color(0.01, 0.03, 0.08, 0.0), Color(0.01, 0.03, 0.08, 0.55))

	var side_fade_w: float = minf(60.0, w * 0.05)
	var pts_l := PackedVector2Array([Vector2(x0, y0), Vector2(x0 + side_fade_w, y0), Vector2(x0 + side_fade_w, y1), Vector2(x0, y1)])
	draw_polygon(pts_l, PackedColorArray([Color(0.01, 0.03, 0.08, 0.45), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.01, 0.03, 0.08, 0.45)]))
	var pts_r := PackedVector2Array([Vector2(x1 - side_fade_w, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x1 - side_fade_w, y1)])
	draw_polygon(pts_r, PackedColorArray([Color(0, 0, 0, 0), Color(0.01, 0.03, 0.08, 0.45), Color(0.01, 0.03, 0.08, 0.45), Color(0, 0, 0, 0)]))

	# 4. Viền kiến trúc công nghiệp: Tường vát góc, ống nước, hệ thống thoát khí, ống nghiệm dài, mảng tường vỡ
	_draw_room_industrial_perimeter(x0, y0, x1, y1, w, h, zone_type)

func _draw_room_industrial_perimeter(x0: float, y0: float, x1: float, y1: float, w: float, h: float, ztype: String) -> void:
	_draw_industrial_outer_frame(x0, y0, x1, y1, w, h, ztype)
	_draw_perimeter_pipelines(x0, y0, x1, y1, w, h, ztype)
	_draw_ventilation_systems(x0, y0, x1, y1, w, h, ztype)
	if ztype != "SECRET":
		_draw_perimeter_specimen_tubes(x0, y0, x1, y1, w, h, ztype)
		_draw_broken_wall_elements(x0, y0, x1, y1, w, h, ztype)

func _draw_industrial_outer_frame(x0: float, y0: float, x1: float, y1: float, w: float, h: float, _ztype: String) -> void:
	var frame_col := Color(0.06, 0.10, 0.16, 0.94)
	var trim_col := Color(0.24, 0.65, 0.85, 0.60)
	var rim_w: float = 24.0

	# 4 Dải tường chịu lực bao quanh viền
	draw_rect(Rect2(x0 - 8.0, y0 - 8.0, w + 16.0, rim_w), frame_col, true)
	draw_rect(Rect2(x0 - 8.0, y1 - rim_w + 8.0, w + 16.0, rim_w), frame_col, true)
	draw_rect(Rect2(x0 - 8.0, y0, rim_w, h), frame_col, true)
	draw_rect(Rect2(x1 - rim_w + 8.0, y0, rim_w, h), frame_col, true)

	# Đường nẹp kim loại bo trong
	draw_line(Vector2(x0 + rim_w, y0 + rim_w), Vector2(x1 - rim_w, y0 + rim_w), trim_col, 1.5)
	draw_line(Vector2(x0 + rim_w, y1 - rim_w), Vector2(x1 - rim_w, y1 - rim_w), trim_col, 1.5)
	draw_line(Vector2(x0 + rim_w, y0 + rim_w), Vector2(x0 + rim_w, y1 - rim_w), trim_col, 1.5)
	draw_line(Vector2(x1 - rim_w, y0 + rim_w), Vector2(x1 - rim_w, y1 - rim_w), trim_col, 1.5)

	# 4 Góc vát chéo 45 độ (Chamfers) - Loại bỏ hoàn toàn góc vuông 90 độ thô kệch
	var c_size: float = 72.0
	var gusset_col := Color(0.08, 0.14, 0.22, 0.98)
	var rivet_col := Color(0.42, 0.78, 0.92, 0.85)

	# Góc trên trái
	var p_tl := PackedVector2Array([Vector2(x0 - 10.0, y0 + c_size), Vector2(x0 + c_size, y0 - 10.0), Vector2(x0 - 10.0, y0 - 10.0)])
	draw_colored_polygon(p_tl, gusset_col)
	draw_polyline(PackedVector2Array([Vector2(x0 - 10.0, y0 + c_size), Vector2(x0 + c_size, y0 - 10.0)]), trim_col, 2.5)
	draw_circle(Vector2(x0 + 18.0, y0 + 18.0), 3.0, rivet_col)

	# Góc trên phải
	var p_tr := PackedVector2Array([Vector2(x1 - c_size, y0 - 10.0), Vector2(x1 + 10.0, y0 + c_size), Vector2(x1 + 10.0, y0 - 10.0)])
	draw_colored_polygon(p_tr, gusset_col)
	draw_polyline(PackedVector2Array([Vector2(x1 - c_size, y0 - 10.0), Vector2(x1 + 10.0, y0 + c_size)]), trim_col, 2.5)
	draw_circle(Vector2(x1 - 18.0, y0 + 18.0), 3.0, rivet_col)

	# Góc dưới trái
	var p_bl := PackedVector2Array([Vector2(x0 - 10.0, y1 - c_size), Vector2(x0 + c_size, y1 + 10.0), Vector2(x0 - 10.0, y1 + 10.0)])
	draw_colored_polygon(p_bl, gusset_col)
	draw_polyline(PackedVector2Array([Vector2(x0 - 10.0, y1 - c_size), Vector2(x0 + c_size, y1 + 10.0)]), trim_col, 2.5)
	draw_circle(Vector2(x0 + 18.0, y1 - 18.0), 3.0, rivet_col)

	# Góc dưới phải
	var p_br := PackedVector2Array([Vector2(x1 - c_size, y1 + 10.0), Vector2(x1 + 10.0, y1 - c_size), Vector2(x1 + 10.0, y1 + 10.0)])
	draw_colored_polygon(p_br, gusset_col)
	draw_polyline(PackedVector2Array([Vector2(x1 - c_size, y1 + 10.0), Vector2(x1 + 10.0, y1 - c_size)]), trim_col, 2.5)
	draw_circle(Vector2(x1 - 18.0, y1 - 18.0), 3.0, rivet_col)

func _draw_perimeter_pipelines(x0: float, y0: float, x1: float, y1: float, w: float, h: float, _ztype: String) -> void:
	var pipe_dark := Color(0.12, 0.17, 0.25, 0.98)
	var pipe_steel := Color(0.28, 0.40, 0.52, 0.95)
	var pipe_cyan := Color(0.22, 0.92, 0.98, 0.85)
	var pipe_flange := Color(0.18, 0.26, 0.38, 0.98)

	# 1. Tuyến ống chính trần (Top Main Conduit Run)
	draw_line(Vector2(x0 + 60.0, y0 + 14.0), Vector2(x1 - 60.0, y0 + 14.0), pipe_dark, 14.0)
	draw_line(Vector2(x0 + 60.0, y0 + 13.0), Vector2(x1 - 60.0, y0 + 13.0), pipe_steel, 3.0)
	# Ống dung dịch phát sáng chạy song song
	draw_line(Vector2(x0 + 75.0, y0 + 26.0), Vector2(x1 - 75.0, y0 + 26.0), pipe_cyan, 3.5)

	# Các khớp nối đai ốc (Flange Collars)
	var fx: float = x0 + 120.0
	while fx < x1 - 100.0:
		draw_rect(Rect2(fx - 4.0, y0 + 6.0, 8.0, 16.0), pipe_flange, true)
		draw_circle(Vector2(fx, y0 + 9.0), 1.8, Color.WHITE)
		draw_circle(Vector2(fx, y0 + 19.0), 1.8, Color.WHITE)
		fx += 140.0

	# 2. Tuyến ống đứng hai bên vách (Vertical Conduit Columns)
	draw_line(Vector2(x0 + 12.0, y0 + 60.0), Vector2(x0 + 12.0, y1 - 60.0), pipe_dark, 12.0)
	draw_line(Vector2(x0 + 11.0, y0 + 60.0), Vector2(x0 + 11.0, y1 - 60.0), pipe_steel, 2.5)

	draw_line(Vector2(x1 - 12.0, y0 + 60.0), Vector2(x1 - 12.0, y1 - 60.0), pipe_dark, 12.0)
	draw_line(Vector2(x1 - 13.0, y0 + 60.0), Vector2(x1 - 13.0, y1 - 60.0), pipe_steel, 2.5)

	# 3. Co cút góc uốn lượn (Corner Elbow Joints)
	draw_arc(Vector2(x0 + 52.0, y0 + 52.0), 38.0, PI, PI * 1.5, 12, pipe_steel, 6.0)
	draw_arc(Vector2(x1 - 52.0, y0 + 52.0), 38.0, PI * 1.5, TAU, 12, pipe_steel, 6.0)

	# 4. Nhánh ống vươn ra ngoài nối vào Viện Nghiên Cứu (Branching Outflow Pipes)
	draw_line(Vector2(x0 - 24.0, y0 + 180.0), Vector2(x0 + 14.0, y0 + 180.0), pipe_dark, 10.0)
	draw_rect(Rect2(x0 - 32.0, y0 + 173.0, 8.0, 14.0), pipe_flange, true)

	draw_line(Vector2(x1 - 14.0, y0 + 260.0), Vector2(x1 + 24.0, y0 + 260.0), pipe_dark, 10.0)
	draw_rect(Rect2(x1 + 24.0, y0 + 253.0, 8.0, 14.0), pipe_flange, true)

func _draw_ventilation_systems(x0: float, y0: float, _x1: float, _y1: float, w: float, _h: float, ztype: String) -> void:
	var vent_box_col := Color(0.07, 0.11, 0.18, 0.98)
	var louver_col := Color(0.24, 0.38, 0.52, 0.95)
	var steam_glow := Color(0.35, 0.90, 0.82, 0.18)

	# Hộp thoát khí trên trần
	var vent_positions: Array[float] = [x0 + w * 0.25, x0 + w * 0.50, x0 + w * 0.75]
	for vx in vent_positions:
		var vw: float = 74.0
		var vh: float = 20.0
		var vy: float = y0 + 4.0
		# Hộp quạt thông gió
		draw_rect(Rect2(vx - vw * 0.5, vy, vw, vh), vent_box_col, true)
		draw_rect(Rect2(vx - vw * 0.5, vy, vw, vh), louver_col, false, 1.5)
		# Các nan chớp thoát gió (Angled Louver Slats)
		var lx: float = vx - vw * 0.5 + 8.0
		while lx < vx + vw * 0.5 - 6.0:
			draw_line(Vector2(lx, vy + 4.0), Vector2(lx - 6.0, vy + vh - 4.0), louver_col, 2.0)
			lx += 10.0
		# Vệt hơi tản nhiệt nhẹ mờ
		draw_rect(Rect2(vx - vw * 0.5 + 4.0, vy - 10.0, vw - 8.0, 12.0), steam_glow, true)

	# Quạt hút gió công nghiệp lớn cho R03 & R04
	if ztype in ["R03", "R04", "R05"]:
		var fan_pos := Vector2(x0 + 46.0, y0 + 110.0)
		draw_circle(fan_pos, 22.0, vent_box_col)
		draw_arc(fan_pos, 22.0, 0.0, TAU, 24, louver_col, 2.5)
		for i in range(4):
			var ang: float = float(i) * (PI * 0.5) + 0.35
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(fan_pos, fan_pos + dir * 18.0, Color(0.38, 0.65, 0.82, 0.9), 3.5)
		draw_circle(fan_pos, 5.0, Color(0.2, 0.85, 0.95, 0.9))

func _draw_perimeter_specimen_tubes(x0: float, y0: float, x1: float, _y1: float, _w: float, h: float, ztype: String) -> void:
	# Ống nghiệm dài gắn tường ngoài (Long Cylindrical Specimen Test Tubes)
	var fluid_col := Color(0.20, 0.88, 0.98, 0.55)
	if ztype == "SECRET":
		fluid_col = Color(0.85, 0.32, 0.95, 0.55)
	elif ztype == "R03":
		fluid_col = Color(0.95, 0.75, 0.22, 0.55)
	elif ztype in ["R04", "R05"]:
		fluid_col = Color(0.25, 0.95, 0.65, 0.55)

	var tube_locs: Array[Vector2] = [
		Vector2(x0 + 26.0, y0 + 160.0),
		Vector2(x1 - 26.0, y0 + 190.0)
	]
	if h > 700.0:
		tube_locs.append(Vector2(x0 + 26.0, y0 + 420.0))
		tube_locs.append(Vector2(x1 - 26.0, y0 + 460.0))

	for pos in tube_locs:
		var tw: float = 22.0
		var th: float = 125.0
		var r_tube := Rect2(pos.x - tw * 0.5, pos.y, tw, th)

		# Thân ống thủy tinh chứa dung dịch
		draw_rect(r_tube, fluid_col, true)
		draw_rect(r_tube, Color(0.65, 0.92, 1.0, 0.85), false, 2.0)

		# Nắp kim loại 2 đầu với bu-lông
		var cap_col := Color(0.15, 0.22, 0.32, 0.98)
		draw_rect(Rect2(pos.x - tw * 0.5 - 4.0, pos.y - 12.0, tw + 8.0, 12.0), cap_col, true)
		draw_rect(Rect2(pos.x - tw * 0.5 - 4.0, pos.y + th, tw + 8.0, 14.0), cap_col, true)
		draw_circle(Vector2(pos.x, pos.y - 6.0), 3.5, Color(0.95, 0.85, 0.35, 0.95))

		# Bọt khí sinh học bên trong ống nghiệm
		for b in range(4):
			var by: float = pos.y + 20.0 + float(b) * 26.0
			var bx: float = pos.x - 3.0 + float((b * 7) % 7)
			draw_circle(Vector2(bx, by), 2.0, Color(1.0, 1.0, 1.0, 0.75))

		# Vệt phản chiếu ánh sáng kính
		draw_line(Vector2(pos.x - tw * 0.5 + 3.0, pos.y + 8.0), Vector2(pos.x - tw * 0.5 + 3.0, pos.y + th - 8.0), Color(1.0, 1.0, 1.0, 0.45), 1.5)

func _draw_broken_wall_elements(x0: float, y0: float, _x1: float, y1: float, w: float, _h: float, _ztype: String) -> void:
	# Mảng tường vỡ nứt, để lộ giàn thép chữ I & chùm cáp lòng thòng
	var ruin_col := Color(0.09, 0.13, 0.20, 0.98)
	var truss_col := Color(0.24, 0.36, 0.48, 0.92)

	# Vị trí mảng tường đổ vỡ mép trái
	var r_pts_left := PackedVector2Array([
		Vector2(x0 - 4.0, y0 + 290.0),
		Vector2(x0 + 38.0, y0 + 310.0),
		Vector2(x0 + 18.0, y0 + 345.0),
		Vector2(x0 + 42.0, y0 + 380.0),
		Vector2(x0 - 4.0, y0 + 400.0)
	])
	draw_colored_polygon(r_pts_left, ruin_col)
	draw_polyline(r_pts_left, Color(0.85, 0.45, 0.35, 0.75), 2.0)

	# Khung dầm thép chữ I (Truss lattice) lộ ra sau mảng vỡ
	var ty: float = y0 + 310.0
	while ty < y0 + 380.0:
		draw_line(Vector2(x0 + 4.0, ty), Vector2(x0 + 28.0, ty + 16.0), truss_col, 2.0)
		draw_line(Vector2(x0 + 28.0, ty), Vector2(x0 + 4.0, ty + 16.0), truss_col, 2.0)
		ty += 16.0

	# Chùm dây cáp quang lòng thòng theo đường cong trọng lực (Catenary Droop)
	var cable_cyan := Color(0.25, 0.92, 1.0, 0.85)
	var cable_yellow := Color(0.95, 0.80, 0.20, 0.85)

	var c_pts1 := PackedVector2Array()
	var c_pts2 := PackedVector2Array()
	var steps := 12
	var c_start := Vector2(x0 + 8.0, y0 + 295.0)
	var c_end := Vector2(x0 + 12.0, y0 + 395.0)
	for s in range(steps + 1):
		var t := float(s) / float(steps)
		var cx := lerpf(c_start.x, c_end.x, t) + sin(t * PI) * 18.0
		var cy := lerpf(c_start.y, c_end.y, t)
		c_pts1.append(Vector2(cx, cy))
		c_pts2.append(Vector2(cx + 6.0, cy))
	draw_polyline(c_pts1, cable_cyan, 2.0)
	draw_polyline(c_pts2, cable_yellow, 1.8)

	# Vạch cảnh báo sọc vàng đen trên dầm chịu lực mép dưới
	var hz_w: float = 64.0
	var hz_x: float = x0 + w * 0.5 - hz_w * 0.5
	var hz_y: float = y1 - 18.0
	draw_rect(Rect2(hz_x, hz_y, hz_w, 12.0), Color(0.95, 0.78, 0.16, 0.9), true)
	for i in range(6):
		var sx: float = hz_x + float(i) * 11.0
		draw_line(Vector2(sx, hz_y), Vector2(sx - 7.0, hz_y + 12.0), Color(0.06, 0.08, 0.12, 0.95), 3.0)

func _draw_lab_wall_grid(x0: float, y0: float, x1: float, y1: float, step_x: float, step_y: float, line_col: Color) -> void:
	var gx: float = x0 + step_x
	while gx < x1:
		draw_line(Vector2(gx, y0 + 40.0), Vector2(gx, y1 - 40.0), line_col, 1.5)
		gx += step_x
	var gy: float = y0 + step_y
	while gy < y1 - 40.0:
		draw_line(Vector2(x0 + 20.0, gy), Vector2(x1 - 20.0, gy), line_col, 1.5)
		gy += step_y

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

	match zone_type:
		"R01":
			_draw_r01_cryo_lab(x0, y0, x1, y1, w, h)
		"R02":
			_draw_r02_analysis_corridor(x0, y0, x1, y1, w, h)
		"SECRET":
			_draw_secret_memory_cavern(x0, y0, x1, y1, w, h)
		"R03":
			_draw_r03_data_center(x0, y0, x1, y1, w, h)
		"R04":
			_draw_r04_testing_hangar(x0, y0, x1, y1, w, h)
		"R05":
			_draw_r05_deployment_arena(x0, y0, x1, y1, w, h)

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

func _draw_r01_panoramic_complex(tex_r01: Texture2D, x0: float, y0: float, x1: float, y1: float, w: float, h: float) -> void:
	var b1: float = x0 + w * 0.24
	var b2: float = x0 + w * 0.50
	var b3: float = x0 + w * 0.76

	# --- PHÂN KHU 1 (Trái: x0 .. b1): Khoang Năng Lượng & Cổng Phong Tỏa ---
	var tex_r04: Texture2D = NEW_BG_TEXTURES.get_zone_texture("R04")
	if tex_r04 != null:
		draw_texture_rect(tex_r04, Rect2(x0, y0, b1 - x0, h), false, Color(0.92, 0.96, 1.0, 0.98))
	# Dải đèn cảnh báo an ninh dẫn ra cửa nứt vỡ bên trái
	draw_rect(Rect2(x0 + 40.0, y1 - 190.0, (b1 - x0) - 80.0, 14.0), Color(0.12, 0.10, 0.05, 0.88), true)
	var sx: float = x0 + 48.0
	while sx < b1 - 60.0:
		draw_line(Vector2(sx, y1 - 190.0), Vector2(sx - 10.0, y1 - 176.0), Color(0.95, 0.72, 0.18, 0.75), 4.0)
		sx += 28.0

	# --- PHÂN KHU 2 (Giữa-Trái: b1 .. b2): Đài Quan Sát Ngầm Viện Nghiên Cứu R-01 ---
	var bay2_w: float = b2 - b1
	_draw_gradient_box(b1, y0, b2, y1, Color(0.04, 0.08, 0.15, 1.0), Color(0.06, 0.11, 0.19, 1.0))
	_draw_lab_wall_grid(b1, y0, b2, y1, 160.0, 130.0, Color(0.16, 0.38, 0.56, 0.18))
	var win_margin_x: float = 110.0
	var win_top: float = y0 + 105.0
	var win_bot: float = y1 - 195.0
	var win_rect := Rect2(b1 + win_margin_x, win_top, bay2_w - win_margin_x * 2.0, win_bot - win_top)
	var tex_gfar: Texture2D = NEW_BG_TEXTURES.get_zone_texture("GLOBAL_FAR")
	var tex_gmid: Texture2D = NEW_BG_TEXTURES.get_zone_texture("GLOBAL_MID")
	if tex_gfar != null:
		draw_texture_rect(tex_gfar, Rect2(win_rect.position.x, win_rect.position.y, win_rect.size.x, win_rect.size.y * 0.55), false, Color(0.85, 0.94, 1.0, 0.92))
	if tex_gmid != null:
		draw_texture_rect(tex_gmid, Rect2(win_rect.position.x, win_rect.position.y + win_rect.size.y * 0.22, win_rect.size.x, win_rect.size.y * 0.78), false, Color(0.90, 0.96, 1.0, 0.96))
	# Lớp kính cường lực xanh lam & khung đố cửa sổ
	draw_rect(win_rect, Color(0.04, 0.18, 0.30, 0.24), true)
	draw_rect(win_rect.grow(8.0), Color(0.09, 0.15, 0.24, 0.96), false, 16.0)
	draw_rect(win_rect, Color(0.32, 0.85, 0.98, 0.78), false, 2.5)
	for m in range(1, 4):
		var mx: float = win_rect.position.x + win_rect.size.x * (float(m) / 4.0)
		draw_rect(Rect2(mx - 9.0, win_rect.position.y, 18.0, win_rect.size.y), Color(0.08, 0.13, 0.21, 0.96), true)
		draw_line(Vector2(mx, win_rect.position.y), Vector2(mx, win_rect.end.y), Color(0.28, 0.78, 0.95, 0.65), 1.5)
	# Sàn kỹ thuật phía dưới cửa sổ quan sát
	_draw_gradient_box(b1, win_bot + 8.0, b2, y1, Color(0.08, 0.14, 0.22, 0.98), Color(0.04, 0.07, 0.13, 1.0))

	# --- PHÂN KHU 3 (Giữa-Phải: b2 .. b3): Hành Lang Buồng Thử Nghiệm Tím & Màn Hình S ---
	var bay3_w: float = b3 - b2
	_draw_gradient_box(b2, y0, b3, y1, Color(0.03, 0.06, 0.14, 1.0), Color(0.05, 0.04, 0.14, 1.0))
	var tex_gnear: Texture2D = NEW_BG_TEXTURES.get_zone_texture("GLOBAL_NEAR")
	var tex_r01_far: Texture2D = NEW_BG_TEXTURES.get_zone_texture("R01_FAR")
	var tex_r01_mid: Texture2D = NEW_BG_TEXTURES.get_zone_texture("R01_MID")
	if tex_gnear != null:
		draw_texture_rect(tex_gnear, Rect2(b2, y0 + 30.0, bay3_w, h - 180.0), false, Color(0.85, 0.95, 1.0, 0.75))
	if tex_r01_far != null:
		draw_texture_rect(tex_r01_far, Rect2(b2 + 20.0, y0 + 70.0, bay3_w - 40.0, h * 0.56), false, Color(0.55, 0.78, 1.0, 0.52))
	if tex_r01_mid != null:
		draw_texture_rect(tex_r01_mid, Rect2(b2 + 20.0, y0 + 130.0, bay3_w - 40.0, h - 150.0), false, Color(0.96, 0.96, 1.0, 0.98))
	# Vực sâu năng lượng (Dead Zone Pit) phía dưới khu vực Mẫu Thử Nghiệm 'S'
	_draw_gradient_box(b2, y1 - 180.0, b3, y1, Color(0.04, 0.02, 0.09, 0.15), Color(0.22, 0.03, 0.10, 0.92))

	# --- PHÂN KHU 4 (Phải: b3 .. x1): Buồng Trùng Sinh Trung Tâm (Nơi Sam tỉnh dậy) ---
	draw_texture_rect(tex_r01, Rect2(b3, y0, x1 - b3, h), false, Color(0.96, 0.98, 1.0, 0.98))

	# --- CÁC TRỤ VÒM THÉP CHỊU LỰC NGĂN CÁCH PHÂN KHU (Không lặp viền hộp) ---
	for div_x in [b1, b2, b3]:
		_draw_bay_arch_divider(div_x, y0, y1, h)

func _draw_bay_arch_divider(cx: float, y0: float, y1: float, h: float) -> void:
	# Đổ bóng chuyển tiếp mềm 2 bên trụ thép
	var fade_w: float = 95.0
	var pts_l := PackedVector2Array([Vector2(cx - fade_w, y0), Vector2(cx, y0), Vector2(cx, y1), Vector2(cx - fade_w, y1)])
	draw_polygon(pts_l, PackedColorArray([Color(0, 0, 0, 0), Color(0.01, 0.03, 0.07, 0.72), Color(0.01, 0.03, 0.07, 0.72), Color(0, 0, 0, 0)]))
	var pts_r := PackedVector2Array([Vector2(cx, y0), Vector2(cx + fade_w, y0), Vector2(cx + fade_w, y1), Vector2(cx, y1)])
	draw_polygon(pts_r, PackedColorArray([Color(0.01, 0.03, 0.07, 0.72), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.01, 0.03, 0.07, 0.72)]))

	# Trụ cột thép chữ H + gân đèn neon dọc
	var col_w: float = 44.0
	var col_rect := Rect2(cx - col_w * 0.5, y0 + 16.0, col_w, h - 32.0)
	draw_rect(col_rect, Color(0.07, 0.12, 0.20, 0.98), true)
	draw_rect(col_rect, Color(0.24, 0.58, 0.80, 0.85), false, 2.0)
	draw_line(Vector2(cx, y0 + 48.0), Vector2(cx, y1 - 48.0), Color(0.28, 0.92, 0.98, 0.85), 3.0)

	# Bản mã vát góc trên trần và dưới sàn của trụ vòm
	var g_sz: float = 64.0
	var top_arch := PackedVector2Array([
		Vector2(cx - col_w * 0.5 - g_sz, y0 + 20.0),
		Vector2(cx + col_w * 0.5 + g_sz, y0 + 20.0),
		Vector2(cx + col_w * 0.5, y0 + 20.0 + g_sz),
		Vector2(cx - col_w * 0.5, y0 + 20.0 + g_sz)
	])
	draw_colored_polygon(top_arch, Color(0.09, 0.15, 0.24, 0.98))
	draw_polyline(top_arch, Color(0.28, 0.72, 0.92, 0.8), 2.0)

	var bot_arch := PackedVector2Array([
		Vector2(cx - col_w * 0.5, y1 - 20.0 - g_sz),
		Vector2(cx + col_w * 0.5, y1 - 20.0 - g_sz),
		Vector2(cx + col_w * 0.5 + g_sz, y1 - 20.0),
		Vector2(cx - col_w * 0.5 - g_sz, y1 - 20.0)
	])
	draw_colored_polygon(bot_arch, Color(0.09, 0.15, 0.24, 0.98))
	draw_polyline(bot_arch, Color(0.28, 0.72, 0.92, 0.8), 2.0)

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

func _draw_r01_cryo_lab(x0: float, y0: float, x1: float, y1: float, w: float, h: float) -> void:
	# Sterile Bio-Rebirth Laboratory Interior (Buồng Trùng Sinh)
	_draw_gradient_box(x0, y0, x1, y1, Color(0.03, 0.07, 0.15, 0.98), Color(0.06, 0.04, 0.16, 0.99))
	_draw_lab_wall_grid(x0, y0, x1, y1, 160.0, 140.0, Color(0.16, 0.36, 0.56, 0.20))

	# Overhead surgical lighting duct & bio-conduit pipes
	draw_rect(Rect2(x0, y0 + 58.0, w, 22.0), Color(0.12, 0.20, 0.32, 0.95), true)
	draw_rect(Rect2(x0, y0 + 86.0, w, 10.0), Color(0.48, 0.26, 0.88, 0.65), true)

	# Row of Bio-Cryo Pods & Vital Monitors across the Rebirth Chamber
	var step: float = 310.0
	var cx: float = x0 + 220.0
	var pod_idx: int = 0
	var font := ThemeDB.fallback_font
	while cx < x1 - 160.0:
		# Structural lab pillar behind pod
		draw_rect(Rect2(cx - 58.0, y0 + 96.0, 116.0, h - 220.0), Color(0.07, 0.11, 0.20, 0.85), true)
		# Cryo-pod glass cylinder
		var is_wakeup_pod: bool = (pod_idx == 0)
		var pod_top: float = y1 - 430.0
		var pod_h: float = 230.0
		var glass_col := Color(0.55, 0.24, 0.88, 0.42) if is_wakeup_pod else Color(0.18, 0.68, 0.95, 0.32)
		var rim_col := Color(0.82, 0.45, 1.0, 0.88) if is_wakeup_pod else Color(0.32, 0.85, 1.0, 0.72)
		draw_rect(Rect2(cx - 42.0, pod_top, 84.0, pod_h), glass_col, true)
		draw_rect(Rect2(cx - 42.0, pod_top, 84.0, pod_h), rim_col, false, 2.5)
		# Top & bottom metallic pod caps
		draw_rect(Rect2(cx - 50.0, pod_top - 18.0, 100.0, 18.0), Color(0.16, 0.24, 0.38, 0.96), true)
		draw_rect(Rect2(cx - 52.0, pod_top + pod_h, 104.0, 26.0), Color(0.16, 0.24, 0.38, 0.96), true)
		# Bio-bubbles inside pod
		for b in range(5):
			var bx: float = cx - 22.0 + float((b * 19 + pod_idx * 7) % 44)
			var by: float = pod_top + 35.0 + float((b * 43) % 160)
			draw_circle(Vector2(bx, by), 4.0 + float(b % 3), Color(0.75, 0.95, 1.0, 0.45))

		# Adjacent ECG / Bio-Monitor Console
		var mon_x: float = cx + 62.0
		draw_rect(Rect2(mon_x, pod_top + 60.0, 74.0, 52.0), Color(0.03, 0.14, 0.22, 0.92), true)
		draw_rect(Rect2(mon_x, pod_top + 60.0, 74.0, 52.0), rim_col, false, 1.8)
		var ecg := PackedVector2Array([
			Vector2(mon_x + 6.0, pod_top + 88.0),
			Vector2(mon_x + 22.0, pod_top + 88.0),
			Vector2(mon_x + 28.0, pod_top + 68.0),
			Vector2(mon_x + 36.0, pod_top + 102.0),
			Vector2(mon_x + 44.0, pod_top + 80.0),
			Vector2(mon_x + 68.0, pod_top + 88.0)
		])
		draw_polyline(ecg, Color(0.35, 1.0, 0.72, 0.9), 2.0)
		if font != null:
			var tag := "POD S-01 (SAM)" if is_wakeup_pod else ("CRYO-0%d" % (pod_idx + 1))
			draw_string(font, Vector2(cx - 42.0, pod_top - 24.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 84.0, 12, rim_col)
		cx += step
		pod_idx += 1

func _draw_r02_analysis_corridor(x0: float, y0: float, x1: float, y1: float, w: float, _h: float) -> void:
	# High-Tech Kinetic & Optical Analysis Corridor (Hành Lang Phân Tích)
	_draw_gradient_box(x0, y0, x1, y1, Color(0.03, 0.10, 0.14, 0.98), Color(0.02, 0.05, 0.08, 0.99))
	_draw_lab_wall_grid(x0, y0, x1, y1, 120.0, 120.0, Color(0.12, 0.45, 0.50, 0.22))

	# Overhead laser-calibration gantry rail
	draw_rect(Rect2(x0, y0 + 54.0, w, 20.0), Color(0.10, 0.24, 0.28, 0.95), true)
	draw_line(Vector2(x0, y0 + 74.0), Vector2(x1, y0 + 74.0), Color(0.28, 0.95, 0.82, 0.75), 2.5)

	# Large Laboratory Observation Windows & Multi-Monitor Telemetry Consoles
	var px: float = x0 + 160.0
	var win_idx: int = 0
	var font := ThemeDB.fallback_font
	while px < x1 - 260.0:
		# Lab observation window / telemetry screen
		draw_rect(Rect2(px, y0 + 150.0, 280.0, 150.0), Color(0.02, 0.16, 0.20, 0.90), true)
		draw_rect(Rect2(px, y0 + 150.0, 280.0, 150.0), Color(0.25, 0.88, 0.78, 0.72), false, 3.0)
		# Radar / target reticle on left side of screen
		var r_center := Vector2(px + 65.0, y0 + 225.0)
		draw_arc(r_center, 38.0, 0.0, TAU, 24, Color(0.25, 0.92, 0.80, 0.45), 1.6)
		draw_arc(r_center, 20.0, 0.0, TAU, 18, Color(0.25, 0.92, 0.80, 0.45), 1.2)
		draw_line(r_center + Vector2(-42.0, 0.0), r_center + Vector2(42.0, 0.0), Color(0.25, 0.92, 0.80, 0.35), 1.2)
		draw_line(r_center + Vector2(0.0, -42.0), r_center + Vector2(0.0, 42.0), Color(0.25, 0.92, 0.80, 0.35), 1.2)
		# Telemetry waveform on right side of screen
		var wave_pts := PackedVector2Array()
		for i in range(11):
			var wx: float = px + 125.0 + float(i) * 14.0
			var wy: float = y0 + 225.0 + sin(float(i) * 0.95 + float(win_idx) * 1.3) * 34.0
			wave_pts.append(Vector2(wx, wy))
		draw_polyline(wave_pts, Color(0.32, 1.0, 0.84, 0.90), 2.4)
		if font != null:
			draw_string(font, Vector2(px + 12.0, y0 + 172.0), "LAB ANALYZER #0%d · KINETIC SENSOR" % (win_idx + 1), HORIZONTAL_ALIGNMENT_LEFT, 260.0, 12, Color(0.55, 0.98, 0.88, 0.85))
		px += 420.0
		win_idx += 1

	# Lower corridor caution stripe band
	draw_rect(Rect2(x0, y1 - 220.0, w, 24.0), Color(0.14, 0.11, 0.04, 0.92), true)
	var sx: float = x0 + 20.0
	while sx < x1 - 40.0:
		var stripe := PackedVector2Array([
			Vector2(sx, y1 - 220.0),
			Vector2(sx + 28.0, y1 - 220.0),
			Vector2(sx + 14.0, y1 - 196.0),
			Vector2(sx - 14.0, y1 - 196.0)
		])
		draw_colored_polygon(stripe, Color(0.92, 0.65, 0.12, 0.75))
		sx += 56.0

func _draw_secret_memory_cavern(x0: float, y0: float, x1: float, y1: float, _w: float, _h: float) -> void:
	# Deep Underground Sub-Lab Broken Memory Vault (Phòng Ký Ức Vỡ — Khu Vực Ẩn)
	_draw_gradient_box(x0, y0, x1, y1, Color(0.09, 0.02, 0.16, 0.98), Color(0.03, 0.005, 0.08, 0.99))
	_draw_lab_wall_grid(x0, y0, x1, y1, 150.0, 130.0, Color(0.45, 0.16, 0.68, 0.18))

	# Shattered Lab Memory Banks & Floating Purple Crystal Clusters (skip left-side decorations)
	var cx: float = x0 + _w * 0.38
	var idx: int = 0
	var font := ThemeDB.fallback_font
	while cx < x1 - 120.0:
		# Broken containment memory tank in background
		draw_rect(Rect2(cx - 48.0, y0 + 170.0, 96.0, 280.0), Color(0.14, 0.04, 0.24, 0.78), true)
		draw_rect(Rect2(cx - 48.0, y0 + 170.0, 96.0, 280.0), Color(0.72, 0.25, 0.95, 0.48), false, 2.0)
		if font != null and idx % 2 == 0:
			draw_string(font, Vector2(cx - 46.0, y0 + 195.0), "MEM-VAULT 0%d" % (idx + 1), HORIZONTAL_ALIGNMENT_CENTER, 92.0, 11, Color(0.85, 0.48, 1.0, 0.75))
		# Ceiling & floor crystal formations erupting through the lab vault
		var ch: float = 95.0 + float((idx * 53) % 85)
		var top_shard := PackedVector2Array([
			Vector2(cx - 34.0, y0 + 40.0),
			Vector2(cx + 34.0, y0 + 40.0),
			Vector2(cx + 10.0, y0 + 40.0 + ch),
			Vector2(cx - 16.0, y0 + 40.0 + ch * 0.82)
		])
		draw_colored_polygon(top_shard, Color(0.55, 0.18, 0.82, 0.46))
		var bot_shard := PackedVector2Array([
			Vector2(cx + 42.0, y1 - 80.0),
			Vector2(cx + 108.0, y1 - 80.0),
			Vector2(cx + 82.0, y1 - 80.0 - ch * 0.85),
			Vector2(cx + 56.0, y1 - 80.0 - ch * 0.65)
		])
		draw_colored_polygon(bot_shard, Color(0.75, 0.26, 0.96, 0.40))
		cx += 280.0
		idx += 1

	# Glowing neural-memory fracture conduits across the back wall
	var crack := PackedVector2Array([
		Vector2(x0 + 180.0, y0 + 320.0),
		Vector2(x0 + 540.0, y0 + 430.0),
		Vector2(x0 + 960.0, y0 + 310.0),
		Vector2(x0 + 1420.0, y0 + 450.0),
		Vector2(x0 + 1920.0, y0 + 340.0)
	])
	draw_polyline(crack, Color(0.92, 0.38, 1.0, 0.52), 4.0)
	draw_polyline(crack, Color(0.45, 0.95, 1.0, 0.35), 1.8)

func _draw_r03_data_center(x0: float, y0: float, x1: float, y1: float, w: float, h: float) -> void:
	# High-Density Research Data Center (Trung Tâm Dữ Liệu — R03)
	_draw_gradient_box(x0, y0, x1, y1, Color(0.015, 0.06, 0.14, 0.98), Color(0.01, 0.03, 0.08, 0.99))

	# Overhead Fiber-Optic Cable Trays & Data Bus
	draw_rect(Rect2(x0 + 40.0, y0 + 52.0, w - 80.0, 26.0), Color(0.08, 0.18, 0.28, 0.95), true)
	draw_line(Vector2(x0 + 40.0, y0 + 65.0), Vector2(x1 - 40.0, y0 + 65.0), Color(0.22, 0.92, 0.72, 0.75), 3.0)

	# Floor-to-Ceiling Server Racks with Blinking Status LEDs & Cooling Bays
	var rx: float = x0 + 80.0
	var rack_idx: int = 0
	var font := ThemeDB.fallback_font
	while rx < x1 - 140.0:
		var is_htc_zone: bool = rx >= x1 - 880.0
		var rack_col: Color = Color(0.18, 0.04, 0.07, 0.92) if is_htc_zone else Color(0.04, 0.11, 0.20, 0.92)
		var border_col: Color = Color(0.95, 0.24, 0.32, 0.65) if is_htc_zone else Color(0.18, 0.72, 0.92, 0.58)
		var rack_h: float = h - 160.0
		draw_rect(Rect2(rx, y0 + 95.0, 145.0, rack_h), rack_col, true)
		draw_rect(Rect2(rx, y0 + 95.0, 145.0, rack_h), border_col, false, 2.2)

		if font != null:
			var r_title := ("HTC-LAB %d" % (rack_idx + 1)) if is_htc_zone else ("SERVER RACK #0%d" % (rack_idx + 1))
			draw_string(font, Vector2(rx + 8.0, y0 + 116.0), r_title, HORIZONTAL_ALIGNMENT_CENTER, 129.0, 11, border_col)

		var ly: float = y0 + 135.0
		var row: int = 0
		while ly < y1 - 95.0:
			# Server blade slot
			draw_rect(Rect2(rx + 10.0, ly - 4.0, 125.0, 24.0), Color(0.02, 0.05, 0.10, 0.85), true)
			var led_col: Color = Color(1.0, 0.25, 0.32, 0.90) if is_htc_zone else (Color(0.25, 0.98, 0.62, 0.90) if (rack_idx + row) % 3 == 0 else Color(0.25, 0.82, 1.0, 0.82))
			draw_rect(Rect2(rx + 16.0, ly + 4.0, 38.0, 7.0), led_col, true)
			draw_rect(Rect2(rx + 64.0, ly + 4.0, 46.0, 7.0), led_col * Color(1, 1, 1, 0.65), true)
			draw_circle(Vector2(rx + 124.0, ly + 7.5), 3.2, Color(1.0, 0.85, 0.25, 0.9))
			ly += 38.0
			row += 1
		rx += 205.0
		rack_idx += 1

func _draw_r04_testing_hangar(x0: float, y0: float, x1: float, y1: float, w: float, h: float) -> void:
	# KCD Engineering & Mobility Testing Facility (Khu Thử Nghiệm — R04)
	_draw_gradient_box(x0, y0, x1, y1, Color(0.04, 0.11, 0.12, 0.98), Color(0.07, 0.08, 0.05, 0.99))
	_draw_lab_wall_grid(x0, y0, x1, y1, 160.0, 140.0, Color(0.22, 0.45, 0.38, 0.20))

	# Structural testing gantry frames across the lab
	var tx: float = x0 + 90.0
	while tx < x1 - 180.0:
		var frame_rect := Rect2(tx, y0 + 70.0, 180.0, h - 120.0)
		draw_rect(frame_rect, Color(0.18, 0.36, 0.30, 0.42), false, 3.0)
		draw_line(Vector2(tx, y0 + 70.0), Vector2(tx + 180.0, y1 - 50.0), Color(0.22, 0.45, 0.35, 0.25), 2.0)
		draw_line(Vector2(tx + 180.0, y0 + 70.0), Vector2(tx, y1 - 50.0), Color(0.22, 0.45, 0.35, 0.25), 2.0)
		tx += 260.0

	# Vertical Double-Jump Calibration Ruler & Test Shaft in center
	var mid_x: float = x0 + w * 0.56
	var font := ThemeDB.fallback_font
	for i in range(5):
		var ry: float = y0 + 220.0 + float(i) * 155.0
		draw_rect(Rect2(mid_x - 95.0, ry - 14.0, 190.0, 28.0), Color(0.85, 0.62, 0.14, 0.58), true)
		draw_rect(Rect2(mid_x - 115.0, ry - 5.0, 230.0, 10.0), Color(1.0, 0.88, 0.28, 0.80), true)
		if font != null:
			draw_string(font, Vector2(mid_x - 90.0, ry + 5.0), "KCD JUMP CALIBRATION · TIER %d" % (5 - i), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 11, Color(0.08, 0.08, 0.04, 0.95))

func _draw_r05_deployment_arena(x0: float, y0: float, x1: float, y1: float, w: float, _h: float) -> void:
	# Main Executive Deployment Hall & Presentation Arena (Sảnh Thoát / Sàn Triển Khai — R05)
	_draw_gradient_box(x0, y0, x1, y1, Color(0.02, 0.05, 0.15, 0.98), Color(0.05, 0.12, 0.24, 0.99))

	# Panoramic High-Tech Observation Windows overlooking Hanoi Skyline
	var wx: float = x0 + 110.0
	while wx < x1 - 240.0:
		draw_rect(Rect2(wx, y0 + 90.0, 250.0, 540.0), Color(0.04, 0.14, 0.30, 0.62), true)
		draw_rect(Rect2(wx, y0 + 90.0, 250.0, 540.0), Color(0.35, 0.82, 1.0, 0.48), false, 3.0)
		wx += 330.0

	# Giant Central "S" Holographic Presentation Wall (Màn Hình Lớn "S")
	var scr_x: float = x0 + w * 0.48 - 340.0
	var scr_y: float = y0 + 210.0
	var scr_w: float = 680.0
	var scr_h: float = 340.0
	draw_rect(Rect2(scr_x - 12.0, scr_y - 12.0, scr_w + 24.0, scr_h + 24.0), Color(0.10, 0.22, 0.38, 0.96), true)
	draw_rect(Rect2(scr_x, scr_y, scr_w, scr_h), Color(0.02, 0.26, 0.58, 0.95), true)
	draw_rect(Rect2(scr_x, scr_y, scr_w, scr_h), Color(0.38, 0.92, 1.0, 0.92), false, 4.0)
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(scr_x, scr_y + 215.0), "S", HORIZONTAL_ALIGNMENT_CENTER, scr_w, 160, Color(0.65, 0.98, 1.0, 0.96))
		draw_string(font, Vector2(scr_x, scr_y + 295.0), "CHRONICLES OF S — DEPLOYMENT HALL (SÀN TRIỂN KHAI)", HORIZONTAL_ALIGNMENT_CENTER, scr_w, 16, Color(0.55, 0.92, 1.0, 0.88))

	# Overhead Arena Spotlights
	for i in range(5):
		var lx: float = x0 + 240.0 + float(i) * (w - 480.0) / 4.0
		var beam := PackedVector2Array([
			Vector2(lx - 20.0, y0 + 40.0),
			Vector2(lx + 20.0, y0 + 40.0),
			Vector2(lx + 140.0, y1 - 80.0),
			Vector2(lx - 140.0, y1 - 80.0)
		])
		draw_colored_polygon(beam, Color(0.32, 0.85, 1.0, 0.09))

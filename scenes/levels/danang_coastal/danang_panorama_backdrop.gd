@tool
extends Node2D
class_name DanangPanoramaBackdrop

@export var map_width: float = 8250.0
@export var map_height: float = 1520.0
@export var single_zone_id: String = ""
@export var single_zone_width: float = 0.0
@export var zone_offset: Vector2 = Vector2.ZERO

## Vẽ nền tổng thể Map 2 (Room 6–10 + Khoang Bảo Trì Bí Mật) bằng ảnh pixel art riêng cho từng khu,
## vừa khít khung từng R, giữ đúng tỉ lệ ảnh và không lặp tile.

const BG_TEXTURES := {
	"GLOBAL_PANO": "res://assets/backgrounds/danang/bg_global_map2_panorama.jpg",
	"GLOBAL_FAR": "res://assets/backgrounds/danang/bg_global_map2_layer1_far.png",
	"GLOBAL_MID": "res://assets/backgrounds/danang/bg_global_map2_layer2_mid.png",
	"GLOBAL_NEAR": "res://assets/backgrounds/danang/bg_global_map2_layer3_near.png",
	"R06": "res://assets/backgrounds/danang/bg_r06_beach_shipwreck.jpg",
	"R07": "res://assets/backgrounds/danang/bg_r07_ship_interior_sbeam.jpg",
	"R08": "res://assets/backgrounds/danang/bg_r08_rocky_lighthouse_kcd.jpg",
	"R09": "res://assets/backgrounds/danang/bg_r09_boss_iphone6_arena.jpg",
	"R10": "res://assets/backgrounds/danang/bg_r10_dragon_bridge_pillars.jpg",
	"Secret": "res://assets/backgrounds/danang/bg_secret_maintenance_crystal.jpg",
}

const ZONE_BANDS := [
	{
		"id": "R06",
		"x0": 0.0, "x1": 1536.0, "y0": -48.0, "y1": 636.0,
		"bg_rect": Rect2(0.0, -48.0, 1536.0, 684.0),
		"bg_tint": Color(1.0, 1.0, 1.0, 1.0),
		"sky": Color(0.42, 0.20, 0.48), "sea": Color(0.04, 0.22, 0.48),
		"accent": Color(1.0, 0.65, 0.25),
		"title": "ROOM 6 · VEN BIỂN HOÀNG HÔN & CÁP TREO (S3 · P1)",
	},
	{
		"id": "R07",
		"x0": 1536.0, "x1": 2496.0, "y0": -10.0, "y1": 674.0,
		"bg_rect": Rect2(1536.0, -10.0, 960.0, 608.0),
		"bg_tint": Color(1.0, 1.0, 1.0, 1.0),
		"sky": Color(0.04, 0.06, 0.15), "sea": Color(0.04, 0.10, 0.20),
		"accent": Color(0.28, 0.98, 0.88),
		"title": "ROOM 7 · TRÊN TÀU: MỞ RƯƠNG (S3 · P2)",
	},
	{
		"id": "R08",
		"x0": 2496.0, "x1": 4224.0, "y0": -10.0, "y1": 672.0,
		"bg_rect": Rect2(2496.0, -10.0, 1728.0, 682.0),
		"bg_tint": Color(1.0, 1.0, 1.0, 1.0),
		"sky": Color(0.0, 0.40, 0.92), "sea": Color(0.0, 0.26, 0.50),
		"accent": Color(1.0, 0.60, 0.25),
		"title": "ROOM 8 · ĐƯỜNG ĐÁ & TRẠM ĐÊ CẦU RỒNG (S4)",
	},
	{
		"id": "R09",
		"x0": 4224.0, "x1": 5952.0, "y0": -100.0, "y1": 600.0,
		"bg_rect": Rect2(4224.0, -100.0, 1728.0, 700.0),
		"bg_tint": Color(1.0, 1.0, 1.0, 1.0),
		"sky": Color(0.30, 0.18, 0.42), "sea": Color(0.06, 0.15, 0.32),
		"accent": Color(1.0, 0.35, 0.42),
		"title": "ROOM 9 · ĐẤU TRƯỜNG APPLE ĐÊ BIỂN (BOSS IPHONE 6)",
	},
	{
		"id": "R10",
		"x0": 5952.0, "x1": 8260.0, "y0": 16.0, "y1": 844.0,
		"bg_rect": Rect2(5952.0, 16.0, 2308.0, 828.0),
		"bg_tint": Color(1.0, 1.0, 1.0, 1.0),
		"sky": Color(0.03, 0.05, 0.15), "sea": Color(0.03, 0.10, 0.24),
		"accent": Color(1.0, 0.82, 0.22),
		"title": "ROOM 10 · CẦU RỒNG: RỒNG LỬA & LEO TRỤ (S5)",
	},
]

const SECRET_BAND := {
	"id": "Secret",
	"bounds": Rect2(6660.0, 930.0, 1250.0, 680.0),
	"bg_rect": Rect2(6660.0, 930.0, 1250.0, 680.0),
	"bg_tint": Color(1.0, 1.0, 1.0, 1.0),
	"accent": Color(0.82, 0.52, 1.0),
	"title": "KHU ẨN · KHOANG BẢO TRÌ DƯỚI GẦM CẦU",
}

var _tex_cache: Dictionary = {}


func get_zone_texture(zone_id: String) -> Texture2D:
	if _tex_cache.has(zone_id):
		return _tex_cache[zone_id] as Texture2D
	var res_path: String = BG_TEXTURES.get(zone_id, "")
	if res_path.is_empty():
		return null
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = load(res_path) as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	_tex_cache[zone_id] = tex
	return tex


func _draw_cover_bg(tex: Texture2D, dst_rect: Rect2, tint: Color) -> void:
	if tex == null or dst_rect.size.x <= 0.0 or dst_rect.size.y <= 0.0:
		return
	draw_texture_rect(tex, dst_rect, false, tint)


func _draw_global_3layer_backdrop(ox: float, oy: float) -> void:
	var gx0 := -160.0 + ox
	var gw := 8560.0
	var tex_pano := get_zone_texture("GLOBAL_PANO")

	if tex_pano:
		# 1. Ảnh Panorama nguyên bản duy nhất bao phủ toàn cảnh bề mặt Đà Nẵng (bầu trời, bờ biển, cầu cống)
		draw_texture_rect(tex_pano, Rect2(gx0, -220.0 + oy, gw, 1080.0), false, Color(1.0, 1.0, 1.0, 1.0))
	else:
		var tex_far := get_zone_texture("GLOBAL_FAR")
		var tex_mid := get_zone_texture("GLOBAL_MID")
		var tex_near := get_zone_texture("GLOBAL_NEAR")

		# Lớp 1 (Far Sky): Bầu trời hoàng hôn Đà Nẵng, Cáp treo Bà Nà Hills & bầu trời đêm sao (Y: -280 .. +400)
		if tex_far:
			draw_texture_rect(tex_far, Rect2(gx0, -280.0 + oy, gw, 680.0), false, Color(1.0, 1.0, 1.0, 0.98))

		# Lớp 2 (Mid City & Dragon Bridge): Cầu Rồng, Vòng quay Sun Wheel & Đường chân trời Đà Nẵng (Y: +140 .. +685)
		if tex_mid:
			draw_texture_rect(tex_mid, Rect2(gx0, 140.0 + oy, gw, 545.0), false, Color(1.0, 1.0, 1.0, 0.98))

		# Lớp 3 (Near Coast & Waves): Sóng biển xanh ngọc, Bãi cát vàng, Ghềnh đá & Rặng dừa (Y: +420 .. +1440)
		if tex_near:
			draw_texture_rect(tex_near, Rect2(gx0, 420.0 + oy, gw, 1020.0), false, Color(1.0, 1.0, 1.0, 0.98))

	# 2. Lớp Nền Thủy Sinh & Địa Tầng Ngầm Bao Phủ Toàn Bộ Bản Đồ Dưới Mực Nước (Y: 820 .. 1600):
	# Loại bỏ hoàn toàn khoảng đen trống, bao bọc toàn bộ chân 4 trụ cầu và Khoang Bảo Trì Bí Mật!
	var sub_y0 := 820.0 + oy
	var sub_h := 780.0
	# Lớp nước sâu thẳm Sông Hàn
	draw_rect(Rect2(gx0, sub_y0, gw, 120.0), Color(0.04, 0.14, 0.26, 0.98), true)
	# Lớp bùn cát đáy sông chuyển tiếp
	draw_rect(Rect2(gx0, sub_y0 + 120.0, gw, 140.0), Color(0.06, 0.10, 0.18, 0.98), true)
	# Tầng đá nền & móng hầm kỹ thuật ngầm thành phố (Y: 1080 .. 1600)
	draw_rect(Rect2(gx0, sub_y0 + 260.0, gw, sub_h - 260.0), Color(0.05, 0.07, 0.12, 1.0), true)

	# Các dải phân tầng địa chất & gân kết cấu ngầm chịu lực
	for sy in [sub_y0 + 60.0, sub_y0 + 180.0, sub_y0 + 340.0, sub_y0 + 520.0, sub_y0 + 680.0]:
		draw_line(Vector2(gx0, sy), Vector2(gx0 + gw, sy), Color(0.12, 0.18, 0.28, 0.45), 2.5)
		draw_line(Vector2(gx0, sy + 2.0), Vector2(gx0 + gw, sy + 2.0), Color(0.03, 0.05, 0.08, 0.65), 1.5)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var only_single := not single_zone_id.is_empty()
	var ox := zone_offset.x
	var oy := zone_offset.y

	# 0. Vẽ Background Global Map 2 liền mạch (chỉ vẽ khi chạy Full Map, không vẽ trong room đơn lẻ để tránh lọt viền sky/sea)
	if not only_single:
		var has_scene_global_bg := (get_parent() != null and get_parent().has_node("GlobalBackground_Map2"))
		if not has_scene_global_bg:
			_draw_global_3layer_backdrop(ox, oy)

	var has_pano := (get_zone_texture("GLOBAL_PANO") != null)

	for z in ZONE_BANDS:
		var zid: String = z["id"]
		if only_single and zid != single_zone_id:
			continue
		var x0: float = float(z["x0"]) + ox
		var x1: float = float(z["x1"]) + ox
		var y0: float = float(z["y0"]) + oy
		var y1: float = float(z["y1"]) + oy
		if only_single and single_zone_width > 0.0:
			x1 = x0 + single_zone_width
		var raw_rect: Rect2 = z["bg_rect"]
		var bg_rect := Rect2(raw_rect.position.x + ox, raw_rect.position.y + oy, raw_rect.size.x, raw_rect.size.y)
		if only_single and single_zone_width > 0.0:
			bg_rect.size.x = single_zone_width
		var sky_col: Color = z["sky"]
		var acc: Color = z["accent"]

		# 1. Ảnh nền pixel-art riêng của từng R (khớp 1:1 chính xác với sàn và kiến trúc phòng ban đầu)
		draw_rect(Rect2(x0, y0, x1 - x0, y1 - y0), Color(sky_col.r * 0.4, sky_col.g * 0.4, sky_col.b * 0.4, 1.0), true)
		var tex := get_zone_texture(zid)
		if tex:
			_draw_cover_bg(tex, bg_rect, z["bg_tint"])
			draw_rect(Rect2(x0, bg_rect.position.y, x1 - x0, 12.0), Color(sky_col.r, sky_col.g, sky_col.b, 0.28), true)

		# 2. Viền phân khu & biển tên R ở đỉnh khung
		draw_line(Vector2(x0, y0 + 8.0), Vector2(x1, y0 + 8.0), Color(acc.r, acc.g, acc.b, 0.5), 3.0)
		if not only_single and x0 > 0.0:
			draw_line(Vector2(x0, y0), Vector2(x0, y1 + 24.0), Color(acc.r, acc.g, acc.b, 0.42), 2.5)

		if font and not only_single:
			draw_rect(Rect2(x0 + 28.0, y0 + 22.0, 410.0, 30.0), Color(0.02, 0.04, 0.09, 0.78), true)
			draw_rect(Rect2(x0 + 28.0, y0 + 22.0, 410.0, 30.0), Color(acc.r, acc.g, acc.b, 0.72), false, 1.5)
			draw_string(font, Vector2(x0 + 40.0, y0 + 42.0), z["title"], HORIZONTAL_ALIGNMENT_LEFT, 390, 14, acc)

	# 4. KHU ẨN — Khoang Bảo Trì Dưới Gầm Cầu (X: 6660..7900, Y: 950..1450)
	if not only_single or single_zone_id == "Secret":
		var raw_sec_rect: Rect2 = SECRET_BAND["bg_rect"]
		var raw_sec_bounds: Rect2 = SECRET_BAND["bounds"]
		var sec_rect := Rect2(raw_sec_rect.position + zone_offset, raw_sec_rect.size)
		var sec_bounds := Rect2(raw_sec_bounds.position + zone_offset, raw_sec_bounds.size)
		var sec_acc: Color = SECRET_BAND["accent"]
		draw_rect(sec_bounds, Color(0.04, 0.03, 0.09, 0.98), true)
		var sec_tex := get_zone_texture("Secret")
		if sec_tex:
			_draw_cover_bg(sec_tex, sec_rect, SECRET_BAND["bg_tint"])
		draw_rect(sec_bounds, Color(sec_acc.r, sec_acc.g, sec_acc.b, 0.58), false, 3.0)
		if font and not only_single:
			draw_rect(Rect2(sec_bounds.position.x + 22.0, sec_bounds.position.y + 16.0, 385.0, 28.0), Color(0.02, 0.03, 0.08, 0.80), true)
			draw_rect(Rect2(sec_bounds.position.x + 22.0, sec_bounds.position.y + 16.0, 385.0, 28.0), Color(sec_acc.r, sec_acc.g, sec_acc.b, 0.72), false, 1.5)
			draw_string(font, Vector2(sec_bounds.position.x + 34.0, sec_bounds.position.y + 35.0), SECRET_BAND["title"], HORIZONTAL_ALIGNMENT_LEFT, 365, 13, sec_acc)

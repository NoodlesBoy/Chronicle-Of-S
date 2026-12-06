@tool
extends RefCounted
class_name DanangRealisticArt

## Asset pixel-art & texture dùng chung cho Map 2 (Đà Nẵng).
const TEX_SHARD_S3: Texture2D = preload("res://assets/items/galaxy_s3_phone.png")
const TEX_SHARD_S4: Texture2D = preload("res://assets/items/galaxy_s4_phone.png")
const TEX_SHARD_S5: Texture2D = preload("res://assets/items/galaxy_s5_phone.png")
const TEX_WARDEN_CHEST: Texture2D = preload("res://assets/items/warden_locked_chest.png")
const TEX_BOSS_IPHONE6: Texture2D = preload("res://assets/characters/boss_iphone6/boss_iphone6_monster.png")

static var _sbeam_tex: ImageTexture = null
static var _rusty_key_tex: ImageTexture = null
static var _steel_deck_tex: ImageTexture = null

static func get_memory_shard_s3_texture() -> Texture2D: return TEX_SHARD_S3
static func get_memory_shard_s4_texture() -> Texture2D: return TEX_SHARD_S4
static func get_memory_shard_s5_texture() -> Texture2D: return TEX_SHARD_S5
static func get_warden_chest_texture() -> Texture2D: return TEX_WARDEN_CHEST
static func get_boss_iphone6_texture() -> Texture2D: return TEX_BOSS_IPHONE6

static func _fill_rect(img: Image, x0: int, y0: int, rw: int, rh: int, c: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for yy in range(maxi(0, y0), mini(h, y0 + rh)):
		for xx in range(maxi(0, x0), mini(w, x0 + rw)):
			img.set_pixel(xx, yy, c)

static func get_sbeam_sword_texture() -> ImageTexture:
	if _sbeam_tex != null:
		return _sbeam_tex
	var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_outer := Color(0.10, 0.88, 0.68, 0.72)
	var c_jade := Color(0.18, 0.98, 0.74, 1.0)
	var c_mint := Color(0.75, 1.0, 0.92, 1.0)
	var c_core := Color(0.96, 1.0, 0.99, 1.0)
	var c_steel := Color(0.18, 0.24, 0.30, 1.0)
	var c_hi := Color(0.42, 0.52, 0.62, 1.0)
	var c_gold := Color(0.95, 0.76, 0.24, 1.0)
	for y in range(4, 43):
		var hw := 1 if y < 8 else (2 if y < 14 else 3)
		_fill_rect(img, 16 - hw - 1, y, hw * 2 + 3, 1, c_outer)
		_fill_rect(img, 16 - hw, y, hw * 2 + 1, 1, c_jade)
		if y >= 10:
			img.set_pixel(15, y, c_hi if y % 4 == 0 else c_steel)
			img.set_pixel(16, y, c_mint)
		else:
			img.set_pixel(16, y, c_core)
		img.set_pixel(16 + hw, y, c_mint)
		if hw >= 2:
			img.set_pixel(16, y, c_core)
	img.set_pixel(16, 2, c_core); img.set_pixel(16, 3, c_core)
	img.set_pixel(15, 3, c_mint); img.set_pixel(17, 3, c_mint)
	_fill_rect(img, 7, 43, 18, 3, c_gold)
	_fill_rect(img, 5, 42, 4, 2, c_gold); _fill_rect(img, 23, 42, 4, 2, c_gold)
	_fill_rect(img, 9, 46, 14, 2, Color(0.58, 0.40, 0.12, 1.0))
	_fill_rect(img, 14, 43, 4, 4, c_jade)
	img.set_pixel(15, 44, c_core); img.set_pixel(16, 44, c_core)
	_fill_rect(img, 14, 48, 4, 11, Color(0.10, 0.13, 0.18, 1.0))
	for gy in [50, 53, 56]:
		_fill_rect(img, 14, gy, 4, 1, c_hi)
	_fill_rect(img, 13, 59, 6, 3, c_gold)
	_fill_rect(img, 14, 60, 4, 1, c_jade)
	_sbeam_tex = ImageTexture.create_from_image(img)
	return _sbeam_tex

static func get_rusty_key_texture() -> ImageTexture:
	if _rusty_key_tex != null:
		return _rusty_key_tex
	var img := Image.create(32, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_iron := Color(0.42, 0.45, 0.50, 1.0)
	var c_hi := Color(0.68, 0.72, 0.78, 1.0)
	var c_rust := Color(0.62, 0.30, 0.14, 1.0)
	for y in range(4, 16):
		for x in range(2, 13):
			var d := Vector2(x - 7, y - 10).length()
			if d >= 3.0 and d <= 5.4:
				img.set_pixel(x, y, c_rust if (x + y) % 3 == 0 else c_iron)
			elif d > 5.4 and d <= 6.2:
				img.set_pixel(x, y, Color(0.10, 0.09, 0.11, 1.0))
	img.set_pixel(5, 6, c_hi); img.set_pixel(6, 6, c_hi)
	_fill_rect(img, 12, 8, 17, 4, c_iron)
	_fill_rect(img, 12, 8, 17, 1, c_hi)
	_fill_rect(img, 16, 9, 4, 2, c_rust); _fill_rect(img, 23, 10, 3, 2, c_rust)
	_fill_rect(img, 21, 12, 3, 5, c_iron); _fill_rect(img, 22, 14, 2, 2, c_rust)
	_fill_rect(img, 26, 12, 3, 6, c_iron); _fill_rect(img, 25, 15, 2, 2, c_hi)
	_rusty_key_tex = ImageTexture.create_from_image(img)
	return _rusty_key_tex

static func get_ship_steel_deck_texture() -> ImageTexture:
	if _steel_deck_tex != null:
		return _steel_deck_tex
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var row_noise := sin(float(y) * 0.9) * 0.025 + cos(float(y) * 2.3) * 0.015
		for x in range(w):
			var base_v := 0.24 + row_noise + sin(float(x) * 0.35 + float(y) * 0.7) * 0.020
			base_v += -0.09 if x == 0 else (0.06 if x == 1 else 0.0)
			img.set_pixel(x, y, Color(base_v * 0.92, base_v * 0.98, base_v * 1.08, 1.0))
	for cy in [8, 24, 40, 56]:
		for cx in [8, 24, 40, 56]:
			var ang := PI * 0.25 if ((int(cx) / 16 + int(cy) / 16) % 2) == 0 else -PI * 0.25
			var ca := cos(ang); var sa := sin(ang)
			for dy in range(-5, 6):
				for dx in range(-5, 6):
					var lx := float(dx) * ca - float(dy) * sa
					var ly := float(dx) * sa + float(dy) * ca
					var ell := (lx * lx) / 14.0 + (ly * ly) / 3.8
					if ell <= 1.0:
						var lv := clampf(0.46 - float(dx + dy) * 0.11, 0.14, 0.72)
						img.set_pixel(posmod(cx + dx, w), posmod(cy + dy, h), Color(lv * 0.94, lv * 0.99, lv * 1.06, 1.0))
					elif ell <= 1.45 and (dx + dy) > 0:
						img.set_pixel(posmod(cx + dx, w), posmod(cy + dy, h), Color(0.11, 0.13, 0.17, 1.0))
	for by in [12, 48]:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var v := 0.10 if (dx == 0 and dy == 0) else 0.42
				img.set_pixel(3 + dx, by + dy, Color(v, v * 1.04, v * 1.1, 1.0))
	_steel_deck_tex = ImageTexture.create_from_image(img)
	return _steel_deck_tex

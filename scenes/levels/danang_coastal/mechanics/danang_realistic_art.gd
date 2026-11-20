@tool
extends RefCounted
class_name DanangRealisticArt

## Tạo các asset pixel-art chân thực (Gươm S-Beam xanh ngọc, Mảnh Ký Ức S3, Chìa Khóa Rỉ)
## dùng chung cho vật phẩm khoang tàu R07, VFX đổi vũ khí và hội thoại/gợi ý.

static var _sbeam_tex: ImageTexture = null
static var _shard_s3_tex: Texture2D = null
static var _shard_s4_tex: Texture2D = null
static var _shard_s5_tex: Texture2D = null
static var _warden_chest_tex: Texture2D = null
static var _boss_iphone6_tex: Texture2D = null
static var _rusty_key_tex: ImageTexture = null
static var _steel_deck_tex: ImageTexture = null

static func get_sbeam_sword_texture() -> ImageTexture:
	if _sbeam_tex != null:
		return _sbeam_tex
	var w := 32
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var px := func(x: int, y: int, c: Color) -> void:
		if x >= 0 and x < w and y >= 0 and y < h:
			img.set_pixel(x, y, c)
	var rect := func(x0: int, y0: int, rw: int, rh: int, c: Color) -> void:
		for yy in range(y0, y0 + rh):
			for xx in range(x0, x0 + rw):
				px.call(xx, yy, c)

	var col_jade_outer := Color(0.10, 0.88, 0.68, 0.72)
	var col_jade := Color(0.18, 0.98, 0.74, 1.0)
	var col_mint := Color(0.75, 1.0, 0.92, 1.0)
	var col_core := Color(0.96, 1.0, 0.99, 1.0)
	var col_steel := Color(0.18, 0.24, 0.30, 1.0)
	var col_steel_hi := Color(0.42, 0.52, 0.62, 1.0)
	var col_gold := Color(0.95, 0.76, 0.24, 1.0)
	var col_gold_dk := Color(0.58, 0.40, 0.12, 1.0)
	var col_grip := Color(0.10, 0.13, 0.18, 1.0)

	# Lưỡi kiếm S-Beam phát sáng xanh ngọc (nhọn dần về mũi ở phía trên)
	for y in range(4, 43):
		var half_w := 1 if y < 8 else (2 if y < 14 else 3)
		for x in range(16 - half_w - 1, 16 + half_w + 2):
			px.call(x, y, col_jade_outer)
		for x in range(16 - half_w, 16 + half_w + 1):
			px.call(x, y, col_jade)
		# Sống kiếm thép công nghệ + rãnh năng lượng trung tâm
		if y >= 10:
			px.call(15, y, col_steel)
			px.call(16, y, col_mint)
			if y % 4 == 0:
				px.call(15, y, col_steel_hi)
		else:
			px.call(16, y, col_core)
		px.call(16 + half_w, y, col_mint)
		if half_w >= 2:
			px.call(16, y, col_core)

	# Mũi kiếm chói trắng-ngọc
	px.call(16, 2, col_core)
	px.call(16, 3, col_core)
	px.call(15, 3, col_mint)
	px.call(17, 3, col_mint)

	# Chắn tay cánh chim chữ S mạ vàng & lõi ngọc
	rect.call(7, 43, 18, 3, col_gold)
	rect.call(5, 42, 4, 2, col_gold)
	rect.call(23, 42, 4, 2, col_gold)
	rect.call(9, 46, 14, 2, col_gold_dk)
	rect.call(14, 43, 4, 4, col_jade)
	px.call(15, 44, col_core)
	px.call(16, 44, col_core)

	# Chuôi kiếm bọc dây công nghệ + nút tròn đáy
	rect.call(14, 48, 4, 11, col_grip)
	for gy in [50, 53, 56]:
		rect.call(14, gy, 4, 1, col_steel_hi)
	rect.call(13, 59, 6, 3, col_gold)
	rect.call(14, 60, 4, 1, col_jade)

	_sbeam_tex = ImageTexture.create_from_image(img)
	return _sbeam_tex

static func get_memory_shard_s3_texture() -> Texture2D:
	if _shard_s3_tex != null:
		return _shard_s3_tex
	if ResourceLoader.exists("res://assets/items/galaxy_s3_phone.png"):
		var loaded := load("res://assets/items/galaxy_s3_phone.png") as Texture2D
		if loaded != null:
			_shard_s3_tex = loaded
			return _shard_s3_tex
	var img := Image.new()
	if img.load("res://assets/items/galaxy_s3_phone.png") == OK:
		_shard_s3_tex = ImageTexture.create_from_image(img)
		return _shard_s3_tex
	if img.load("e:/Duyet/Godot/Nine Sols Sam/assets/items/galaxy_s3_phone.png") == OK:
		_shard_s3_tex = ImageTexture.create_from_image(img)
		return _shard_s3_tex
	return _shard_s3_tex

static func get_memory_shard_s4_texture() -> Texture2D:
	if _shard_s4_tex != null:
		return _shard_s4_tex
	if ResourceLoader.exists("res://assets/items/galaxy_s4_phone.png"):
		var loaded := load("res://assets/items/galaxy_s4_phone.png") as Texture2D
		if loaded != null:
			_shard_s4_tex = loaded
			return _shard_s4_tex
	var img := Image.new()
	if img.load("res://assets/items/galaxy_s4_phone.png") == OK:
		_shard_s4_tex = ImageTexture.create_from_image(img)
		return _shard_s4_tex
	if img.load("e:/Duyet/Godot/Nine Sols Sam/assets/items/galaxy_s4_phone.png") == OK:
		_shard_s4_tex = ImageTexture.create_from_image(img)
		return _shard_s4_tex
	return _shard_s4_tex

static func get_memory_shard_s5_texture() -> Texture2D:
	if _shard_s5_tex != null:
		return _shard_s5_tex
	if ResourceLoader.exists("res://assets/items/galaxy_s5_phone.png"):
		var loaded := load("res://assets/items/galaxy_s5_phone.png") as Texture2D
		if loaded != null:
			_shard_s5_tex = loaded
			return _shard_s5_tex
	var img := Image.new()
	if img.load("res://assets/items/galaxy_s5_phone.png") == OK:
		_shard_s5_tex = ImageTexture.create_from_image(img)
		return _shard_s5_tex
	if img.load("e:/Duyet/Godot/Nine Sols Sam/assets/items/galaxy_s5_phone.png") == OK:
		_shard_s5_tex = ImageTexture.create_from_image(img)
		return _shard_s5_tex
	return _shard_s5_tex

static func get_warden_chest_texture() -> Texture2D:
	if _warden_chest_tex != null:
		return _warden_chest_tex
	if ResourceLoader.exists("res://assets/items/warden_locked_chest.png"):
		var loaded := load("res://assets/items/warden_locked_chest.png") as Texture2D
		if loaded != null:
			_warden_chest_tex = loaded
			return _warden_chest_tex
	var img := Image.new()
	if img.load("res://assets/items/warden_locked_chest.png") == OK:
		_warden_chest_tex = ImageTexture.create_from_image(img)
		return _warden_chest_tex
	if img.load("e:/Duyet/Godot/Nine Sols Sam/assets/items/warden_locked_chest.png") == OK:
		_warden_chest_tex = ImageTexture.create_from_image(img)
		return _warden_chest_tex
	return _warden_chest_tex

static func get_boss_iphone6_texture() -> Texture2D:
	if _boss_iphone6_tex != null:
		return _boss_iphone6_tex
	if ResourceLoader.exists("res://assets/characters/boss_iphone6/boss_iphone6_monster.png"):
		var loaded := load("res://assets/characters/boss_iphone6/boss_iphone6_monster.png") as Texture2D
		if loaded != null:
			_boss_iphone6_tex = loaded
			return _boss_iphone6_tex
	var img := Image.new()
	if img.load("res://assets/characters/boss_iphone6/boss_iphone6_monster.png") == OK:
		_boss_iphone6_tex = ImageTexture.create_from_image(img)
		return _boss_iphone6_tex
	if img.load("e:/Duyet/Godot/Nine Sols Sam/assets/characters/boss_iphone6/boss_iphone6_monster.png") == OK:
		_boss_iphone6_tex = ImageTexture.create_from_image(img)
		return _boss_iphone6_tex
	return _boss_iphone6_tex

static func get_rusty_key_texture() -> ImageTexture:
	if _rusty_key_tex != null:
		return _rusty_key_tex
	var w := 32
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var px := func(x: int, y: int, c: Color) -> void:
		if x >= 0 and x < w and y >= 0 and y < h:
			img.set_pixel(x, y, c)
	var rect := func(x0: int, y0: int, rw: int, rh: int, c: Color) -> void:
		for yy in range(y0, y0 + rh):
			for xx in range(x0, x0 + rw):
				px.call(xx, yy, c)

	var col_iron := Color(0.42, 0.45, 0.50, 1.0)
	var col_iron_hi := Color(0.68, 0.72, 0.78, 1.0)
	var col_rust := Color(0.62, 0.30, 0.14, 1.0)
	var col_outline := Color(0.10, 0.09, 0.11, 1.0)

	# Vòng tay cầm chìa khóa sắt rỉ
	for y in range(4, 16):
		for x in range(2, 13):
			var dist := Vector2(x - 7, y - 10).length()
			if dist >= 3.0 and dist <= 5.4:
				px.call(x, y, col_rust if (x + y) % 3 == 0 else col_iron)
			elif dist > 5.4 and dist <= 6.2:
				px.call(x, y, col_outline)
	px.call(5, 6, col_iron_hi)
	px.call(6, 6, col_iron_hi)

	# Thân trục chìa & vết gỉ sét
	rect.call(12, 8, 17, 4, col_iron)
	rect.call(12, 8, 17, 1, col_iron_hi)
	rect.call(16, 9, 4, 2, col_rust)
	rect.call(23, 10, 3, 2, col_rust)

	# Răng chìa khóa cổ đi sâu xuống dưới
	rect.call(21, 12, 3, 5, col_iron)
	rect.call(22, 14, 2, 2, col_rust)
	rect.call(26, 12, 3, 6, col_iron)
	rect.call(25, 15, 2, 2, col_iron_hi)

	_rusty_key_tex = ImageTexture.create_from_image(img)
	return _rusty_key_tex

static func get_ship_steel_deck_texture() -> ImageTexture:
	if _steel_deck_tex != null:
		return _steel_deck_tex
	# Tấm thép nhám công nghiệp (diamond tread plate) ánh kim thực tế giống khoang tàu
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		# Vệt xước kim loại ngang (brushed metal grain) + ánh sáng gờ trên
		var row_noise := sin(float(y) * 0.9) * 0.025 + cos(float(y) * 2.3) * 0.015
		for x in range(w):
			var streak := sin(float(x) * 0.35 + float(y) * 0.7) * 0.020
			var base_v := 0.24 + row_noise + streak
			# Đường hàn nối mép trái tấm thép
			if x == 0:
				base_v -= 0.09
			elif x == 1:
				base_v += 0.06
			img.set_pixel(x, y, Color(base_v * 0.92, base_v * 0.98, base_v * 1.08, 1.0))

	# Các gân nổi hình thoi/hạt gạo chống trượt (diamond tread lugs) xếp sole 45° & -45°
	for cy in [8, 24, 40, 56]:
		for cx in [8, 24, 40, 56]:
			var horizontal_lug: bool = ((int(cx) / 16 + int(cy) / 16) % 2) == 0
			var ang := PI * 0.25 if horizontal_lug else -PI * 0.25
			var ca := cos(ang)
			var sa := sin(ang)
			for dy in range(-5, 6):
				for dx in range(-5, 6):
					var lx := float(dx) * ca - float(dy) * sa
					var ly := float(dx) * sa + float(dy) * ca
					var ell := (lx * lx) / 14.0 + (ly * ly) / 3.8
					var px_x := posmod(cx + dx, w)
					var px_y := posmod(cy + dy, h)
					if ell <= 1.0:
						# Mặt trên gân nổi bắt sáng bạc, cạnh dưới hắt bóng tối
						var rim := float(dx + dy) * -0.11
						var lug_v := clampf(0.46 + rim, 0.14, 0.72)
						img.set_pixel(px_x, px_y, Color(lug_v * 0.94, lug_v * 0.99, lug_v * 1.06, 1.0))
					elif ell <= 1.45 and (dx + dy) > 0:
						img.set_pixel(px_x, px_y, Color(0.11, 0.13, 0.17, 1.0))

	# Đinh tán/bu-lông thép gần mép khớp tấm
	for by in [12, 48]:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var v := 0.10 if (dx == 0 and dy == 0) else 0.42
				img.set_pixel(3 + dx, by + dy, Color(v, v * 1.04, v * 1.1, 1.0))

	_steel_deck_tex = ImageTexture.create_from_image(img)
	return _steel_deck_tex

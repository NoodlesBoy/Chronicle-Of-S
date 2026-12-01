@tool
extends Node2D

# Cơ chế Giếng Bí Ẩn R02 (Secret Archive Vertical Well & Fragile Glass Platform):
# 1. Mặt kính trong suốt chịu lực tại x = 1710..1840, y = 1140.
#    - Khi Sam đứng lên mặt kính: đếm ngược 3.0 giây.
#    - Kính rung rinh, vết nứt màu tím/xanh ngọc lan dần theo thời gian.
#    - Hết 3 giây: Mặt kính vỡ vụn với âm thanh "secret_glass_shatter" và Sam rơi xuống đáy giếng!
# 2. Bên dưới mặt kính là đường ống giếng sâu xuống khu bí ẩn (y = 1140..1380) với hiệu ứng
#    luồng năng lượng tím huỳnh quang (Secret Memory Shimmer) bốc lên báo hiệu khu vực bí ẩn.
# 3. Ở đáy giếng luôn có cơ chế THANG ĐẨY KHÍ ÁP (Piston Ejector) để phóng Sam bay ngược lên mặt sàn R02.
# 4. Ngay cạnh giếng (x = 1580..1710) là Bẫy Gai (Spike Hazard). Người chơi có thể nhảy qua cả giếng và gai để sang bờ R03.

const WELL_LEFT_X: float = 1710.0
const WELL_RIGHT_X: float = 1840.0
const WELL_TOP_Y: float = 1140.0
const WELL_BOT_Y: float = 1380.0
const WELL_WIDTH: float = WELL_RIGHT_X - WELL_LEFT_X # 130.0
const WELL_CENTER_X: float = (WELL_LEFT_X + WELL_RIGHT_X) * 0.5 # 1775.0

const BREAK_DELAY: float = 3.0

var _glass_body: StaticBody2D
var _glass_shape: CollisionShape2D
var _glass_broken: bool = false
var _stand_time: float = 0.0
var _sam_on_glass: bool = false
var _anim_time: float = 0.0
var _redraw_accum: float = 0.0
var _crack_lines: Array[PackedVector2Array] = []
var _shatter_pieces: Array[Dictionary] = []
var _piston_cooldown: float = 0.0
var _piston_area: Area2D = null

func _ready() -> void:
	z_index = 2
	_generate_crack_patterns()
	_setup_nodes()
	queue_redraw()

func _generate_crack_patterns() -> void:
	_crack_lines.clear()
	# Tạo sẵn các đường nứt tự nhiên rạn từ tâm mặt kính ra các góc
	var cx: float = WELL_CENTER_X
	var cy: float = WELL_TOP_Y
	var branch1 := PackedVector2Array([Vector2(cx, cy), Vector2(cx - 24, cy - 2), Vector2(cx - 48, cy + 3), Vector2(cx - 62, cy - 1)])
	var branch2 := PackedVector2Array([Vector2(cx, cy), Vector2(cx + 20, cy + 2), Vector2(cx + 45, cy - 2), Vector2(cx + 60, cy + 1)])
	var branch3 := PackedVector2Array([Vector2(cx - 15, cy - 1), Vector2(cx - 30, cy + 5), Vector2(cx - 50, cy + 4)])
	var branch4 := PackedVector2Array([Vector2(cx + 12, cy + 1), Vector2(cx + 28, cy - 4), Vector2(cx + 42, cy - 3)])
	_crack_lines.append(branch1)
	_crack_lines.append(branch2)
	_crack_lines.append(branch3)
	_crack_lines.append(branch4)

func _setup_nodes() -> void:
	for c in get_children():
		c.queue_free()

	# 1. Vật cản vật lý của Mặt Kính (StaticBody2D)
	_glass_body = StaticBody2D.new()
	_glass_body.name = "GlassHatchBody"
	_glass_body.collision_layer = 1
	_glass_body.collision_mask = 0

	_glass_shape = CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(WELL_WIDTH - 6.0, 16.0)
	_glass_shape.shape = box
	_glass_shape.one_way_collision = true
	_glass_body.position = Vector2(WELL_CENTER_X, WELL_TOP_Y + 8.0)
	_glass_body.add_child(_glass_shape)
	add_child(_glass_body)

	# 2. Vùng phát hiện Sam đứng trên mặt kính (Area2D)
	var detect := Area2D.new()
	detect.name = "GlassStandDetector"
	detect.collision_layer = 0
	detect.collision_mask = 2 # Player layer
	var detect_col := CollisionShape2D.new()
	var dbox := RectangleShape2D.new()
	dbox.size = Vector2(WELL_WIDTH - 12.0, 24.0)
	detect_col.shape = dbox
	detect.position = Vector2(WELL_CENTER_X, WELL_TOP_Y - 4.0)
	detect.add_child(detect_col)

	detect.body_entered.connect(func(body):
		if body.is_in_group("player"):
			_sam_on_glass = true
	)
	detect.body_exited.connect(func(body):
		if body.is_in_group("player"):
			_sam_on_glass = false
	)
	add_child(detect)

	# 3. Thang đẩy khí áp ở đáy giếng (Piston Spring Lift Area2D)
	var piston_area := Area2D.new()
	piston_area.name = "BottomPistonEjector"
	piston_area.collision_layer = 0
	piston_area.collision_mask = 2
	var pcol := CollisionShape2D.new()
	var pbox := RectangleShape2D.new()
	pbox.size = Vector2(WELL_WIDTH - 8.0, 52.0)
	pcol.shape = pbox
	piston_area.position = Vector2(WELL_CENTER_X, WELL_BOT_Y - 20.0)
	piston_area.add_child(pcol)

	piston_area.body_entered.connect(_on_piston_triggered)
	add_child(piston_area)
	_piston_area = piston_area

func _on_piston_triggered(body: Node2D) -> void:
	if not body.is_in_group("player") or _piston_cooldown > 0.0:
		return
	var player := body as CharacterBody2D
	if not is_instance_valid(player):
		return
	_piston_cooldown = 0.6
	# Phóng Sam lên vừa đủ độ cao vượt khỏi miệng giếng R02
	player.global_position.y = minf(player.global_position.y, WELL_BOT_Y - 32.0)
	player.velocity.y = -1120.0
	player.velocity.x = 0.0
	player.set("_jump_ascent", true)
	if player.has_method("cancel_attack"):
		player.cancel_attack()
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "vortex_chiu", 0.02)
		gm.call("play_sfx", "dash_whoosh", 0.04)
	if gm != null and gm.has_signal("notice"):
		gm.emit_signal("notice", "💨 THANG ĐẨY KHÍ ÁP ĐÁY GIẾNG: PHÓNG SAM LÊN SÀN R02!")
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 7.0, 0.22)

func _process(dt: float) -> void:
	_anim_time += dt
	if _piston_cooldown > 0.0:
		_piston_cooldown = maxf(0.0, _piston_cooldown - dt)

	# Kiểm tra nếu Sam đang đứng trên bệ đẩy đáy giếng khi hết cooldown
	if _piston_cooldown <= 0.0 and is_instance_valid(_piston_area):
		for b in _piston_area.get_overlapping_bodies():
			if b.is_in_group("player"):
				_on_piston_triggered(b)
				break

	# Quản lý đếm giờ nứt vỡ mặt kính
	if not _glass_broken:
		if _sam_on_glass:
			_stand_time += dt
			# Rung lắc mặt kính khi sắp vỡ
			if _stand_time > 1.2:
				var shake := sin(_stand_time * 48.0) * minf(3.5, (_stand_time - 1.2) * 2.0)
				if is_instance_valid(_glass_body):
					_glass_body.position.x = WELL_CENTER_X + shake
			if _stand_time >= BREAK_DELAY:
				_shatter_glass()
		else:
			# Nếu Sam nhảy đi, mặt kính tự phục hồi từ từ
			_stand_time = maxf(0.0, _stand_time - dt * 1.5)
			if is_instance_valid(_glass_body):
				_glass_body.position.x = WELL_CENTER_X
	else:
		# Hiệu ứng các mảnh kính vỡ rơi xuống đáy giếng
		var active_pieces := false
		for piece in _shatter_pieces:
			var p_pos: Vector2 = piece["pos"]
			var p_vel: Vector2 = piece["vel"]
			if p_pos.y < WELL_BOT_Y:
				p_vel.y += 980.0 * dt
				p_pos += p_vel * dt
				piece["pos"] = p_pos
				piece["vel"] = p_vel
				piece["rot"] = float(piece["rot"]) + float(piece["spin"]) * dt
				active_pieces = true
		if not active_pieces and _shatter_pieces.size() > 0:
			_shatter_pieces.clear()

	var active_anim := _sam_on_glass or _stand_time > 0.0 or not _shatter_pieces.is_empty()
	_redraw_accum += dt
	if active_anim or _redraw_accum >= 0.066:
		_redraw_accum = 0.0
		queue_redraw()

func _shatter_glass() -> void:
	_glass_broken = true
	if is_instance_valid(_glass_body):
		_glass_body.collision_layer = 0
		_glass_shape.set_deferred("disabled", true)
	if is_instance_valid(_glass_body):
		_glass_body.position.x = WELL_CENTER_X

	# Sinh các mảnh kính vỡ vụn
	_shatter_pieces.clear()
	for i in range(12):
		var px: float = WELL_LEFT_X + randf_range(8.0, WELL_WIDTH - 8.0)
		var py: float = WELL_TOP_Y + randf_range(0.0, 12.0)
		var vx: float = randf_range(-80.0, 80.0)
		var vy: float = randf_range(20.0, 160.0)
		var sz: float = randf_range(6.0, 14.0)
		var sp: float = randf_range(-12.0, 12.0)
		_shatter_pieces.append({"pos": Vector2(px, py), "vel": Vector2(vx, vy), "rot": 0.0, "spin": sp, "size": sz})

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "secret_glass_shatter", 0.01)
	if gm != null and gm.has_signal("notice"):
		gm.emit_signal("notice", "💥 MẶT KÍNH ĐÃ VỠ! SAM RƠI XUỐNG ĐÁY GIẾNG KHU BÍ ẨN!")
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 9.0, 0.3)

func _draw() -> void:
	# 1. Vách Thép hai bên lòng giếng (đồng bộ tông thép tối + viền cyan R02)
	var well_h: float = WELL_BOT_Y - WELL_TOP_Y
	var wall_thick: float = 16.0

	draw_rect(Rect2(WELL_LEFT_X - wall_thick, WELL_TOP_Y, wall_thick, well_h), Color(0.06, 0.14, 0.16, 0.98), true)
	draw_line(Vector2(WELL_LEFT_X, WELL_TOP_Y), Vector2(WELL_LEFT_X, WELL_BOT_Y), Color(0.28, 0.9, 0.78, 0.85), 2.0)

	draw_rect(Rect2(WELL_RIGHT_X, WELL_TOP_Y, wall_thick, well_h), Color(0.06, 0.14, 0.16, 0.98), true)
	draw_line(Vector2(WELL_RIGHT_X, WELL_TOP_Y), Vector2(WELL_RIGHT_X, WELL_BOT_Y), Color(0.28, 0.9, 0.78, 0.85), 2.0)

	# 2. Lòng giếng tối & luồng khí áp cyan-teal nhẹ
	var ray_pulse: float = (sin(_anim_time * 3.5) + 1.0) * 0.5
	var ray_alpha: float = 0.14 + ray_pulse * 0.12
	var well_rect := Rect2(WELL_LEFT_X, WELL_TOP_Y, WELL_WIDTH, well_h)
	draw_rect(well_rect, Color(0.03, 0.07, 0.09, 0.88), true)

	for i in range(4):
		var rx: float = WELL_LEFT_X + 18.0 + float(i) * 32.0 + sin(_anim_time * 2.0 + float(i)) * 4.0
		var r_alpha: float = ray_alpha * (0.6 + 0.4 * sin(_anim_time * 4.0 + float(i) * 1.5))
		draw_line(Vector2(rx, WELL_BOT_Y - 20.0), Vector2(rx, WELL_TOP_Y + 18.0), Color(0.28, 0.9, 0.78, r_alpha), 2.0)

	# Các thanh giằng thép ngang dọc giếng
	for wy in [1200.0, 1270.0, 1340.0]:
		draw_line(Vector2(WELL_LEFT_X, wy), Vector2(WELL_RIGHT_X, wy), Color(0.12, 0.24, 0.28, 0.65), 2.0)
		draw_circle(Vector2(WELL_LEFT_X + 6.0, wy), 2.5, Color(0.28, 0.9, 0.78, 0.75))
		draw_circle(Vector2(WELL_RIGHT_X - 6.0, wy), 2.5, Color(0.28, 0.9, 0.78, 0.75))

	# 3. Bệ Đẩy Khí Áp ở đáy giếng
	var piston_y: float = WELL_BOT_Y - 14.0
	var piston_w: float = WELL_WIDTH - 8.0
	var piston_rect := Rect2(WELL_LEFT_X + 4.0, piston_y - 8.0, piston_w, 16.0)
	draw_rect(piston_rect, Color(0.08, 0.18, 0.22, 0.98), true)
	draw_rect(piston_rect, Color(0.28, 0.9, 0.78, 0.9), false, 2.0)
	var arrow_col := Color(0.28, 0.95, 0.82, 0.8 + 0.2 * sin(_anim_time * 6.0))
	draw_line(Vector2(WELL_CENTER_X, piston_y + 4.0), Vector2(WELL_CENTER_X, piston_y - 16.0), arrow_col, 2.5)
	draw_line(Vector2(WELL_CENTER_X - 8.0, piston_y - 9.0), Vector2(WELL_CENTER_X, piston_y - 16.0), arrow_col, 2.2)
	draw_line(Vector2(WELL_CENTER_X + 8.0, piston_y - 9.0), Vector2(WELL_CENTER_X, piston_y - 16.0), arrow_col, 2.2)

	# 4. Phần sàn thép rạn nứt có thể vỡ (khớp phong cách R02)
	if not _glass_broken:
		var floor_rect := Rect2(WELL_LEFT_X, WELL_TOP_Y, WELL_WIDTH, 22.0)
		draw_rect(floor_rect, Color(0.07, 0.15, 0.18, 0.98), true)
		# Đường gân nứt sẵn trên tấm sàn báo hiệu có thể vỡ
		draw_line(Vector2(WELL_LEFT_X + 24.0, WELL_TOP_Y + 3.0), Vector2(WELL_LEFT_X + 42.0, WELL_TOP_Y + 18.0), Color(0.18, 0.45, 0.48, 0.8), 1.8)
		draw_line(Vector2(WELL_CENTER_X - 6.0, WELL_TOP_Y + 4.0), Vector2(WELL_CENTER_X + 12.0, WELL_TOP_Y + 19.0), Color(0.18, 0.45, 0.48, 0.8), 1.8)
		draw_line(Vector2(WELL_RIGHT_X - 30.0, WELL_TOP_Y + 3.0), Vector2(WELL_RIGHT_X - 18.0, WELL_TOP_Y + 17.0), Color(0.18, 0.45, 0.48, 0.8), 1.8)
		var rim_col := Color(0.28, 0.9, 0.78, 0.95)
		if _sam_on_glass:
			var danger_t: float = clampf(_stand_time / BREAK_DELAY, 0.0, 1.0)
			rim_col = lerp(Color(0.28, 0.9, 0.78, 0.95), Color(1.0, 0.35, 0.32, 1.0), danger_t)
		draw_line(Vector2(WELL_LEFT_X, WELL_TOP_Y + 1.0), Vector2(WELL_RIGHT_X, WELL_TOP_Y + 1.0), rim_col, 2.5)
		draw_rect(floor_rect, Color(rim_col.r, rim_col.g, rim_col.b, 0.55), false, 1.5)

		if _stand_time > 0.1:
			var crack_ratio: float = clampf(_stand_time / BREAK_DELAY, 0.0, 1.0)
			var crack_col := Color(1.0, 0.65, 0.35, 0.85 + 0.15 * sin(_anim_time * 20.0))
			for branch in _crack_lines:
				var pts_count: int = maxi(2, int(ceil(float(branch.size()) * crack_ratio)))
				var draw_pts := PackedVector2Array()
				for k in range(pts_count):
					draw_pts.append(branch[k])
				draw_polyline(draw_pts, crack_col, 2.2)
	else:
		for piece in _shatter_pieces:
			var pos: Vector2 = piece["pos"]
			var sz: float = float(piece["size"])
			var r: float = float(piece["rot"])
			var p1 := pos + Vector2(-sz, -sz).rotated(r)
			var p2 := pos + Vector2(sz, -sz * 0.5).rotated(r)
			var p3 := pos + Vector2(0.0, sz).rotated(r)
			var poly := PackedVector2Array([p1, p2, p3])
			draw_colored_polygon(poly, Color(0.09, 0.2, 0.24, 0.9))
			draw_polyline(poly, Color(0.28, 0.9, 0.78, 0.9), 1.5)

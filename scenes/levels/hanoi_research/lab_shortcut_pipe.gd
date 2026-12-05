@tool
extends Node2D

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")
const HATCH_ART := preload("res://scenes/vfx/map1_ultra/hatch_art.gd")

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

# Đường Ống Thí Nghiệm Khí Áp Cũ Kỹ (Heavy Industrial Pneumatic Shortcut Pipe) nối từ R04 thẳng xuống R01.
# - Thiết kế gân guốc, cơ khí đúc, vết rỉ sét oxy hóa, dây conduit xoắn ốc và đồng hồ áp suất cơ học.
# - Miệng ống ở R04 có Nắp Hầm Khí Áp (Pneumatic Bio-Hatch) CHỈ MỞ KHI ĐÃ HỌC DOUBLE JUMP.
# - Khi Sam rơi bên trong lòng ống, phát tiếng gió hút rùng rợn ("pipe_wind_suction")
#   kèm hiệu ứng luồng khí xoáy và tiếng "UỲNH!" khi tiếp đất ở R01.

const PIPE_CENTER_X: float = 5450.0
const PIPE_INNER_HALF_W: float = 18.0
const PIPE_WALL_THICK: float = 8.0
const PIPE_TOP_Y: float = -1180.0
const PIPE_BOTTOM_Y: float = 820.0

var _hatch_body: StaticBody2D
var _hatch_shape: CollisionShape2D
var _hatch_open: bool = false
var _hatch_retraction := 0.0
var _time: float = 0.0
var _wind_sfx_timer: float = 0.0
var _sam_in_pipe: bool = false
var _status_label: Label
var _is_r01_only: bool = false
var _is_r04_only: bool = false
var _exhaust_mist: GPUParticles2D = null

func _ready() -> void:
	z_index = 8
	var p := get_parent()
	if p != null:
		var has_r01: bool = p.get_node_or_null("Khu_R01_BuongTrungSinh") != null
		var has_r04: bool = p.get_node_or_null("Khu_R04_KhuThuNghiem") != null
		_is_r01_only = has_r01 and not has_r04
		_is_r04_only = has_r04 and not has_r01
	_build_pipe_collisions()
	queue_redraw()

func _build_pipe_collisions() -> void:
	for c in get_children():
		c.queue_free()

	var pipe_top: float = 330.0 if _is_r01_only else PIPE_TOP_Y
	var pipe_bot: float = -700.0 if _is_r04_only else PIPE_BOTTOM_Y
	var pipe_h: float = pipe_bot - pipe_top

	# 1. Vách chắn kín hoàn toàn phía bên phải R03 (sau lưng Boss HTC One M7) từ y = -820 xuống y = +400 (chỉ khi có R03/R04)
	if not _is_r01_only:
		var r03_seal := StaticBody2D.new()
		r03_seal.name = "R03_RightBulkheadSeal"
		r03_seal.collision_layer = 1
		r03_seal.collision_mask = 0
		var r03_shape := CollisionShape2D.new()
		var r03_rect := RectangleShape2D.new()
		r03_rect.size = Vector2(80.0, 1220.0)
		r03_shape.shape = r03_rect
		r03_seal.position = Vector2(3560.0, -210.0)
		r03_seal.add_child(r03_shape)
		add_child(r03_seal)

	# 2. Thành ống bên TRÁI
	var left_wall := StaticBody2D.new()
	left_wall.name = "PipeLeftWall"
	left_wall.collision_layer = 1
	left_wall.collision_mask = 0
	var left_shape := CollisionShape2D.new()
	var left_rect := RectangleShape2D.new()
	left_rect.size = Vector2(PIPE_WALL_THICK, pipe_h)
	left_shape.shape = left_rect
	left_wall.position = Vector2(PIPE_CENTER_X - PIPE_INNER_HALF_W - PIPE_WALL_THICK * 0.5, (pipe_top + pipe_bot) * 0.5)
	left_wall.add_child(left_shape)
	add_child(left_wall)

	# 3. Thành ống bên PHẢI
	var right_wall := StaticBody2D.new()
	right_wall.name = "PipeRightWall"
	right_wall.collision_layer = 1
	right_wall.collision_mask = 0
	var right_shape := CollisionShape2D.new()
	var right_rect := RectangleShape2D.new()
	var extra_top: float = 240.0 if not _is_r01_only else 0.0
	right_rect.size = Vector2(PIPE_WALL_THICK, pipe_h + extra_top)
	right_shape.shape = right_rect
	right_wall.position = Vector2(PIPE_CENTER_X + PIPE_INNER_HALF_W + PIPE_WALL_THICK * 0.5, (pipe_top - extra_top + pipe_bot) * 0.5)
	right_wall.add_child(right_shape)
	add_child(right_wall)

	# 4. Nắp Hầm Khí Áp (chỉ trên miệng ống ở R04)
	if not _is_r01_only:
		_hatch_body = StaticBody2D.new()
		_hatch_body.name = "DoubleJumpPipeHatch"
		_hatch_body.collision_layer = 1
		_hatch_body.collision_mask = 0
		_hatch_shape = CollisionShape2D.new()
		var hatch_rect := RectangleShape2D.new()
		hatch_rect.size = Vector2((PIPE_INNER_HALF_W + PIPE_WALL_THICK) * 2.0, 32.0)
		_hatch_shape.shape = hatch_rect
		_hatch_body.position = Vector2(PIPE_CENTER_X, PIPE_TOP_Y + 16.0)
		_hatch_body.add_child(_hatch_shape)
		add_child(_hatch_body)

		# 5. Nhãn hướng dẫn trên miệng Đường Ống Thí Nghiệm
		_status_label = Label.new()
		_status_label.position = Vector2(PIPE_CENTER_X - 220.0, PIPE_TOP_Y - 90.0)
		_status_label.size = Vector2(440.0, 64.0)
		_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_status_label.add_theme_font_size_override("font_size", 14)
		_status_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 0.98))
		_status_label.add_theme_constant_override("outline_size", 4)
		add_child(_status_label)
		_update_hatch_label()

	# The outlet only vents during a real transit through the shortcut.
	if not _is_r04_only and not Engine.is_editor_hint():
		_exhaust_mist = VFX_ART.create_mist_emitter(
			10,
			Vector2(18.0, 6.0),
			Vector2(0.0, 72.0),
			1.45,
			Color(0.55, 0.95, 1.0, 0.24),
			Vector2(0.18, 0.42),
			true
		)
		_exhaust_mist.name = "PipeExhaustCryoSteam"
		_exhaust_mist.position = Vector2(PIPE_CENTER_X, PIPE_BOTTOM_Y + 24.0)
		_exhaust_mist.z_index = 2
		_exhaust_mist.preprocess = 0.0
		_exhaust_mist.emitting = false
		add_child(_exhaust_mist)

func _update_hatch_label() -> void:
	if not is_instance_valid(_status_label):
		return
	if _hatch_open:
		_status_label.text = Loc.t("🟢 ĐƯỜNG ỐNG KHÍ ÁP VỀ R01 [ĐÃ MỞ VAN]\n▼ Nhảy Đôi (Double Jump) vào ống để hút về R01 ▼")
		_status_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.72, 1.0))
	else:
		_status_label.text = Loc.t("🔒 ĐƯỜNG ỐNG KHÍ ÁP VỀ R01 [ĐANG KHÓA]\n(Cần học DOUBLE JUMP tại Trạm KCD R04)")
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42, 0.98))

func _process(dt: float) -> void:
	_time += dt
	queue_redraw()
	if Engine.is_editor_hint():
		return

	var gm := get_node_or_null("/root/GameManager")
	var has_dj: bool = gm != null and gm.has_method("has_skill") and bool(gm.call("has_skill", "double_jump"))
	if has_dj and not _hatch_open:
		_hatch_open = true
		if is_instance_valid(_hatch_body):
			_hatch_body.collision_layer = 0
		if is_instance_valid(_hatch_shape):
			_hatch_shape.disabled = true
			_hatch_shape.set_deferred("disabled", true)
		_update_hatch_label()
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "gate_open", 0.02)

	if _hatch_open:
		_hatch_retraction = move_toward(_hatch_retraction, 1.0, dt * 3.6)

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if not is_instance_valid(player):
		return

	var p: Vector2 = player.global_position
	var inside_x: bool = absf(p.x - PIPE_CENTER_X) <= PIPE_INNER_HALF_W + 10.0
	var inside_y: bool = p.y >= PIPE_TOP_Y - 20.0 and p.y <= PIPE_BOTTOM_Y + 40.0

	if inside_x and inside_y and _hatch_open:
		if not _sam_in_pipe:
			_sam_in_pipe = true
			if is_instance_valid(_exhaust_mist):
				_exhaust_mist.emitting = true
			_wind_sfx_timer = 0.0
			if gm != null and gm.has_signal("notice"):
				gm.emit_signal("notice", "🌪️ ĐANG TRƯỢT TRONG ĐƯỜNG ỐNG KHÍ ÁP VỀ R01!")
		# Giữ Sam rơi chuẩn ở tâm đường ống kèm hiệu ứng rung
		player.global_position.x = move_toward(player.global_position.x, PIPE_CENTER_X, 260.0 * dt)
		player.velocity.y = clampf(player.velocity.y, 450.0, 750.0)
		_wind_sfx_timer -= dt
		if _wind_sfx_timer <= 0.0:
			_wind_sfx_timer = 0.42
			if gm != null and gm.has_method("play_sfx"):
				gm.call("play_sfx", "pipe_wind_suction", 0.06)
			var cam := get_tree().get_first_node_in_group("camera_rig")
			if cam != null and cam.has_method("trigger_impulse"):
				cam.call("trigger_impulse", 5.0, 0.18)
	elif _sam_in_pipe:
		_sam_in_pipe = false
		if is_instance_valid(_exhaust_mist):
			_exhaust_mist.emitting = false
		if p.y > PIPE_BOTTOM_Y - 60.0:
			# Văng ra khỏi đáy ống xuống R01 -> phát tiếng UỲNH! + bùng tia áp suất
			VFX_ART.spawn_spark_burst(self, Vector2(PIPE_CENTER_X, PIPE_BOTTOM_Y + 24.0), Vector2.DOWN, 14, Color(0.36, 0.98, 0.92, 1.0), 1.15)
			if gm != null and gm.has_method("play_sfx"):
				gm.call("play_sfx", "land", 0.03)
			var cam := get_tree().get_first_node_in_group("camera_rig")
			if cam != null and cam.has_method("trigger_impulse"):
				cam.call("trigger_impulse", 12.0, 0.24)

func _draw() -> void:
	# 1. Vẽ Vách Chắn Kín R03 (sau lưng HTC One M7 tại x = 3520..3600, y = -820..+400)
	if not _is_r01_only:
		var seal_rect := Rect2(3520.0, -820.0, 80.0, 1220.0)
		SURFACE_ART.plate(self, seal_rect, Color(0.06, 0.11, 0.18, 0.98))
		var sy: float = -800.0
		while sy < 380.0:
			SURFACE_ART.plate(self, Rect2(3524.0, sy, 72.0, 56.0), Color(0.11, 0.18, 0.27, 0.94))
			draw_line(Vector2(3520.0, sy), Vector2(3600.0, sy), Color(0.03, 0.06, 0.10, 0.95), 2.5)
			draw_circle(Vector2(3532.0, sy + 10.0), 2.2, Color(0.32, 0.88, 0.96, 0.75))
			draw_circle(Vector2(3588.0, sy + 10.0), 2.2, Color(0.32, 0.88, 0.96, 0.75))
			sy += 64.0
		draw_rect(seal_rect, Color(0.24, 0.82, 0.96, 0.85), false, 2.6)

	var draw_top_y: float = 330.0 if _is_r01_only else PIPE_TOP_Y
	var draw_bot_y: float = -700.0 if _is_r04_only else PIPE_BOTTOM_Y
	var pipe_left_x: float = PIPE_CENTER_X - PIPE_INNER_HALF_W
	var pipe_right_x: float = PIPE_CENTER_X + PIPE_INNER_HALF_W
	var outer_left_x: float = pipe_left_x - PIPE_WALL_THICK
	var outer_right_x: float = pipe_right_x + PIPE_WALL_THICK
	var total_w: float = outer_right_x - outer_left_x
	var pipe_h: float = draw_bot_y - draw_top_y

	# 2. LÒNG ỐNG KIM LOẠI CŨ KỸ & KÍNH ÁP SUẤT
	# Lớp nền thân ống màu xám kim loại cũ có vết ám khói
	SURFACE_ART.plate(self, Rect2(outer_left_x, draw_top_y, total_w, pipe_h), Color(0.05, 0.08, 0.12, 0.98))
	# Khe lòng ống xuyên thấu tối
	draw_rect(Rect2(pipe_left_x, draw_top_y, PIPE_INNER_HALF_W * 2.0, pipe_h), Color(0.03, 0.10, 0.15, 0.92), true)

	# 3. CÁC MÚI GÂN CƠ KHÍ NỔI KHỐI (Corrugated Heavy Rings) mỗi 24px dọc thân ống
	var segment_y: float = draw_top_y
	while segment_y <= draw_bot_y - 8.0:
		# Đường bóng tối ở dưới múi
		draw_line(Vector2(outer_left_x, segment_y + 16.0), Vector2(outer_right_x, segment_y + 16.0), Color(0.02, 0.03, 0.05, 0.9), 1.8)
		# Vệt rỉ sét oxy hóa ngẫu nhiên dọc theo các khe đốt
		var rust_alpha: float = 0.25 + 0.18 * sin(segment_y * 0.12)
		draw_line(Vector2(outer_left_x + 2.0, segment_y + 17.0), Vector2(outer_left_x + 10.0, segment_y + 17.0), Color(0.42, 0.22, 0.10, rust_alpha), 1.5)
		draw_line(Vector2(outer_right_x - 10.0, segment_y + 17.0), Vector2(outer_right_x - 2.0, segment_y + 17.0), Color(0.35, 0.20, 0.08, rust_alpha), 1.5)
		# Highlight sáng ở đỉnh múi
		draw_line(Vector2(outer_left_x, segment_y + 20.0), Vector2(outer_right_x, segment_y + 20.0), Color(0.20, 0.35, 0.45, 0.75), 1.2)
		segment_y += 24.0

	# 4. HAI THÀNH THÉP ĐÚC DÀY & VIỀN BẢO VỆ
	SURFACE_ART.plate(self, Rect2(outer_left_x, draw_top_y, PIPE_WALL_THICK, pipe_h), Color(0.12, 0.18, 0.26, 0.98))
	SURFACE_ART.plate(self, Rect2(pipe_right_x, draw_top_y, PIPE_WALL_THICK, pipe_h), Color(0.12, 0.18, 0.26, 0.98))
	# Hai đường gân neon cyan chạy dọc thành trong ống
	draw_line(Vector2(pipe_left_x, draw_top_y), Vector2(pipe_left_x, draw_bot_y), Color(0.25, 0.90, 0.85, 0.85), 1.8)
	draw_line(Vector2(pipe_right_x, draw_top_y), Vector2(pipe_right_x, draw_bot_y), Color(0.25, 0.90, 0.85, 0.85), 1.8)
	# Mép ngoài cùng ống có nét viền sẫm kim loại
	draw_line(Vector2(outer_left_x, draw_top_y), Vector2(outer_left_x, draw_bot_y), Color(0.32, 0.45, 0.60, 0.75), 1.5)
	draw_line(Vector2(outer_right_x, draw_top_y), Vector2(outer_right_x, draw_bot_y), Color(0.32, 0.45, 0.60, 0.75), 1.5)

	# 5. DÂY CÁP CONDUIT XOẮN ỐC QUANH THÂN ỐNG (Spiral Biopunk Conduit)
	var spiral_y: float = draw_top_y
	var spiral_h: float = 72.0
	while spiral_y < draw_bot_y - 20.0:
		var p_start := Vector2(outer_left_x - 3.0, spiral_y)
		var p_mid := Vector2(PIPE_CENTER_X, spiral_y + spiral_h * 0.5)
		var p_end := Vector2(outer_right_x + 3.0, spiral_y + spiral_h)
		# Vẽ bóng cáp
		draw_line(p_start + Vector2(0, 2), p_mid + Vector2(0, 2), Color(0.01, 0.02, 0.04, 0.8), 2.5)
		draw_line(p_mid + Vector2(0, 2), p_end + Vector2(0, 2), Color(0.01, 0.02, 0.04, 0.8), 2.5)
		# Lõi cáp đồng cũ
		draw_line(p_start, p_mid, Color(0.72, 0.48, 0.18, 0.92), 2.2)
		draw_line(p_mid, p_end, Color(0.72, 0.48, 0.18, 0.92), 2.2)
		# Đai giữ cáp kim loại
		draw_circle(p_start + Vector2(2, 0), 2.5, Color(0.25, 0.35, 0.45, 0.95))
		draw_circle(p_end - Vector2(2, 0), 2.5, Color(0.25, 0.35, 0.45, 0.95))
		spiral_y += spiral_h

	# 6. HIỆU ỨNG LUỒNG GIÓ XOÁY VÀ HẠT BỤI KHÍ ÁP TRONG LÒNG ỐNG (Tapered Energy Ribbons + Flares)
	var stream_step: float = 86.0
	if _sam_in_pipe:
		var wy := draw_top_y + fmod(_time * 620.0, stream_step)
		var tint := Color(0.42, 1.0, 0.88)
		while wy < draw_bot_y - 24.0:
			var wave_x := sin(wy * 0.045 + _time * 7.5) * 6.5
			var p0 := Vector2(PIPE_CENTER_X + wave_x, wy)
			var p1 := Vector2(PIPE_CENTER_X - wave_x * 0.55, wy + 46.0)
			VFX_ART.draw_energy_beam(self, p0, p1, 14.0, tint, 0.78)
			VFX_ART.draw_optical_flare(self, p1, Vector2(18.0, 10.0), 0.0, tint, 0.50)
			wy += stream_step

	# 7. CÁC VÀNH ĐAI KHÓA ÁP SUẤT GANG ĐÚC (Heavy Clamp Collars) mỗi 120px
	var ring_y: float = draw_top_y + 30.0
	var led_pulse: float = 0.72 + 0.28 * sin(_time * 4.2)
	while ring_y <= draw_bot_y - 10.0:
		var clamp_rect := Rect2(outer_left_x - 5.0, ring_y - 7.0, total_w + 10.0, 14.0)
		SURFACE_ART.plate(self, clamp_rect, Color(0.14, 0.20, 0.28, 0.98))
		# Tai ốc lục giác hai bên
		draw_circle(Vector2(outer_left_x - 2.0, ring_y), 2.2, Color(0.85, 0.75, 0.35, 0.95))
		draw_circle(Vector2(outer_right_x + 2.0, ring_y), 2.2, Color(0.85, 0.75, 0.35, 0.95))
		# Đèn LED trạng thái áp suất + optical flare
		var led_col := Color(0.25, 1.0, 0.68, 1.0) if (_hatch_open or _is_r01_only) else Color(1.0, 0.30, 0.35, 1.0)
		VFX_ART.draw_optical_flare(self, Vector2(PIPE_CENTER_X, ring_y), Vector2(30.0, 12.0), 0.0, led_col, 0.65 * led_pulse)
		draw_circle(Vector2(PIPE_CENTER_X, ring_y), 2.2, Color(1.0, 0.98, 0.95, 0.95))
		ring_y += 120.0

	# 8. ĐỒNG HỒ ĐO ÁP SUẤT CƠ HỌC (Steampunk Mechanical Pressure Gauge)
	var gauge_y: float = (draw_top_y + 160.0) if _is_r01_only else (PIPE_TOP_Y + 120.0)
	var gauge_center := Vector2(outer_left_x - 14.0, gauge_y)
	# Khớp nối đồng hồ vào thân ống
	draw_line(Vector2(outer_left_x, gauge_y), gauge_center, Color(0.60, 0.42, 0.18, 0.95), 4.0)
	# Vỏ đồng thau
	draw_circle(gauge_center, 12.0, Color(0.55, 0.38, 0.15, 0.98))
	draw_circle(gauge_center, 10.0, Color(0.08, 0.12, 0.16, 0.98))
	draw_circle(gauge_center, 12.0, Color(0.85, 0.65, 0.28, 0.9), false, 1.5)
	# Vạch chia áp suất
	for k in range(5):
		var ang := -PI * 0.75 + float(k) * (PI * 0.375)
		var v_in := gauge_center + Vector2(cos(ang), sin(ang)) * 6.5
		var v_out := gauge_center + Vector2(cos(ang), sin(ang)) * 8.5
		draw_line(v_in, v_out, Color(0.85, 0.92, 0.98, 0.8), 1.2)
	# Kim đồng hồ rung rinh theo áp suất
	var needle_jitter: float = sin(_time * 16.0) * 0.18 + cos(_time * 26.0) * 0.10
	var needle_angle: float = (-0.2 if _hatch_open else -1.2) + needle_jitter
	var needle_tip := gauge_center + Vector2(cos(needle_angle), sin(needle_angle)) * 7.5
	draw_line(gauge_center, needle_tip, Color(1.0, 0.28, 0.25, 0.95), 1.6)
	draw_circle(gauge_center, 2.0, Color(0.9, 0.8, 0.3, 1.0))

	if not _is_r01_only:
		var collar_bounds := Rect2(outer_left_x - 12.0, PIPE_TOP_Y - 22.0, total_w + 24.0, 22.0)
		HATCH_ART.draw_part(self, HATCH_ART.COLLAR, collar_bounds)
		if _hatch_retraction < 1.0:
			var travel := smoothstep(0.0, 1.0, _hatch_retraction)
			var cap := Rect2(outer_left_x, PIPE_TOP_Y - travel * 18.0, total_w, 20.0 * (1.0 - travel * 0.45))
			HATCH_ART.draw_part(self, HATCH_ART.LID, cap, Color(1.0, 1.0, 1.0, 1.0 - travel))
		if _hatch_open:
			var mouth := Vector2(PIPE_CENTER_X, PIPE_TOP_Y - 12.0)
			VFX_ART.draw_soft_light(self, mouth, Vector2(92.0, 42.0), Color(0.28, 1.0, 0.78), 0.29 * led_pulse)
			VFX_ART.draw_optical_flare(self, mouth, Vector2(68.0, 12.0), 0.0, Color(0.45, 1.0, 0.88), 0.42 * led_pulse)

	if not _is_r04_only:
		var outlet := Rect2(outer_left_x - 10.0, PIPE_BOTTOM_Y, total_w + 20.0, 22.0)
		draw_set_transform(outlet.get_center(), PI)
		HATCH_ART.draw_part(self, HATCH_ART.COLLAR, Rect2(-outlet.size * 0.5, outlet.size))
		draw_set_transform(Vector2.ZERO)
		# Vành tán khí & luồng sáng xả khí áp dưới đáy vòi loa
		var exit_pt := Vector2(PIPE_CENTER_X, PIPE_BOTTOM_Y + 24.0)
		VFX_ART.draw_soft_light(self, exit_pt + Vector2(0.0, 18.0), Vector2(124.0, 92.0), Color(0.35, 0.95, 1.0, 1.0), 0.30 * led_pulse)
		VFX_ART.draw_optical_flare(self, exit_pt, Vector2(88.0, 18.0), 0.0, Color(0.58, 0.98, 1.0, 1.0), 0.58 * led_pulse)
		# Ốc tán đinh gia cố ở hai bên tai vòi loa
		draw_circle(Vector2(outer_left_x - 6.0, PIPE_BOTTOM_Y + 14.0), 2.0, Color(0.85, 0.75, 0.35, 0.95))
		draw_circle(Vector2(outer_right_x + 6.0, PIPE_BOTTOM_Y + 14.0), 2.0, Color(0.85, 0.75, 0.35, 0.95))

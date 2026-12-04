@tool
extends Node2D

const HATCH_ART := preload("res://scenes/vfx/map1_ultra/hatch_art.gd")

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
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

var _glass_body: StaticBody2D
var _glass_shape: CollisionShape2D
var _glass_broken: bool = false
var _stand_time: float = 0.0
var _sam_on_glass: bool = false
var _anim_time: float = 0.0
var _redraw_accum: float = 0.0
var _piston_cooldown: float = 0.0
var _piston_area: Area2D = null

func _ready() -> void:
	z_index = 2
	_setup_nodes()
	queue_redraw()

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
	VFX_ART.spawn_spark_burst(self, Vector2(WELL_CENTER_X, WELL_BOT_Y - 18.0), Vector2.UP, 18, Color(0.36, 0.98, 0.88, 1.0), 1.3)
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

	var active_anim := _sam_on_glass or _stand_time > 0.0
	_redraw_accum += dt
	if active_anim or _redraw_accum >= 0.066:
		_redraw_accum = 0.0
		queue_redraw()

func _shatter_glass() -> void:
	if _glass_broken:
		return
	_glass_broken = true
	var origin := Vector2(WELL_CENTER_X, WELL_TOP_Y + 7.0)
	HATCH_ART.burst(self, to_global(origin), Vector2(WELL_WIDTH - 12.0, 12.0), Vector2.DOWN, true)
	VFX_ART.spawn_spark_burst(self, origin, Vector2.DOWN, 5, Color(0.67, 0.91, 1.0), 0.44)
	queue_redraw()
	if is_instance_valid(_glass_body):
		_glass_body.collision_layer = 0
		_glass_shape.set_deferred("disabled", true)
	if is_instance_valid(_glass_body):
		_glass_body.position.x = WELL_CENTER_X

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "secret_glass_shatter", 0.01)
	if gm != null and gm.has_signal("notice"):
		gm.emit_signal("notice", "💥 MẶT KÍNH ĐÃ VỠ! SAM RƠI XUỐNG ĐÁY GIẾNG KHU BÍ ẨN!")
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 9.0, 0.3)

func _draw() -> void:
	var well_height := WELL_BOT_Y - WELL_TOP_Y
	var shaft := Rect2(WELL_LEFT_X, WELL_TOP_Y, WELL_WIDTH, well_height)
	HATCH_ART.draw_part(self, HATCH_ART.WELL_BACK, shaft, Color(0.42, 0.48, 0.55))
	HATCH_ART.draw_part(self, HATCH_ART.LEFT_RAIL, Rect2(WELL_LEFT_X - 16.0, WELL_TOP_Y, 16.0, well_height))
	HATCH_ART.draw_part(self, HATCH_ART.RIGHT_RAIL, Rect2(WELL_RIGHT_X, WELL_TOP_Y, 16.0, well_height))

	var pulse := 0.5 + 0.5 * sin(_anim_time * 3.5)
	var piston := Vector2(WELL_CENTER_X, WELL_BOT_Y - 14.0)
	var cyan := Color(0.40, 0.92, 0.93)
	VFX_ART.draw_soft_light(self, piston - Vector2(0.0, 20.0), Vector2(108.0, 87.0), cyan, 0.19 + 0.11 * pulse)
	for i in range(2):
		var phase := fmod(_anim_time * 0.84 + float(i) * 0.51, 1.0)
		var x := WELL_CENTER_X + 16.0 * float(2 * i - 1)
		var y := lerpf(WELL_BOT_Y - 25.0, WELL_TOP_Y + 28.0, phase)
		VFX_ART.draw_energy_beam(self, Vector2(x, y + 26.0), Vector2(x, y), 7.5, cyan, sin(phase * PI) * 0.31)

	HATCH_ART.draw_part(self, HATCH_ART.PISTON, Rect2(WELL_LEFT_X + 4.0, piston.y - 7.0, WELL_WIDTH - 8.0, 17.0))
	VFX_ART.draw_optical_flare(self, piston - Vector2(0.0, 1.0), Vector2(85.0, 12.0), 0.0, cyan, 0.25 + 0.15 * pulse)
	if _piston_cooldown > 0.25:
		var force := (_piston_cooldown - 0.25) / 0.35
		VFX_ART.draw_muzzle_blast(self, piston - Vector2(0.0, 8.0), Vector2.UP,
			102.0, 62.0, Color(0.55, 1.0, 0.92), force * 0.73)

	# Fixed bearings stay on the walls after the load-bearing glass gives way.
	for x in [WELL_LEFT_X - 9.0, WELL_RIGHT_X - 11.0]:
		HATCH_ART.draw_part(self, HATCH_ART.BEARING, Rect2(x, WELL_TOP_Y, 20.0, 18.0))
	if not _glass_broken:
		var hatch_x := _glass_body.position.x - WELL_WIDTH * 0.5 if is_instance_valid(_glass_body) else WELL_LEFT_X
		var stress := clampf(_stand_time / BREAK_DELAY, 0.0, 1.0)
		HATCH_ART.draw_glass_cap(self, Rect2(hatch_x, WELL_TOP_Y, WELL_WIDTH, 19.0), stress)

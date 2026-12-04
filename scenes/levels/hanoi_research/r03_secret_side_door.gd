@tool
extends StaticBody2D

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

## Cửa Phụ Vào Khu Ẩn R03 (R03 Secret Zone Vault Door)
## - Trạng thái 0: Ẩn/ngụy trang khi Sam chưa lưu Checkpoint R03.
## - Trạng thái 1: KHI SAM LƯU CHECKPOINT R03 -> Cửa phụ lập tức hiện ra với điện trường cảnh báo, báo hiệu có Khu Ẩn bị phong tỏa.
## - Trạng thái 2: KHI SAM HẠ BOSS HTC ONE M7 -> Cửa phụ mở toang để Sam đi vào Khu Ẩn lấy Mảnh Dữ Liệu 2/3!

@export var size := Vector2(36.0, 170.0):
	set(value):
		size = Vector2(maxf(value.x, 16.0), maxf(value.y, 32.0))
		if is_node_ready():
			_refresh_collision()
		queue_redraw()

const HTC_BOSS_ID := "r03_htc_one_m7"
const CHECKPOINT_ID := "R03_TRAM_LUU_DAU_TIEN"
const SCAN_SEEN_META := &"r03_west_door_scan_seen"
const DialogueBox = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const KCC_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const SHIELD_SHADER := preload("res://scenes/vfx/map1_ultra/shaders/plasma_barrier_shield.gdshader")

enum DoorState { HIDDEN = 0, LOCKED = 1, OPENED = 2 }

class LaserScanOverlay extends Node2D:
	var emitter_pos := Vector2.ZERO
	var target_pos := Vector2.ZERO
	var scan_t := 0.0
	var alert_mode := false
	var _pulse := 0.0

	func _init() -> void:
		z_index = 40
		process_mode = Node.PROCESS_MODE_ALWAYS
		material = VFX_ART.additive_material()

	func _process(dt: float) -> void:
		_pulse += dt
		queue_redraw()

	func _draw() -> void:
		var half_w := 34.0
		var top_y := target_pos.y - 54.0
		var bot_y := target_pos.y + 56.0
		var sweep := 0.5 - 0.5 * cos(scan_t * TAU)
		var line_y := lerpf(top_y, bot_y, sweep)
		var col := Color(1.0, 0.22, 0.28) if alert_mode else Color(1.0, 0.42, 0.26)

		var left_pt := Vector2(target_pos.x - half_w, line_y)
		var right_pt := Vector2(target_pos.x + half_w, line_y)
		var mid_pt := Vector2(target_pos.x, line_y)

		# Soft volumetric scanner cone + tapered laser edges (zero flat opaque triangle)
		draw_colored_polygon(PackedVector2Array([emitter_pos, left_pt, right_pt]), Color(col.r, col.g, col.b, 0.14))
		VFX_ART.draw_energy_beam(self, emitter_pos, left_pt, 7.0, col, 0.72)
		VFX_ART.draw_energy_beam(self, emitter_pos, right_pt, 7.0, col, 0.72)
		VFX_ART.draw_energy_beam(self, emitter_pos, mid_pt, 18.0, col, 0.26)

		# Glowing horizontal biometric scan bar with white-hot optical flare core
		VFX_ART.draw_energy_beam(self, left_pt - Vector2(8.0, 0.0), right_pt + Vector2(8.0, 0.0), 16.0, col, 0.65)
		VFX_ART.draw_energy_beam(self, left_pt, right_pt, 5.5, Color(1.0, 0.92, 0.90), 0.96)
		VFX_ART.draw_optical_flare(self, mid_pt, Vector2(half_w * 2.8, 22.0), 0.0, col.lightened(0.25), 0.78)

		# Scanner emitter lens flare + alert EMP pulse around Sam
		var flare := 0.85 + 0.15 * sin(_pulse * 14.0)
		VFX_ART.draw_parry_star(self, emitter_pos, 34.0 * flare, _pulse * 2.0, col.lightened(0.35), 0.92)
		VFX_ART.draw_optical_flare(self, emitter_pos, Vector2(56.0, 22.0) * flare, 0.0, col, 0.85)
		if alert_mode:
			var ap := fmod(_pulse * 1.8, 1.0)
			VFX_ART.draw_emp_ring(self, target_pos, lerpf(24.0, 74.0, ap), _pulse * 3.0, Color(1.0, 0.24, 0.30), (1.0 - ap) * 0.85)

		# Glowing targeting corners around Sam
		var b_a := 0.65 + 0.25 * sin(_pulse * 10.0)
		var bx0 := target_pos.x - half_w - 6.0
		var bx1 := target_pos.x + half_w + 6.0
		for corner in [Vector2(bx0, top_y), Vector2(bx1, top_y), Vector2(bx0, bot_y), Vector2(bx1, bot_y)]:
			VFX_ART.draw_optical_flare(self, corner, Vector2(26.0, 12.0), 0.0, col.lightened(0.2), b_a * 0.75)

var current_state: int = DoorState.HIDDEN
var _time: float = 0.0
var _slide_offset: float = 0.0
var _spark_timer: float = 0.0
var _spark_points: Array[PackedVector2Array] = []
var _col_shape: CollisionShape2D = null
var _touch_trigger: Area2D = null
var _cutscene_playing: bool = false
var _notice_cooldown: float = 0.0
var _shield_rect: ColorRect = null

func _ready() -> void:
	_setup_collision()
	_refresh_collision()
	if not Engine.is_editor_hint():
		_setup_shield_shader()
	if Engine.is_editor_hint():
		current_state = DoorState.LOCKED
		queue_redraw()
		return
	_check_initial_state()
	set_process(true)

func _setup_shield_shader() -> void:
	var half := size * 0.5
	_shield_rect = ColorRect.new()
	_shield_rect.name = "CrimsonBarrierFX"
	_shield_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_rect.position = -half
	_shield_rect.size = size
	_shield_rect.z_index = 2
	_shield_rect.visible = false
	var mat := ShaderMaterial.new()
	mat.shader = SHIELD_SHADER
	mat.set_shader_parameter("noise_tex", VFX_ART.noise_multi())
	mat.set_shader_parameter("shield_color", Color(1.0, 0.34, 0.16, 1.0))
	mat.set_shader_parameter("core_color", Color(1.0, 0.90, 0.52, 1.0))
	mat.set_shader_parameter("damage_ratio", 0.35)
	mat.set_shader_parameter("gain", 1.15)
	_shield_rect.material = mat
	add_child(_shield_rect)

func _setup_collision() -> void:
	_col_shape = get_node_or_null("CollisionShape2D")
	if _col_shape == null:
		_col_shape = CollisionShape2D.new()
		_col_shape.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = size
		_col_shape.shape = rect
		add_child(_col_shape)
	_touch_trigger = get_node_or_null("TouchTrigger") as Area2D
	if _touch_trigger == null and not Engine.is_editor_hint():
		_touch_trigger = Area2D.new()
		_touch_trigger.name = "TouchTrigger"
		_touch_trigger.collision_layer = 0
		_touch_trigger.collision_mask = 2
		_touch_trigger.monitorable = false
		var tshape := CollisionShape2D.new()
		var trect := RectangleShape2D.new()
		trect.size = size + Vector2(36.0, 0.0)
		tshape.shape = trect
		_touch_trigger.add_child(tshape)
		add_child(_touch_trigger)
		_touch_trigger.body_entered.connect(_on_touch_trigger_body_entered)

func _refresh_collision() -> void:
	if _col_shape != null and _col_shape.shape is RectangleShape2D:
		(_col_shape.shape as RectangleShape2D).size = size

func _check_initial_state() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if _is_htc_defeated():
			_set_state(DoorState.OPENED, false)
			return
		if _is_checkpoint_saved():
			_set_state(DoorState.LOCKED, false)
			return
	_set_state(DoorState.HIDDEN, false)

func _is_htc_defeated() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return false
	var def: Dictionary = gm.get("defeated_bosses")
	return bool(def.get(HTC_BOSS_ID, false)) or bool(gm.get_meta(HTC_BOSS_ID, false))

func _is_checkpoint_saved() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return false
	if bool(gm.get_meta("r03_checkpoint_saved", false)) or bool(gm.get_meta("r03_hidden_passage_seen", false)):
		return true
	if bool(gm.get("has_checkpoint")) and str(gm.get("checkpoint_id")) == CHECKPOINT_ID:
		return true
	var cp := get_parent().get_node_or_null("R03_Checkpoint_FirstSave")
	if is_instance_valid(cp):
		var cd: float = float(cp.get("cooldown_left"))
		if cd > 0.0:
			return true
	return false

func _set_state(new_state: int, announce: bool) -> void:
	if new_state == current_state:
		return
	current_state = new_state
	var gm := get_node_or_null("/root/GameManager")

	if current_state == DoorState.HIDDEN:
		if is_instance_valid(_col_shape):
			_col_shape.set_deferred("disabled", false)
		_slide_offset = 0.0

	elif current_state == DoorState.LOCKED:
		if is_instance_valid(_col_shape):
			_col_shape.set_deferred("disabled", false)
		_slide_offset = 0.0
		if gm != null:
			gm.set_meta("r03_hidden_passage_seen", true)
			if announce:
				if gm.has_method("play_sfx"):
					gm.call("play_sfx", "terminal_activate", 0.04)
				if gm.has_signal("notice"):
					gm.emit_signal("notice", "🔍 ĐÃ LƯU CHECKPOINT! Phía sau Trạm Lưu vừa xuất hiện CỬA PHỤ VÀO KHU ẨN (đang phong tỏa — hạ HTC One M7 để mở!)")

	elif current_state == DoorState.OPENED:
		if announce: load("res://scenes/vfx/event_vfx.gd").spawn(get_parent(),global_position,"door",size)
		if gm != null and announce:
			if gm.has_method("play_sfx"):
				gm.call("play_sfx", "gate_open", 0.04)
			if gm.has_signal("notice"):
				gm.emit_signal("notice", "🔓 BOSS HTC ONE M7 ĐÃ BỊ HẠ! CỬA PHỤ VÀO KHU ẨN ĐÃ MỞ KHÓA! Hãy quay lại nhận Mảnh Dữ Liệu 2/3!")
	queue_redraw()

func _process(dt: float) -> void:
	_time += dt
	if _notice_cooldown > 0.0:
		_notice_cooldown = maxf(0.0, _notice_cooldown - dt)

	if Engine.is_editor_hint():
		return

	# Kiểm tra chuyển trạng thái
	if current_state == DoorState.HIDDEN:
		if _is_checkpoint_saved():
			_set_state(DoorState.LOCKED, true)

	elif current_state == DoorState.LOCKED:
		if _is_htc_defeated():
			_set_state(DoorState.OPENED, true)

	elif current_state == DoorState.OPENED:
		# Cửa trượt nâng lên trên
		var target_slide: float = size.y + 16.0
		if _slide_offset < target_slide:
			_slide_offset = move_toward(_slide_offset, target_slide, dt * 160.0)
			if _slide_offset >= target_slide and is_instance_valid(_col_shape):
				_col_shape.set_deferred("disabled", true)

	# Hiệu ứng màng chắn plasma & phóng hồ quang điện khi cửa đang khóa
	if is_instance_valid(_shield_rect):
		_shield_rect.visible = (current_state == DoorState.LOCKED)
		_shield_rect.position = -size * 0.5 - Vector2(0.0, _slide_offset)
		_shield_rect.size = size
	if current_state == DoorState.LOCKED:
		_spark_timer -= dt
		if _spark_timer <= 0.0:
			_spark_timer = randf_range(0.08, 0.16)
			_regenerate_sparks()

	queue_redraw()

func _regenerate_sparks() -> void:
	_spark_points.clear()
	var half := size * 0.5
	for _i in range(3):
		var y_start := randf_range(-half.y + 10.0, half.y - 10.0)
		var pts := PackedVector2Array()
		pts.append(Vector2(-half.x + 3.0, y_start))
		pts.append(Vector2(randf_range(-6.0, 6.0), y_start + randf_range(-15.0, 15.0)))
		pts.append(Vector2(half.x - 3.0, y_start + randf_range(-10.0, 10.0)))
		_spark_points.append(pts)

func receive_hit(_damage: int = 1, _direction: Vector2 = Vector2.ZERO, _point: Vector2 = Vector2.ZERO) -> bool:
	if current_state == DoorState.LOCKED:
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and not bool(gm.get_meta(SCAN_SEEN_META, false)) and not _cutscene_playing:
			var p := get_tree().get_first_node_in_group("player") as Node2D
			if is_instance_valid(p):
				_play_first_touch_cutscene(p)
				return true
		if gm != null:
			if gm.has_method("play_sfx"):
				gm.call("play_sfx", "laser_fire", 0.03)
			if _notice_cooldown <= 0.0 and gm.has_signal("notice"):
				_notice_cooldown = 2.5
				gm.emit_signal("notice", "🔒 Cửa đang thiếu Camera nhận diện — hãy sang phòng kho phía Đông lấy bộ dự phòng!")
		_regenerate_sparks()
		queue_redraw()
		return true
	return false


func _on_touch_trigger_body_entered(body: Node) -> void:
	if _cutscene_playing or current_state == DoorState.OPENED:
		return
	if not body.is_in_group("player"):
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and (bool(gm.get_meta(SCAN_SEEN_META, false)) or _is_htc_defeated()):
		return
	_play_first_touch_cutscene(body as Node2D)


func _play_first_touch_cutscene(player_node: Node2D) -> void:
	if _cutscene_playing or not is_inside_tree():
		return
	var tree := get_tree()
	if tree == null or tree.paused:
		return
	var world := tree.get_first_node_in_group("world_controller")
	var camera := world.get("camera") as Camera2D if is_instance_valid(world) else null
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta(SCAN_SEEN_META, true)

	_cutscene_playing = true
	var start_pos := camera.global_position if is_instance_valid(camera) else global_position
	var start_zoom := camera.zoom if is_instance_valid(camera) else Vector2.ONE
	var prev_interp := camera.physics_interpolation_mode if is_instance_valid(camera) else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if is_instance_valid(camera):
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	tree.paused = true

	# 1. Tia laser quét toàn người Sam từ đỉnh cửa
	var scan_fx := LaserScanOverlay.new()
	scan_fx.emitter_pos = global_position + Vector2(size.x * 0.5, -size.y * 0.5 + 8.0)
	scan_fx.target_pos = player_node.global_position
	get_tree().current_scene.add_child(scan_fx)
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "laser_fire", 0.04)

	var scan_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	scan_tw.tween_property(scan_fx, "scan_t", 1.0, 1.35)
	await scan_tw.finished
	scan_fx.alert_mode = true

	# 2. Textbox cảnh báo hệ thống cửa
	var alert_box := DialogueBox.new()
	get_tree().current_scene.add_child(alert_box)
	alert_box.open_dialogue(
		"HỆ THỐNG AN NINH",
		PackedStringArray(["CẢNH BÁO, CẢNH BÁO\nKHÔNG XÁC NHẬN ĐƯỢC CHỦ NHÂN\nTHIẾU CAMERA NHẬN DIỆN"]),
		null,
		player_node,
		true,
		{"show_portrait": false, "next_button_text": "TIẾP TỤC", "close_button_text": "TIẾP TỤC"}
	)
	await alert_box.closed
	if is_instance_valid(scan_fx):
		scan_fx.queue_free()

	# 3. Kiên Cún Con thoại phần 1
	var kcc_box1 := DialogueBox.new()
	get_tree().current_scene.add_child(kcc_box1)
	kcc_box1.open_dialogue(
		"Kiên Cún Con",
		PackedStringArray(["Thôi rồi, Camera nhận diện gương mặt của chiếc cửa này đang bị hỏng mất rồi. May mà tôi có 1 bộ dự phòng ở phòng kho phía bên phải"]),
		KCC_PORTRAIT,
		player_node,
		false,
		{"show_portrait": true, "next_button_text": "TIẾP TỤC", "close_button_text": "TIẾP TỤC"}
	)
	await kcc_box1.closed

	# 4. Lia camera sang phòng kho phía Đông
	if is_instance_valid(camera):
		var east_target := Vector2(4520.0, 110.0)
		var current_room := world.get("current_room") as Node2D if is_instance_valid(world) else null
		if is_instance_valid(current_room):
			var portal_east := current_room.find_child("Portal_To_HTC_Boss", true, false) as Node2D
			if is_instance_valid(portal_east):
				east_target = portal_east.global_position + Vector2(-120.0, -20.0)
			if "camera_bounds" in current_room:
				var rb: Rect2 = current_room.get("camera_bounds")
				var half_v: Vector2 = camera.get_viewport_rect().size / start_zoom * 0.5
				var min_b := rb.position + half_v
				var max_b := rb.end - half_v
				if min_b.x > max_b.x:
					min_b.x = rb.get_center().x
					max_b.x = rb.get_center().x
				if min_b.y > max_b.y:
					min_b.y = rb.get_center().y
					max_b.y = rb.get_center().y
				east_target = east_target.clamp(min_b, max_b)
		await _pan_camera(camera, east_target, start_zoom, 1.45)

	# 5. Kiên Cún Con thoại phần 2 khi camera đang ở phía Đông
	var kcc_box2 := DialogueBox.new()
	get_tree().current_scene.add_child(kcc_box2)
	kcc_box2.open_dialogue(
		"Kiên Cún Con",
		PackedStringArray(["Bạn hãy đến và lấy camera thay thế nhé"]),
		KCC_PORTRAIT,
		player_node,
		false,
		{"show_portrait": true, "next_button_text": "TIẾP TỤC", "close_button_text": "ĐÓNG"}
	)
	await kcc_box2.closed

	# 6. Lia camera quay lại Sam và mở khóa điều khiển
	if is_instance_valid(camera):
		await _pan_camera(camera, start_pos, start_zoom, 1.15)
		camera.global_position = start_pos
		camera.zoom = start_zoom
		camera.physics_interpolation_mode = prev_interp
		camera.reset_physics_interpolation()
		camera.force_update_scroll()

	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
	if gm != null and gm.has_method("isolate_menu_input"):
		gm.isolate_menu_input(player_node)
	_cutscene_playing = false


func _pan_camera(camera: Camera2D, target_pos: Vector2, target_zoom: Vector2, duration: float) -> void:
	if not is_instance_valid(camera):
		return
	var from_pos := camera.global_position
	var from_zoom := camera.zoom
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(w: float) -> void:
		if not is_instance_valid(camera):
			return
		camera.global_position = from_pos.lerp(target_pos, w)
		camera.zoom = from_zoom.lerp(target_zoom, w)
		camera.force_update_scroll()
	, 0.0, 1.0, duration)
	await tw.finished

func _draw() -> void:
	var half := size * 0.5
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)

	# TRẠNG THÁI 0: Chưa kích hoạt Checkpoint -> Tường ngụy trang tĩnh lặng
	if current_state == DoorState.HIDDEN:
		SURFACE_ART.plate(self, Rect2(-half, size), Color(0.08, 0.12, 0.18, 0.98))
		draw_line(Vector2(0.0, -half.y + 10.0), Vector2(0.0, half.y - 10.0), Color(0.15, 0.25, 0.35, 0.60), 2.0)
		return

	# TRẠNG THÁI 1 & 2: Cửa phụ hiện hình rõ ràng
	var frame_col := Color(0.12, 0.18, 0.26, 0.98)
	var glow_col := Color(1.0, 0.45, 0.25, 0.95) if current_state == DoorState.LOCKED else Color(0.25, 0.95, 0.85, 0.95)

	# 1. Khung cơ khí cố định hai bên
	var fw: float = 6.0
	SURFACE_ART.plate(self, Rect2(-half.x - fw, -half.y, fw, size.y), frame_col)
	SURFACE_ART.plate(self, Rect2(half.x, -half.y, fw, size.y), frame_col)

	# Hai cực phát điện áp trên đỉnh và dưới đáy
	SURFACE_ART.plate(self, Rect2(-half.x - fw, -half.y - 10.0, size.x + fw * 2.0, 10.0), frame_col)
	SURFACE_ART.plate(self, Rect2(-half.x - fw, half.y, size.x + fw * 2.0, 10.0), frame_col)

	# 2. Cánh Cửa Trượt (Sliding Door Body)
	var door_y: float = -half.y - _slide_offset
	var door_rect := Rect2(-half.x, door_y, size.x, size.y)
	SURFACE_ART.plate(self, door_rect, Color(0.07, 0.12, 0.20, 0.98))

	# Lưới điện bảo vệ hoặc dải gia cố
	for i in range(4):
		var ly: float = door_y + 25.0 + float(i) * 35.0
		draw_line(Vector2(-half.x + 4.0, ly), Vector2(half.x - 4.0, ly), glow_col * 0.75, 1.8)
		draw_circle(Vector2(0.0, ly), 3.0, glow_col)

	# Màng năng lượng Plasma & tia sét vẽ tay 48-frame khi khóa (thay vector zigzag cũ)
	if current_state == DoorState.LOCKED:
		var frame := int(_time * 24.0)
		var top_pt := Vector2(0.0, door_y + 10.0)
		var bot_pt := Vector2(0.0, door_y + size.y - 10.0)
		VFX_ART.draw_soft_light(self, Vector2(0.0, door_y + size.y * 0.5), Vector2(size.x * 2.4, size.y * 1.15), Color(1.0, 0.36, 0.20), 0.24 + 0.12 * pulse)
		VFX_ART.draw_lightning_arc(self, top_pt, bot_pt, maxf(28.0, size.x * 1.15), Color(1.0, 0.52, 0.24), 0.85, frame * 2)
		VFX_ART.draw_painted_bolt(self, top_pt, bot_pt, maxf(24.0, size.x * 0.95), Color(1.0, 0.88, 0.45), 0.62, frame % 2 == 0)
		VFX_ART.draw_optical_flare(self, top_pt, Vector2(size.x * 2.2, 24.0), 0.0, Color(1.0, 0.48, 0.22), 0.82)
		VFX_ART.draw_optical_flare(self, bot_pt, Vector2(size.x * 2.2, 24.0), 0.0, Color(1.0, 0.48, 0.22), 0.82)

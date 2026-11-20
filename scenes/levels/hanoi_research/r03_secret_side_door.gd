@tool
extends StaticBody2D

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

enum DoorState { HIDDEN = 0, LOCKED = 1, OPENED = 2 }

var current_state: int = DoorState.HIDDEN
var _time: float = 0.0
var _slide_offset: float = 0.0
var _spark_timer: float = 0.0
var _spark_points: Array[PackedVector2Array] = []
var _col_shape: CollisionShape2D = null
var _notice_cooldown: float = 0.0

func _ready() -> void:
	_setup_collision()
	_refresh_collision()
	if Engine.is_editor_hint():
		current_state = DoorState.LOCKED
		queue_redraw()
		return
	_check_initial_state()
	set_process(true)

func _setup_collision() -> void:
	_col_shape = get_node_or_null("CollisionShape2D")
	if _col_shape == null:
		_col_shape = CollisionShape2D.new()
		_col_shape.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = size
		_col_shape.shape = rect
		add_child(_col_shape)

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

	# Hiệu ứng phóng hồ quang điện khi cửa đang khóa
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
		if gm != null:
			if gm.has_method("play_sfx"):
				gm.call("play_sfx", "laser_fire", 0.03)
			if _notice_cooldown <= 0.0 and gm.has_signal("notice"):
				_notice_cooldown = 2.5
				gm.emit_signal("notice", "🔒 CỔNG KHU ẨN ĐANG BỊ PHONG TỎA! Cần đánh bại Mini-Boss HTC One M7 phía trước để ngắt điện trường!")
		_regenerate_sparks()
		queue_redraw()
		return true
	return false

func _draw() -> void:
	var half := size * 0.5
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)

	# TRẠNG THÁI 0: Chưa kích hoạt Checkpoint -> Tường ngụy trang tĩnh lặng
	if current_state == DoorState.HIDDEN:
		draw_rect(Rect2(-half, size), Color(0.08, 0.12, 0.18, 0.98), true)
		draw_rect(Rect2(-half, size), Color(0.20, 0.32, 0.45, 0.70), false, 1.5)
		draw_line(Vector2(0.0, -half.y + 10.0), Vector2(0.0, half.y - 10.0), Color(0.15, 0.25, 0.35, 0.60), 2.0)
		return

	# TRẠNG THÁI 1 & 2: Cửa phụ hiện hình rõ ràng
	var frame_col := Color(0.12, 0.18, 0.26, 0.98)
	var glow_col := Color(1.0, 0.45, 0.25, 0.95) if current_state == DoorState.LOCKED else Color(0.25, 0.95, 0.85, 0.95)

	# 1. Khung cơ khí cố định hai bên
	var fw: float = 6.0
	draw_rect(Rect2(-half.x - fw, -half.y, fw, size.y), frame_col, true)
	draw_rect(Rect2(-half.x - fw, -half.y, fw, size.y), glow_col, false, 1.2)
	draw_rect(Rect2(half.x, -half.y, fw, size.y), frame_col, true)
	draw_rect(Rect2(half.x, -half.y, fw, size.y), glow_col, false, 1.2)

	# Hai cực phát điện áp trên đỉnh và dưới đáy
	draw_rect(Rect2(-half.x - fw, -half.y - 10.0, size.x + fw * 2.0, 10.0), frame_col, true)
	draw_rect(Rect2(-half.x - fw, -half.y - 10.0, size.x + fw * 2.0, 10.0), glow_col, false, 1.5)
	draw_rect(Rect2(-half.x - fw, half.y, size.x + fw * 2.0, 10.0), frame_col, true)
	draw_rect(Rect2(-half.x - fw, half.y, size.x + fw * 2.0, 10.0), glow_col, false, 1.5)

	# 2. Cánh Cửa Trượt (Sliding Door Body)
	var door_y: float = -half.y - _slide_offset
	var door_rect := Rect2(-half.x, door_y, size.x, size.y)
	draw_rect(door_rect, Color(0.07, 0.12, 0.20, 0.98), true)
	draw_rect(door_rect, glow_col, false, 2.0)

	# Lưới điện bảo vệ hoặc dải gia cố
	for i in range(4):
		var ly: float = door_y + 25.0 + float(i) * 35.0
		draw_line(Vector2(-half.x + 4.0, ly), Vector2(half.x - 4.0, ly), glow_col * 0.75, 1.8)
		draw_circle(Vector2(0.0, ly), 3.0, glow_col)

	# Màng năng lượng Plasma & tia sét khi khóa
	if current_state == DoorState.LOCKED:
		draw_rect(door_rect, Color(1.0, 0.35, 0.2, 0.18 + 0.10 * pulse), true)
		for sp in _spark_points:
			draw_polyline(sp, Color(1.0, 0.9, 0.4, 0.95), 1.8)
			draw_polyline(sp, Color(1.0, 0.3, 0.1, 0.50), 3.0)

	# 3. Biển hiệu Hologram trên đỉnh cửa
	var font := ThemeDB.fallback_font
	if font != null:
		var sign_title := "⚡ CỬA PHỤ KHU ẨN (PHONG TỎA)" if current_state == DoorState.LOCKED else "🔓 CỬA PHỤ KHU ẨN (ĐÃ MỞ)"
		var sign_sub := "CẦN HẠ BOSS HTC ONE M7" if current_state == DoorState.LOCKED else "LỐI VÀO PHÒNG LƯU TRỮ DỮ LIỆU 2/3"
		var sign_color := Color(1.0, 0.55, 0.35, 0.95) if current_state == DoorState.LOCKED else Color(0.35, 0.98, 0.85, 0.95)

		draw_string(font, Vector2(-120.0, -half.y - 28.0), sign_title, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 11, sign_color)
		draw_string(font, Vector2(-120.0, -half.y - 14.0), sign_sub, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 10, Color(sign_color.r, sign_color.g, sign_color.b, 0.75 * pulse))

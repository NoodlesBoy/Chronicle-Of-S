@tool
extends Node2D
class_name DragonFireTrap

## Bẫy Đầu Rồng Cầu Rồng (Room 10):
## Thiết kế theo đúng hình ảnh assets Cầu Rồng thực tế:
## - Nằm tại Cột Trụ 4 (x ≈ 7580, y = 372), hướng về bên trái (fire_direction = -1.0).
## - Trạng thái ban đầu: DORMANT (nghỉ) khi quái cản đường còn sống trên cầu. Mắt đỏ thẫm mờ, chưa phun lửa.
## - Khi dọn sạch quái (WaveAmbush cleared): Đầu Rồng bất ngờ sáng mắt đỏ rực, phát ra tiếng máy khởi động rùng mình, bắt đầu phun lửa từng đợt!
## - Luồng lửa rồng: To, bùng cháy cuộn xoáy, vươn dài 450px quét qua Cột Trụ 3, nhiều tầng lửa siêu thực (lõi plasma trắng vàng, viền lửa cam cuộn, tàn lửa bay ngút ngàn).
## - Người chơi nấp sau các vòm sắt vàng (CoverColumn1, 2, 3) để cản luồng lửa.

@export var fire_range: float = 950.0
@export var fire_direction: float = -1.0 # -1: Phun về bên trái hướng Sam tiến vào cầu
@export var spray_duration: float = 2.4
@export var rest_duration: float = 3.2
@export var telegraph_duration: float = 0.75

const TEX_HEAD_IDLE := preload("res://assets/backgrounds/danang/dragon_head_idle.png")
const TEX_FLAME_ONLY := preload("res://assets/backgrounds/danang/dragon_flame_only.png")

var is_dormant := true
var _cycle_timer := 0.0
var _is_spraying := false
var _is_telegraph := false
var _effective_len := 450.0
var _hit_cooldown := 0.0
var _force_big_blast := false # Kích hoạt luồng lửa cực đại trong cutscene cầu sập
var _wake_flash_timer := 0.0
var _embers: Array = []
var _time := 0.0

func _ready() -> void:
	z_index = -2
	add_to_group("dragon_fire_trap")
	var gm := get_node_or_null("/root/GameManager")
	if gm and bool(gm.get_meta("ambush_r10_bridge_cleared", false)):
		is_dormant = false
	if Engine.is_editor_hint():
		is_dormant = false
		_effective_len = fire_range
		queue_redraw()
		return

func awaken() -> void:
	if not is_dormant and _wake_flash_timer <= 0.0:
		return
	is_dormant = false
	_cycle_timer = rest_duration - telegraph_duration # Chuẩn bị nạp lửa ngay sau báo hiệu
	_wake_flash_timer = 1.8
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("⚠️ ĐẦU RỒNG KHỞI ĐỘNG! *RÙM... KENG!* Tiếng máy gầm rú — Coi chừng lửa phun!")

func trigger_cinematic_blast(duration: float = 2.5) -> void:
	is_dormant = false
	_force_big_blast = true
	_is_spraying = true
	_is_telegraph = false
	_cycle_timer = rest_duration
	var tw := create_tween()
	tw.tween_interval(duration)
	tw.tween_callback(func():
		_force_big_blast = false
		_cycle_timer = 0.0
	)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	_time += delta

	# Cập nhật hạt tàn lửa bay (embers)
	for i in range(_embers.size() - 1, -1, -1):
		var eb: Dictionary = _embers[i]
		eb["life"] -= delta
		if eb["life"] <= 0.0:
			_embers.remove_at(i)
		else:
			eb["pos"] += eb["vel"] * delta
			eb["vel"].y -= 35.0 * delta # Bay bốc lên trên
			eb["vel"].x *= 0.98

	if _wake_flash_timer > 0.0:
		_wake_flash_timer = maxf(0.0, _wake_flash_timer - delta)

	var gm := get_node_or_null("/root/GameManager")
	var climb_done: bool = gm != null and bool(gm.get_meta("r10_pillar3_climb_completed", false))
	if climb_done:
		# Khi Sam đã hoàn thành leo bám trụ lên lại mặt cầu:
		# Đầu Rồng lập tức ngừng phun lửa, quay mặt sang phải (hướng về phía cuối màn chơi / Exit)
		is_dormant = true
		_is_spraying = false
		_is_telegraph = false
		_force_big_blast = false
		fire_direction = 1.0
		queue_redraw()
		return

	if is_dormant and not _force_big_blast:
		_is_spraying = false
		_is_telegraph = false
		queue_redraw()
		return

	if not _force_big_blast:
		var total := rest_duration + spray_duration
		_cycle_timer = fmod(_cycle_timer + delta, total)
		_is_telegraph = _cycle_timer >= (rest_duration - telegraph_duration) and _cycle_timer < rest_duration
		_is_spraying = _cycle_timer >= rest_duration
	else:
		_is_spraying = true
		_is_telegraph = false

	if _hit_cooldown > 0.0:
		_hit_cooldown = maxf(0.0, _hit_cooldown - delta)

	_effective_len = fire_range
	if _is_spraying:
		var origin := global_position + Vector2(fire_direction * 332.8, -96.2)
		var end_pt := origin + Vector2(fire_direction * fire_range, 0.0)
		var space := get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(origin, end_pt, 1) # Layer 1: Terrain / Vòm sắt cản lửa
		var res := space.intersect_ray(q)
		if res.has("position"):
			_effective_len = clampf(absf((res["position"] as Vector2).x - origin.x), 28.0, fire_range)

		# Sinh hạt tàn lửa bay trong không gian
		if _embers.size() < 40 and randf() < 0.8:
			var ember_x := randf_range(20.0, _effective_len)
			var ember_local := Vector2(fire_direction * ember_x, -48.0 + randf_range(-30.0, 30.0))
			_embers.append({
				"pos": ember_local,
				"vel": Vector2(fire_direction * randf_range(60.0, 180.0), randf_range(-45.0, 20.0)),
				"life": randf_range(0.3, 0.8),
				"max_life": 0.8,
				"size": randf_range(1.8, 3.5),
				"color": Color(1.0, randf_range(0.4, 0.9), 0.1, 0.95)
			})

		# Gây sát thương nếu người chơi không nấp sau vòm sắt
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0 and _hit_cooldown <= 0.0:
			var sam := players[0] as Node2D
			var dx := (sam.global_position.x - origin.x) * fire_direction
			var dy := absf(sam.global_position.y - origin.y)
			if dx >= 0.0 and dx <= _effective_len and dy <= 52.0:
				_hit_cooldown = 0.55
				if sam.has_method("take_hazard_damage"):
					sam.call("take_hazard_damage", 1)
				elif sam.has_method("take_hit"):
					sam.call("take_hit", 1.0, Vector2(fire_direction, -0.3))

	queue_redraw()

func _draw() -> void:
	var s := fire_direction
	var scale_h := 0.52 # Tỉ lệ đầu rồng đẩy cao oai vệ khớp chuẩn hình nền Cầu Rồng, cổ rồng ẩn phía sau mặt sàn cầu
	var mouth_dx := s * 332.8
	var mouth_dy := -96.2

	# 1. Vẽ quầng sáng phản chiếu nhiệt trên mặt cầu khi đang phun lửa
	if _is_spraying:
		var scorch_len := _effective_len
		var scorch_start_x := mouth_dx + (s * scorch_len if s < 0.0 else 0.0)
		var scorch_rect := Rect2(scorch_start_x, -10.0, scorch_len, 24.0)
		draw_rect(scorch_rect, Color(1.0, 0.45, 0.1, 0.22), true)
		draw_line(
			Vector2(mouth_dx, 0.0),
			Vector2(mouth_dx + s * scorch_len, 0.0),
			Color(1.0, 0.85, 0.35, 0.45),
			3.0
		)

	# 2. Thiết lập biến đổi cục bộ cố định chuẩn tại chân cổ rồng trên Cột Trụ 4 (x = 7606, y = 372)
	# Không bị nhảy vị trí khi quay đầu ngược xuôi!
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s * scale_h, scale_h))

	# 3. Vẽ Đầu Rồng vàng kim uy nghiêm — Cố định chân cổ tại (140, 385)
	if TEX_HEAD_IDLE:
		# Nối dài chân cổ rồng xuống dưới mặt sàn cầu (y = 0..40) để mặt sàn cầu che lên tạo cảm giác rồng nằm phía sau sàn cầu
		draw_texture_rect_region(
			TEX_HEAD_IDLE,
			Rect2(-140.0, 0.0, 280.0, 48.0),
			Rect2(0.0, 340.0, 280.0, 48.0)
		)
		draw_texture_rect(TEX_HEAD_IDLE, Rect2(-140.0, -385.0, 1024.0, 390.0), false)

	# 4. LUỒNG LỬA RỰC CHÁY SIÊU THỰC (To, dài, bùng cháy dữ dội)
	if _is_spraying and TEX_FLAME_ONLY:
		var flame_w_local := _effective_len / scale_h
		var src_crop_w := clampf((_effective_len / fire_range) * 419.0, 20.0, 419.0)
		var mouth_local_x := 640.0
		var mouth_local_y := -185.0

		# A. Lớp quầng nhiệt & khói lửa cuộn xoáy bên ngoài (Outer Billowing Fire Envelope)
		var num_puffs := int(clampf(flame_w_local / 75.0, 4.0, 16.0))
		for pi in range(num_puffs):
			var t := float(pi) / float(num_puffs)
			var px := mouth_local_x + t * flame_w_local
			var puff_rad := (32.0 + t * 58.0) * (1.0 + 0.15 * sin(_time * 24.0 + float(pi) * 1.7))
			var wave_y := mouth_local_y + sin(_time * 18.0 + float(pi) * 2.1) * (12.0 + t * 16.0)
			# Đĩa lửa cuộn cam đỏ
			draw_circle(Vector2(px, wave_y), puff_rad, Color(0.95, 0.28, 0.04, 0.26))
			# Đĩa lửa rực vàng
			draw_circle(Vector2(px, wave_y * 0.7), puff_rad * 0.65, Color(1.0, 0.65, 0.12, 0.42))

		# B. Texture ngọn lửa nguyên bản vươn dài (TEX_FLAME_ONLY) được phóng to dày dặn
		draw_texture_rect_region(
			TEX_FLAME_ONLY,
			Rect2(mouth_local_x, mouth_local_y - 95.0, flame_w_local, 210.0),
			Rect2(600.0, 150.0, src_crop_w, 185.0),
			Color(1.25, 1.15, 1.0, 0.98)
		)

		# C. Lớp lõi lửa plasma vàng trắng siêu nhiệt cuộn dọc tâm luồng lửa
		draw_line(Vector2(mouth_local_x, mouth_local_y), Vector2(mouth_local_x + flame_w_local * 0.95, mouth_local_y), Color(1.0, 0.98, 0.82, 0.96), 18.0)
		draw_line(Vector2(mouth_local_x, mouth_local_y), Vector2(mouth_local_x + flame_w_local, mouth_local_y), Color(1.0, 0.72, 0.18, 0.75), 36.0)

		# D. Nếu chạm cột chắn: Điểm bùng nổ tia lửa tóe rực rỡ
		if _effective_len < fire_range - 6.0:
			var impact_pos := Vector2(mouth_local_x + flame_w_local, mouth_local_y)
			draw_circle(impact_pos, 28.0, Color(1.0, 0.92, 0.45, 0.95))
			draw_circle(impact_pos, 48.0, Color(1.0, 0.42, 0.08, 0.55))
			for i in range(8):
				var angle := float(i) * 0.4 - 1.4
				var spark_len := 28.0 + 14.0 * sin(_time * 30.0 + float(i))
				var spark_end := Vector2(impact_pos.x - spark_len * cos(angle), impact_pos.y + (spark_len + 8.0) * sin(angle))
				draw_line(impact_pos, spark_end, Color(1.0, 0.95, 0.5, 0.92), 3.0)

	# 5. Hiệu ứng trong cổ họng rồng khi nạp báo hiệu trước (telegraph)
	if _is_telegraph:
		var pulse := sin(_time * 28.0) * 0.35 + 0.65
		draw_circle(Vector2(640.0 + 20.0, -185.0), 28.0 * pulse, Color(1.0, 0.32, 0.06, 0.72))
		draw_circle(Vector2(640.0 + 20.0, -185.0), 14.0, Color(1.0, 0.96, 0.45, 0.95))

	# Khôi phục hệ tọa độ mặc định của Node2D
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Vẽ các hạt tàn lửa (embers) bay lơ lửng
	for eb in _embers:
		var a: float = clampf(eb["life"] / eb["max_life"], 0.0, 1.0)
		var c: Color = eb["color"]
		c.a *= a
		draw_circle(eb["pos"], eb["size"], c)

	# 7. Mắt Rồng
	# Mắt rồng nằm tại X=625, Y=91 trong texture gốc (offset từ gốc cổ -140, -385)
	var eye_center := Vector2(s * (625.0 - 140.0) * scale_h, (91.0 - 385.0) * scale_h)

	var gm := get_node_or_null("/root/GameManager")
	var climb_done: bool = gm != null and bool(gm.get_meta("r10_pillar3_climb_completed", false))

	if climb_done:
		# Sau khi Sam hoàn thành leo bám trụ: Đầu Rồng thanh tịnh, mắt sáng ánh hoàng kim ngọc bích hướng về chân trời
		draw_circle(eye_center, 5.0, Color(0.35, 0.95, 1.0, 0.98))
		var glow_rad := 9.0 + sin(_time * 4.0) * 2.0
		draw_circle(eye_center, glow_rad, Color(0.20, 0.85, 1.0, 0.55))
		draw_circle(eye_center, glow_rad * 1.5, Color(1.0, 0.88, 0.35, 0.30))
	elif is_dormant and _wake_flash_timer <= 0.0:
		# Lúc dormant ban đầu: Mắt đỏ thẫm mờ, chưa kích hoạt
		draw_circle(eye_center, 4.0, Color(0.28, 0.08, 0.06, 0.75))
	else:
		# Lúc tỉnh giấc / hoạt động: Mắt đỏ rực rỡ, nhấp nháy năng lượng
		var eye_active := _is_telegraph or _is_spraying or _wake_flash_timer > 0.0
		var eye_col := Color(1.0, 0.12, 0.08, 1.0) if eye_active else Color(0.72, 0.16, 0.12, 0.9)
		draw_circle(eye_center, 5.0, eye_col)
		var glow_rad := 12.0 if _is_spraying else (8.0 + sin(_time * 20.0) * 3.5)
		draw_circle(eye_center, glow_rad, Color(1.0, 0.22, 0.10, 0.65))
		draw_circle(eye_center, glow_rad * 1.6, Color(1.0, 0.45, 0.15, 0.25))

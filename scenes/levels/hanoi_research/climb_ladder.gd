@tool
extends Area2D

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

# Hệ Thống Thang Nâng Tuần Hoàn Nhiều Bậc (Continuous Cyclic Multi-Cabin Elevator System)
# - Cứ mỗi 2.0 giây lại có 1 bậc thang mới xuất hiện ở đáy và di chuyển đều lên đỉnh.
# - Nhiều bậc thang cùng vận hành song song trên trục, Sam không bao giờ phải chờ lâu.
# - Bậc thang có sàn vật lý AnimatableBody2D (one-way collision) đưa Sam lên an toàn và mượt mà.

@export var height := 960.0:
	set(value):
		height = maxf(value, 64.0)
		if is_node_ready():
			_rebuild_cabins()
		queue_redraw()

@export var ladder_height := 960.0:
	set(value):
		ladder_height = maxf(value, 64.0)
		height = ladder_height

@export var elevator_speed := 195.0
@export var cabin_interval := 2.0 # Giãn cách 2 giây lại có 1 bậc thang mới
@export var move_down := false:
	set(value):
		move_down = value
		if is_node_ready():
			_rebuild_cabins()
		queue_redraw()

const MAX_CABINS: int = 4
const CABIN_WIDTH: float = 76.0
const CABIN_HEIGHT: float = 14.0

var _cabins: Array[Dictionary] = []
var _spawn_timer: float = 0.0
var _time: float = 0.0
var _motor_sfx_timer: float = 0.0
var _climber: CharacterBody2D = null
var _player_ref: Node2D = null

func _ready() -> void:
	_rebuild_cabins()
	queue_redraw()
	if Engine.is_editor_hint():
		return
	body_entered.connect(func(b: Node2D):
		if b is CharacterBody2D and b.is_in_group("player"):
			_climber = b as CharacterBody2D
	)
	body_exited.connect(func(b: Node2D):
		if b == _climber:
			_climber = null
	)

func _rebuild_cabins() -> void:
	# Dọn các node cabin cũ nếu có
	for c in _cabins:
		var body: AnimatableBody2D = c.get("body")
		if is_instance_valid(body):
			body.queue_free()
	_cabins.clear()

	# Xóa các node con mang tên Cabin cũ
	for child in get_children():
		if child is AnimatableBody2D and child.name.begins_with("ElevatorCabin_"):
			child.queue_free()

	# Tạo sẵn pool 4 cabin
	var top_limit: float = -height * 0.5 + 24.0
	var bot_limit: float = height * 0.5 - 14.0
	var travel_dist: float = bot_limit - top_limit

	for i in range(MAX_CABINS):
		var body := AnimatableBody2D.new()
		body.name = "ElevatorCabin_%d" % i
		body.sync_to_physics = false
		body.collision_layer = 1
		body.collision_mask = 0

		var shape_node := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(CABIN_WIDTH, CABIN_HEIGHT)
		shape_node.shape = rect
		shape_node.one_way_collision = true
		shape_node.one_way_collision_margin = 8.0
		body.add_child(shape_node)
		add_child(body)

		# Phân bố đều ban đầu theo khoảng cách 2 giây
		var init_offset: float = float(i) * (elevator_speed * cabin_interval)
		var init_y: float = (top_limit + init_offset) if move_down else (bot_limit - init_offset)
		var is_act: bool = init_y >= top_limit and init_y <= bot_limit
		var dir_sign: float = 1.0 if move_down else -1.0

		body.position = Vector2(0.0, init_y + 6.0)
		body.constant_linear_velocity = Vector2(0.0, dir_sign * elevator_speed if is_act else 0.0)
		if not is_act:
			shape_node.disabled = true

		_cabins.append({
			"body": body,
			"shape": shape_node,
			"y": init_y,
			"active": is_act,
			"alpha": 1.0 if is_act else 0.0,
			"top_stay": 0.0
		})

	if has_node("CollisionShape2D"):
		var s := $CollisionShape2D.shape as RectangleShape2D
		if s != null:
			s.size = Vector2(CABIN_WIDTH, height)

func _process(dt: float) -> void:
	_time += dt
	if Engine.is_editor_hint() or _is_visible_on_screen():
		queue_redraw()

func _is_visible_on_screen() -> bool:
	if is_instance_valid(_climber):
		return true
	if not is_instance_valid(_player_ref) and is_inside_tree():
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(_player_ref):
		var dx := absf(_player_ref.global_position.x - global_position.x)
		var dy := absf(_player_ref.global_position.y - global_position.y)
		return dx <= 1150.0 and dy <= (height * 0.5 + 750.0)
	return true

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint():
		return

	var top_limit: float = -height * 0.5 + 24.0
	var bot_limit: float = height * 0.5 - 14.0

	# 1. Bộ đếm nhịp giãn cách 2 giây lại có 1 bậc thang mới xuất hiện
	_spawn_timer += dt
	if _spawn_timer >= cabin_interval:
		_spawn_timer -= cabin_interval
		_spawn_new_cabin_at_bottom(top_limit if move_down else bot_limit)

	# 2. Cập nhật chuyển động của tất cả các bậc thang đang active
	var any_moving := false
	var dir_sign: float = 1.0 if move_down else -1.0
	for c in _cabins:
		if not c["active"]:
			continue

		var body: AnimatableBody2D = c["body"]
		var shape: CollisionShape2D = c["shape"]
		var cur_y: float = float(c["y"])
		var top_stay: float = float(c["top_stay"])

		if top_stay > 0.0:
			# Đang dừng ở cuối hành trình cho Sam bước ra sàn
			top_stay -= dt
			c["top_stay"] = top_stay
			body.constant_linear_velocity = Vector2.ZERO
			if top_stay <= 0.4:
				c["alpha"] = maxf(0.0, top_stay / 0.4)
			if top_stay <= 0.0:
				c["active"] = false
				c["alpha"] = 0.0
				shape.disabled = true
				body.constant_linear_velocity = Vector2.ZERO
		else:
			# Đang di chuyển dọc trục thang
			any_moving = true
			cur_y += dir_sign * elevator_speed * dt
			c["y"] = cur_y
			c["alpha"] = minf(1.0, float(c["alpha"]) + dt * 4.0)

			body.position = Vector2(0.0, cur_y + 6.0)
			body.constant_linear_velocity = Vector2(0.0, dir_sign * elevator_speed)
			shape.disabled = false

			if (not move_down and cur_y <= top_limit) or (move_down and cur_y >= bot_limit):
				var end_y: float = bot_limit if move_down else top_limit
				c["y"] = end_y
				c["top_stay"] = 1.0
				body.position = Vector2(0.0, end_y + 6.0)
				body.constant_linear_velocity = Vector2.ZERO
				_play_elevator_thud()
				if _is_sam_nearby() and get_parent() != null:
					VFX_ART.spawn_spark_burst(get_parent(), global_position + Vector2(0.0, end_y), Vector2.DOWN if move_down else Vector2.UP, 6, Color(0.32, 0.96, 0.88, 1.0), 0.72)

	if any_moving:
		_play_motor_sound(dt)

func _spawn_new_cabin_at_bottom(spawn_y: float) -> void:
	# Tìm một cabin không active
	var dir_sign: float = 1.0 if move_down else -1.0
	for c in _cabins:
		if not c["active"]:
			c["active"] = true
			c["y"] = spawn_y
			c["alpha"] = 0.2
			c["top_stay"] = 0.0
			var body: AnimatableBody2D = c["body"]
			var shape: CollisionShape2D = c["shape"]
			body.position = Vector2(0.0, spawn_y + 6.0)
			body.constant_linear_velocity = Vector2(0.0, dir_sign * elevator_speed)
			shape.disabled = false
			return

func _is_sam_nearby() -> bool:
	if is_instance_valid(_climber):
		return true
	if not is_instance_valid(_player_ref) and is_inside_tree():
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(_player_ref):
		var d := absf(_player_ref.global_position.x - global_position.x)
		var dy := absf(_player_ref.global_position.y - global_position.y)
		return d <= 200.0 and dy <= (height * 0.5 + 80.0)
	return false

func _play_motor_sound(dt: float) -> void:
	_motor_sfx_timer -= dt
	if _motor_sfx_timer <= 0.0:
		_motor_sfx_timer = 0.65
		if not _is_sam_nearby():
			return
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "elevator_motor", 0.01)

func _play_elevator_thud() -> void:
	if not _is_sam_nearby():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "elevator_thud", 0.01)

func _draw() -> void:
	var half_h := height * 0.5
	var shaft_w := 72.0
	var half_w := shaft_w * 0.5
	var active := is_instance_valid(_climber)
	var pulse := 0.65 + 0.35 * sin(_time * 4.5)
	var cyan := Color(0.22, 0.92, 1.0, 0.92 if active else 0.72)
	var emerald := Color(0.28, 1.0, 0.72, 0.95)

	# 1. Trục kính thang máy trong suốt
	draw_rect(Rect2(-half_w, -half_h, shaft_w, height), Color(0.03, 0.08, 0.15, 0.68), true)
	draw_rect(Rect2(-8.0, -half_h, 16.0, height), Color(0.10, 0.32, 0.48, 0.30), true)

	# 2. Hai ray trượt từ tính hai bên thành trục
	draw_rect(Rect2(-half_w - 4.0, -half_h, 8.0, height), Color(0.12, 0.22, 0.34, 0.98), true)
	draw_rect(Rect2(half_w - 4.0, -half_h, 8.0, height), Color(0.12, 0.22, 0.34, 0.98), true)
	draw_line(Vector2(-half_w, -half_h), Vector2(-half_w, half_h), cyan, 2.2)
	draw_line(Vector2(half_w, -half_h), Vector2(half_w, half_h), cyan, 2.2)

	# 3. Cuộn cảm từ tính & luồng năng lượng nâng/hạ tuần hoàn (Mag-Lev Energy Pulses)
	var step := 68.0
	var count := maxi(2, int(floor(height / step)))
	var scroll_ofs := fmod(_time * 88.0, step)
	var flow_tint := emerald if active else cyan
	for i in range(count + 1):
		var y := -half_h + float(i) * step
		if y <= half_h:
			draw_rect(Rect2(-half_w - 2.0, y - 3.0, 6.0, 6.0), cyan, true)
			draw_rect(Rect2(half_w - 4.0, y - 3.0, 6.0, 6.0), cyan, true)
			draw_line(Vector2(-half_w + 4.0, y), Vector2(half_w - 4.0, y), Color(0.18, 0.55, 0.78, 0.18), 1.0)
		var cy: float = (-half_h + float(i) * step + scroll_ofs) if move_down else (half_h - float(i) * step - scroll_ofs)
		if cy > -half_h + 24.0 and cy < half_h - 24.0:
			var seg_end := cy + (26.0 if move_down else -26.0)
			var flow_a := (0.62 if active else 0.36) * pulse
			VFX_ART.draw_energy_beam(self, Vector2(0.0, cy), Vector2(0.0, seg_end), 18.0, flow_tint, flow_a)
			VFX_ART.draw_optical_flare(self, Vector2(0.0, seg_end), Vector2(30.0, 10.0), 0.0, flow_tint, flow_a * 0.78)

	# 4. Đầu chụp đỉnh và chân thang máy + đèn flare tiếp nhận
	for term_y in [-half_h, half_h - 12.0]:
		draw_rect(Rect2(-half_w - 8.0, term_y, shaft_w + 16.0, 12.0), Color(0.08, 0.16, 0.26, 0.98), true)
		draw_rect(Rect2(-half_w - 8.0, term_y, shaft_w + 16.0, 12.0), cyan, false, 1.8)
		VFX_ART.draw_energy_beam(self, Vector2(-half_w, term_y + 6.0), Vector2(half_w, term_y + 6.0), 8.0, flow_tint, 0.52 * pulse)
		VFX_ART.draw_optical_flare(self, Vector2(0.0, term_y + 6.0), Vector2(88.0, 18.0), 0.0, flow_tint, 0.62 * pulse)

	# 5. Vẽ TẤT CẢ các bậc thang Cabin đang active trên trục thang
	for c in _cabins:
		if not c["active"]:
			continue
		var cab_y: float = float(c["y"])
		var a: float = float(c["alpha"])
		var base_col: Color = emerald if active else cyan
		var cab_col := Color(base_col.r, base_col.g, base_col.b, base_col.a * a)

		# Kính chắn và lan can bảo vệ + hào quang dịu
		VFX_ART.draw_soft_light(self, Vector2(0.0, cab_y - 12.0), Vector2(shaft_w * 1.4, 72.0), base_col, (0.24 if active else 0.14) * a * pulse)
		draw_rect(Rect2(-half_w + 4.0, cab_y - 40.0, shaft_w - 8.0, 40.0), Color(cab_col.r, cab_col.g, cab_col.b, 0.12 * a), true)
		draw_rect(Rect2(-half_w + 4.0, cab_y - 40.0, shaft_w - 8.0, 40.0), Color(cab_col.r, cab_col.g, cab_col.b, 0.55 * a), false, 1.5)
		draw_rect(Rect2(-half_w + 4.0, cab_y - 20.0, 4.0, 20.0), cab_col, true)
		draw_rect(Rect2(half_w - 8.0, cab_y - 20.0, 4.0, 20.0), cab_col, true)

		# Sàn đệm từ tính nặng + lõi quang học
		draw_rect(Rect2(-half_w - 2.0, cab_y, shaft_w + 4.0, 12.0), Color(0.07, 0.15, 0.24, 0.98 * a), true)
		draw_rect(Rect2(-half_w - 2.0, cab_y, shaft_w + 4.0, 12.0), cab_col, false, 2.2)
		VFX_ART.draw_energy_beam(self, Vector2(-half_w + 4.0, cab_y + 6.0), Vector2(half_w - 4.0, cab_y + 6.0), 8.0, Color(0.82, 1.0, 1.0, 1.0), 0.80 * a)

		# Cặp luồng phản lực từ tính levitation dưới gầm cabin (thay hình thang phẳng cũ)
		var thrust_h: float = (24.0 + 7.0 * pulse) * a
		for jet_x in [-18.0, 18.0]:
			var noz := Vector2(jet_x, cab_y + 12.0)
			VFX_ART.draw_energy_beam(self, noz, noz + Vector2(0.0, thrust_h), 16.0, base_col, (0.68 if active else 0.48) * a)
			VFX_ART.draw_optical_flare(self, noz, Vector2(30.0, 10.0), 0.0, base_col, (0.78 if active else 0.54) * a)

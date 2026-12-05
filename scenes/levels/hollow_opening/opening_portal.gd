@tool
extends Area2D

@export var target_room := "Town"
@export var entry_marker := "left1"
@export var requires_interact := false
@export var size := Vector2(120, 220):
	set(value):
		size = Vector2(maxf(value.x, 16.0), maxf(value.y, 16.0))
		if is_node_ready():
			_refresh_shape()

## Các cờ tiến trình bắt buộc phải hoàn thành mới được bước qua cổng này
@export var required_meta_flags: PackedStringArray = []
## Thông báo nhắc nhở khi người chơi chạm vào cổng đang khóa
@export_multiline var locked_notice: String = ""
## Hiển thị màn chắn năng lượng cảnh báo cửa đang khóa
@export var show_lock_barrier: bool = true

var nearby: Node2D
var _lock_notice_cooldown := 0.0
var _anim_time := 0.0

func _ready() -> void:
	_refresh_shape()
	if Engine.is_editor_hint():
		return
	body_entered.connect(func(body):
		if body.is_in_group("player"):
			nearby = body
			if not requires_interact: enter())
	body_exited.connect(func(body):
		if body == nearby: nearby = null)

func _process(delta: float) -> void:
	if _lock_notice_cooldown > 0.0:
		_lock_notice_cooldown = maxf(0.0, _lock_notice_cooldown - delta)
	if not Engine.is_editor_hint():
		_anim_time += delta
		if required_meta_flags.size() > 0:
			queue_redraw()

func _refresh_shape() -> void:
	if not has_node("CollisionShape2D") or not has_meta("use_inspector_size"):
		return
	var rect := $CollisionShape2D.shape as RectangleShape2D
	if rect != null:
		if not rect.resource_local_to_scene:
			rect = rect.duplicate()
			$CollisionShape2D.shape = rect
		rect.size = size

func is_locked() -> bool:
	if required_meta_flags.is_empty():
		return false
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return false
	for flag in required_meta_flags:
		if not bool(gm.get_meta(flag, false)):
			return true
	return false

func enter() -> void:
	if is_locked():
		if _lock_notice_cooldown <= 0.0:
			_lock_notice_cooldown = 1.2
			var gm := get_node_or_null("/root/GameManager")
			if gm != null:
				var msg := locked_notice if not locked_notice.is_empty() else "🔒 Cửa đang khóa! Hãy hoàn thành mục tiêu màn chơi trước khi đi tiếp!"
				gm.notice.emit(msg)
		return

	var world := get_tree().get_first_node_in_group("world_controller")
	if world != null:
		world.call_deferred("travel", target_room, entry_marker, self)
	else:
		# Fallback cho trường hợp chạy thử nghiệm Scene độc lập trong Godot
		var next_scene_path: String = ""
		if target_room == "Danang_R09":
			next_scene_path = "res://scenes/levels/danang_coastal/r09_boss_arena.tscn"
		elif target_room == "Danang_R08":
			next_scene_path = "res://scenes/levels/danang_coastal/r08_rocky_dike_station.tscn"
		elif target_room == "Danang_R10":
			next_scene_path = "res://scenes/levels/danang_coastal/r10_dragon_bridge.tscn"
		elif target_room == "Danang_R07":
			next_scene_path = "res://scenes/levels/danang_coastal/r07_ship_hold.tscn"
		if not next_scene_path.is_empty() and ResourceLoader.exists(next_scene_path):
			get_tree().change_scene_to_file(next_scene_path)

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if requires_interact and is_instance_valid(nearby) and (event.is_action_pressed("attack") or event.is_action_pressed("interact")):
		enter()

func _draw() -> void:
	if not is_locked() or not show_lock_barrier:
		return

	var pulse := 0.75 + 0.25 * sin(_anim_time * 5.0)
	var half_w := size.x * 0.5
	var half_h := size.y * 0.5
	var rect := Rect2(-half_w, -half_h, size.x, size.y)

	# Màn chắn năng lượng đỏ khóa cửa
	draw_rect(rect, Color(0.95, 0.15, 0.15, 0.22 * pulse))
	draw_rect(rect, Color(1.0, 0.35, 0.3, 0.90 * pulse), false, 2.5)

	# Lưới điện năng lượng laser
	for i in range(1, 4):
		var y_pos := -half_h + (size.y / 4.0) * float(i)
		draw_line(Vector2(-half_w, y_pos), Vector2(half_w, y_pos), Color(1.0, 0.5, 0.35, 0.75 * pulse), 1.5)

	# Biểu tượng và chữ KHÓA
	var font := ThemeDB.fallback_font
	if font:
		draw_circle(Vector2(0, -12), 16.0, Color(0.1, 0.05, 0.05, 0.85))
		draw_circle(Vector2(0, -12), 16.0, Color(1.0, 0.25, 0.25, 0.95), false, 2.0)
		draw_string(font, Vector2(-16, -6), "🔒", HORIZONTAL_ALIGNMENT_CENTER, 32, 14, Color(1.0, 0.9, 0.4))
		draw_string(font, Vector2(-40, 16), Loc.t("KHÓA"), HORIZONTAL_ALIGNMENT_CENTER, 80, 10, Color(1.0, 0.4, 0.4, 0.95 * pulse))

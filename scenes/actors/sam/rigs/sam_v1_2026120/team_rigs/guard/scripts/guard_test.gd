extends Node2D
## Scene test Guard – không cần enemy.
##   Space / J : đỡ 1 đòn (impact tức thì tại điểm mặc định trên lưỡi kiếm)
##   B         : bắn 1 viên đạn từ phía trước vào lưỡi kiếm
##   H         : bật/tắt bắn liên thanh (test đỡ liên tục)
##   Chuột trái: đỡ đòn tại điểm click (chiếu lên lưỡi kiếm)
##   K         : bật/tắt knockback thật (di chuyển CharacterBody2D)
##   C         : hiện/ẩn khung collision (để thấy recoil hình ảnh không đụng collision)
##   F         : lật hướng      R : về chỗ cũ      S : slow-motion 0.25x

@export var bullet_speed := 2200.0
@export var autofire_interval := 0.14
@export var ground_y := 640.0

@onready var player: CharacterBody2D = $Player
@onready var sam: SamGuard = $Player/SamGuard
@onready var info: Label = $UI/Info

var show_collision := true
var autofire := false
var slowmo := false
var _fire_cd := 0.0
var _bullets: Array[Dictionary] = []
var _hits := 0
var _start_x := 0.0
var _demo := false
var _demo_t := 0.0
var _demo_events := [0.6, 1.5, 2.3, 2.45, 2.6, 2.75, 2.9, 3.05]
var _demo_i := 0


func _ready() -> void:
	_start_x = player.position.x
	sam.knockback_requested.connect(_on_knockback)
	sam.guard_impacted.connect(func(_p, _s): _hits += 1)
	_demo = "--demo" in OS.get_cmdline_user_args()
	_update_info()


func _on_knockback(impulse: Vector2) -> void:
	player.velocity += impulse


func _physics_process(delta: float) -> void:
	player.velocity.x = move_toward(player.velocity.x, 0.0, 900.0 * delta)
	player.velocity.y += 2000.0 * delta
	player.move_and_slide()


func _process(delta: float) -> void:
	if _demo:
		_demo_t += delta
		while _demo_i < _demo_events.size() and _demo_t >= _demo_events[_demo_i]:
			_fire_bullet()
			_demo_i += 1
	if autofire:
		_fire_cd -= delta
		if _fire_cd <= 0.0:
			_fire_cd = autofire_interval
			_fire_bullet()
	for b in _bullets:
		b.p = b.p.move_toward(b.target, bullet_speed * delta)
	for b in _bullets.duplicate():
		if b.p.distance_to(b.target) < 1.0:
			_bullets.erase(b)
			sam.guard_hit(sam.get_blade_point(b.target))
	queue_redraw()


func _fire_bullet() -> void:
	var target := sam.get_blade_point()
	target += Vector2(0, randf_range(-40, 40)).rotated(0.0)
	target = sam.get_blade_point(target)
	var dir := 1.0 if sam.facing_right else -1.0
	_bullets.append({p = target + Vector2(dir * 760.0, randf_range(-30, 30)), target = target})


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		sam.guard_hit(get_global_mouse_position())
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_SPACE, KEY_J:
			sam.guard_hit()
		KEY_B:
			_fire_bullet()
		KEY_H:
			autofire = not autofire
		KEY_K:
			sam.knockback_enabled = not sam.knockback_enabled
		KEY_C:
			show_collision = not show_collision
		KEY_F:
			sam.facing_right = not sam.facing_right
		KEY_R:
			player.position.x = _start_x
			player.velocity = Vector2.ZERO
		KEY_S:
			slowmo = not slowmo
			Engine.time_scale = 0.25 if slowmo else 1.0
	_update_info()


func _update_info() -> void:
	info.text = "Space/J: đỡ đòn   B: bắn đạn   H: liên thanh [%s]   Click: đỡ tại điểm\nK: knockback [%s]   C: collision [%s]   F: lật hướng   R: reset   S: slow 0.25x [%s]" % [
		"BẬT" if autofire else "tắt", "BẬT" if sam.knockback_enabled else "tắt",
		"hiện" if show_collision else "ẩn", "BẬT" if slowmo else "tắt"]


func _draw() -> void:
	# nền ô lưới + mặt đất
	for x in range(0, 1281, 64):
		draw_line(Vector2(x, 0), Vector2(x, 720), Color(1, 1, 1, 0.04))
	for y in range(0, 721, 64):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(1, 1, 1, 0.04))
	draw_rect(Rect2(-2000, ground_y, 5280, 400), Color(0.13, 0.12, 0.18))
	draw_line(Vector2(-2000, ground_y), Vector2(3280, ground_y), Color(0.35, 0.33, 0.45), 2.0)
	# đạn pixel
	for b in _bullets:
		var p: Vector2 = (b.p / 3.0).floor() * 3.0
		draw_rect(Rect2(p - Vector2(9, 3), Vector2(18, 6)), Color(1.0, 0.55, 0.25))
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(1, 1, 0.8))
	if show_collision:
		var shape := ($Player/CollisionShape2D as CollisionShape2D)
		var r := (shape.shape as RectangleShape2D).size
		draw_rect(Rect2(shape.global_position - r * 0.5, r), Color(0.3, 1.0, 0.4, 0.9), false, 2.0)

@tool
extends Node2D
class_name SecretChamberPipeMouths

## 2 Ống Thông Hơi Treo Lơ Lửng Giữa Phòng trong Khoang Bảo Trì Bí Mật (Map 2):
## - Thiết kế đồng nhất với 2 ống trên Cầu Rồng R10: thân ống thép công nghiệp, đường kính bằng nhau.
## - Treo lơ lửng từ trần phòng xuống giữa không trung, cuối 2 ống có miệng tròn xoè to (flared mouth).
## - Ống 1 (Ống Xả Từ R10 ⬇): Miệng xả luồng gió mát hướng xuống. Khi Sam từ R10 rơi xuống, Sam rơi ra từ miệng ống này.
## - Ống 2 (Ống Hút Lên R10 ⬆): Miệng hút có xoáy gió ngược chiều.
##   CƠ CHẾ ĐẶC BIỆT: Sam đứng vào khu vực hút dưới miệng ống này, sau 2 giây sẽ kích hoạt lực hút cực mạnh
##   phóng Sam ngược lên lại R10!

@export var drop_pipe_x: float = 1070.0
@export var updraft_pipe_x: float = 1170.0
@export var pipe_ceiling_y: float = 0.0
@export var pipe_bottom_y: float = 240.0
@export var pipe_diameter: float = 46.0
@export var suction_hold_time: float = 2.0

var _anim_t: float = 0.0
var _player_in_suction: bool = false
var _player_ref: CharacterBody2D = null
var _suction_timer: float = 0.0
var _is_launching: bool = false

@onready var suction_area: Area2D = $SuctionArea
@onready var drop_spawn_marker: Marker2D = $DropSpawnMarker

func _ready() -> void:
	add_to_group("secret_chamber_pipes")
	if suction_area:
		suction_area.position = Vector2(updraft_pipe_x, pipe_bottom_y + 70.0)
		var col_shape := suction_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col_shape and col_shape.shape is RectangleShape2D:
			(col_shape.shape as RectangleShape2D).size = Vector2(84.0, 160.0)
		suction_area.body_entered.connect(_on_suction_area_entered)
		suction_area.body_exited.connect(_on_suction_area_exited)
	if drop_spawn_marker:
		drop_spawn_marker.position = Vector2(drop_pipe_x, pipe_bottom_y + 46.0)

func _physics_process(delta: float) -> void:
	_anim_t += delta

	if Engine.is_editor_hint():
		if suction_area:
			suction_area.position = Vector2(updraft_pipe_x, pipe_bottom_y + 70.0)
			var col_shape := suction_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if col_shape and col_shape.shape is RectangleShape2D:
				(col_shape.shape as RectangleShape2D).size = Vector2(84.0, 160.0)
		if drop_spawn_marker:
			drop_spawn_marker.position = Vector2(drop_pipe_x, pipe_bottom_y + 46.0)
		queue_redraw()
		return

	if _player_in_suction and is_instance_valid(_player_ref) and not _is_launching:
		_suction_timer += delta
		var center_x := global_position.x + updraft_pipe_x
		var diff_x := center_x - _player_ref.global_position.x
		_player_ref.velocity.x += diff_x * 8.0 * delta

		if _suction_timer >= suction_hold_time:
			_launch_player_to_r10()
	else:
		if not _is_launching:
			_suction_timer = maxf(0.0, _suction_timer - delta * 3.0)

	queue_redraw()

func _on_suction_area_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_suction = true
		_player_ref = body as CharacterBody2D

func _on_suction_area_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_suction = false
		if not _is_launching:
			_suction_timer = 0.0
		_player_ref = null

func _launch_player_to_r10() -> void:
	_is_launching = true
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("r10_secret_area_completed", true)
		gm.notice.emit("🚀 VÙÙÙ! Lực hút cực mạnh phóng Sam ngược lên Cầu Rồng R10!")

	if is_instance_valid(_player_ref):
		_player_ref.velocity = Vector2(0.0, -650.0)

	# Chờ 0.28s để người chơi thấy nhân vật bay vọt vào miệng ống rồi chuyển cảnh
	var tw := create_tween()
	tw.tween_interval(0.28)
	tw.tween_callback(func():
		var world := get_tree().get_first_node_in_group("world_controller")
		if world != null:
			world.call_deferred("travel", "Danang_R10", "from_secret_vent", self)
		else:
			# Fallback chạy scene độc lập hoặc full map
			var full_map_holder := get_tree().root.find_child("Khu_R10_CauRong", true, false)
			if full_map_holder and is_instance_valid(_player_ref):
				_player_ref.global_position = Vector2(7860.0, 340.0)
				_player_ref.velocity = Vector2(0.0, -180.0)
				_is_launching = false
				_suction_timer = 0.0
			else:
				get_tree().change_scene_to_file("res://scenes/levels/danang_coastal/r10_dragon_bridge.tscn")
	)

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_t * 6.0)

	# 1. Vẽ Ống 1 (Ống Xả Từ R10 ⬇)
	_draw_single_hanging_pipe(drop_pipe_x, pipe_ceiling_y, pipe_bottom_y, pipe_diameter, true, pulse)

	# 2. Vẽ Ống 2 (Ống Hút Lên R10 ⬆)
	_draw_single_hanging_pipe(updraft_pipe_x, pipe_ceiling_y, pipe_bottom_y, pipe_diameter, false, pulse)

	# 3. Vẽ vòng xoáy hút & tiến trình đếm ngược nếu người chơi đang đứng trong khu vực hút
	if _player_in_suction and not Engine.is_editor_hint():
		var cx := updraft_pipe_x
		var u := clampf(_suction_timer / suction_hold_time, 0.0, 1.0)
		var remain := maxf(0.0, suction_hold_time - _suction_timer)

		var floor_y := pipe_bottom_y + 140.0
		# Vòng xoáy điện từ / luồng khí xoáy ngược lên miệng ống
		for ring_i in range(5):
			var r_t := fmod(_anim_t * 3.5 + float(ring_i) * 0.2, 1.0)
			var ry := lerpf(floor_y, pipe_bottom_y + 36.0, r_t)
			var rw := lerpf(38.0, 24.0, r_t)
			draw_arc(Vector2(cx, ry), rw, 0.0, TAU, 16, Color(1.0, 0.85, 0.25, (1.0 - r_t) * 0.85), 2.0)

		# Vòng tròn tiến trình đếm ngược quanh chân
		draw_arc(Vector2(cx, floor_y - 4.0), 32.0, -PI * 0.5, -PI * 0.5 + u * TAU, 32, Color(1.0, 0.9, 0.35, 0.95), 3.5)

		var font := ThemeDB.fallback_font
		if font:
			var txt := "ĐANG HÚT LÊN R10... %.1fs" % remain
			draw_string(font, Vector2(cx - 90.0, floor_y - 56.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 180, 11, Color(1.0, 0.92, 0.40, 0.98))

## Vẽ thân ống treo lơ lửng với miệng phễu công nghiệp chân thực (Industrial Flared Bellmouth)
func _draw_single_hanging_pipe(cx: float, y_top: float, y_bot: float, d: float, is_drop: bool, pulse: float) -> void:
	var half_d := d * 0.5
	var x0 := cx - half_d
	var h := y_bot - y_top
	var accent_col := Color(0.35, 0.92, 1.0, 0.95) if is_drop else Color(1.0, 0.85, 0.25, 0.95)

	# 1. Dây cáp xoắn đôi & tăng đơ căng cáp (Steel Guy-wire Rigging & Turnbuckles)
	var cable_col := Color(0.55, 0.62, 0.72, 0.85)
	draw_line(Vector2(x0 - 5.0, y_top), Vector2(x0 - 14.0, y_bot * 0.65), cable_col, 2.0)
	draw_line(Vector2(x0 + d + 5.0, y_top), Vector2(x0 + d + 14.0, y_bot * 0.65), cable_col, 2.0)
	# Tăng đơ kim loại ở giữa dây cáp
	draw_rect(Rect2(x0 - 16.0, y_bot * 0.35 - 6.0, 5.0, 12.0), Color(0.25, 0.28, 0.35), true)
	draw_rect(Rect2(x0 + d + 11.0, y_bot * 0.35 - 6.0, 5.0, 12.0), Color(0.25, 0.28, 0.35), true)
	# Khuyên mắt neo cáp
	draw_circle(Vector2(x0 - 14.0, y_bot * 0.65), 3.2, Color(0.85, 0.72, 0.25, 0.95))
	draw_circle(Vector2(x0 + d + 14.0, y_bot * 0.65), 3.2, Color(0.85, 0.72, 0.25, 0.95))

	# 2. Thân ống kim loại hình trụ với hiệu ứng bóng khối 3D (Cylindrical Metallic Gradient)
	draw_rect(Rect2(x0, y_top, d, h), Color(0.18, 0.22, 0.30, 0.98), true)
	# Mảng tối bên trái
	draw_rect(Rect2(x0, y_top, 6.0, h), Color(0.08, 0.10, 0.15, 0.95), true)
	# Dải bóng sáng kim loại phay xước
	draw_rect(Rect2(x0 + d * 0.32, y_top, 8.0, h), Color(0.48, 0.58, 0.72, 0.65), true)
	draw_rect(Rect2(x0 + d * 0.38, y_top, 2.5, h), Color(0.82, 0.92, 1.0, 0.75), true)
	# Mép phải phản xạ
	draw_rect(Rect2(x0 + d - 5.0, y_top, 5.0, h), Color(0.10, 0.12, 0.18, 0.85), true)

	# 3. Gân dập nổi xoắn ốc chịu lực (Corrugated Spiral Ribs) mỗi 24px dọc thân ống
	var cur_y := y_top + 16.0
	while cur_y < y_bot - 8.0:
		draw_line(Vector2(x0, cur_y + 2.0), Vector2(x0 + d, cur_y - 2.0), Color(0.08, 0.10, 0.16, 0.95), 2.0)
		draw_line(Vector2(x0 + 2.0, cur_y + 1.0), Vector2(x0 + d - 2.0, cur_y - 3.0), Color(0.55, 0.68, 0.82, 0.65), 1.0)
		cur_y += 24.0

	# 4. Các khớp nối mặt bích bắt bu-lông lục giác (Flange Collars)
	var num_flanges := int(h / 65.0)
	for fi in range(num_flanges):
		var fy := y_top + 42.0 + float(fi) * 65.0
		draw_rect(Rect2(x0 - 4.0, fy - 5.0, d + 8.0, 10.0), Color(0.28, 0.32, 0.42, 0.98), true)
		draw_line(Vector2(x0 - 4.0, fy - 5.0), Vector2(x0 + d + 4.0, fy - 5.0), Color(0.65, 0.75, 0.88, 0.85), 1.2)
		draw_line(Vector2(x0 - 4.0, fy + 5.0), Vector2(x0 + d + 4.0, fy + 5.0), Color(0.08, 0.10, 0.14, 0.95), 1.4)
		draw_line(Vector2(x0 - 3.0, fy), Vector2(x0 + d + 3.0, fy), accent_col, 1.2)
		for bi in range(4):
			var bx := x0 + 1.0 + float(bi) * ((d - 2.0) / 3.0)
			draw_circle(Vector2(bx, fy + 0.5), 2.0, Color(0.10, 0.12, 0.16, 0.95))
			draw_circle(Vector2(bx - 0.4, fy - 0.4), 1.2, Color(0.82, 0.88, 0.95, 0.95))

	# 5. MIỆNG LOE TRÒN CÔNG NGHIỆP Ở CUỐI ỐNG (Industrial Flared Bellmouth Cowl)
	var bell_h := 38.0
	var bell_w_top := d
	var bell_w_bot := d * 1.54
	var bell_pts := PackedVector2Array([
		Vector2(cx - bell_w_top * 0.5, y_bot - 8.0),
		Vector2(cx + bell_w_top * 0.5, y_bot - 8.0),
		Vector2(cx + bell_w_bot * 0.5, y_bot + bell_h),
		Vector2(cx - bell_w_bot * 0.5, y_bot + bell_h)
	])
	# Thân phễu thép
	draw_colored_polygon(bell_pts, Color(0.22, 0.26, 0.35, 0.98))
	# Highlight kim loại dọc phễu
	var bell_hi_pts := PackedVector2Array([
		Vector2(cx - bell_w_top * 0.12, y_bot - 8.0),
		Vector2(cx + bell_w_top * 0.12, y_bot - 8.0),
		Vector2(cx + bell_w_bot * 0.15, y_bot + bell_h),
		Vector2(cx - bell_w_bot * 0.08, y_bot + bell_h)
	])
	draw_colored_polygon(bell_hi_pts, Color(0.48, 0.58, 0.72, 0.55))
	draw_polyline(bell_pts, Color(0.08, 0.10, 0.15, 0.95), 2.0)

	# Vành mép cuộn gia cường tròn trịa ở đáy phễu (Rolled Flange Rim)
	var rim_y := y_bot + bell_h
	draw_rect(Rect2(cx - bell_w_bot * 0.5 - 5.0, rim_y - 4.0, bell_w_bot + 10.0, 9.0), Color(0.28, 0.34, 0.44, 0.98), true)
	draw_line(Vector2(cx - bell_w_bot * 0.5 - 5.0, rim_y - 4.0), Vector2(cx + bell_w_bot * 0.5 + 5.0, rim_y - 4.0), Color(0.85, 0.92, 1.0, 0.9), 1.5)
	draw_line(Vector2(cx - bell_w_bot * 0.5 - 5.0, rim_y + 5.0), Vector2(cx + bell_w_bot * 0.5 + 5.0, rim_y + 5.0), Color(0.08, 0.10, 0.14, 0.95), 1.5)
	draw_line(Vector2(cx - bell_w_bot * 0.5 - 3.0, rim_y + 0.5), Vector2(cx + bell_w_bot * 0.5 + 3.0, rim_y + 0.5), accent_col, 1.8)

	# Hàng bu-lông tròn viền quanh mép loa
	for bi in range(6):
		var bx := cx - bell_w_bot * 0.5 + float(bi) * (bell_w_bot / 5.0)
		draw_circle(Vector2(bx, rim_y + 0.5), 1.8, Color(0.12, 0.14, 0.18, 0.95))
		draw_circle(Vector2(bx - 0.4, rim_y + 0.1), 1.0, Color(0.85, 0.90, 0.98, 0.9))

	# Họng sâu bên trong miệng phễu (Dark Aero Duct Throat)
	draw_rect(Rect2(cx - bell_w_bot * 0.44, rim_y + 4.0, bell_w_bot * 0.88, 5.0), Color(0.06, 0.08, 0.12, 0.98), true)

	# 6. BIỂN HIỆU CHỈ DẪN VÀ KHÍ ĐỘNG HỌC CÔNG NGHIỆP
	var font := ThemeDB.fallback_font
	if is_drop:
		# --- Ống Xả Từ R10 (Exhaust Drop Tube) ---
		# Cánh dẫn hướng gió thổi chúc xuống (Downward Aero Diffusers)
		for di in range(3):
			var dy := rim_y + 6.0 + float(di) * 12.0
			var span := 14.0 - float(di) * 3.0
			draw_line(Vector2(cx - span, dy), Vector2(cx, dy + 5.0), Color(0.35, 0.92, 1.0, 0.80 + pulse * 0.15), 2.0)
			draw_line(Vector2(cx + span, dy), Vector2(cx, dy + 5.0), Color(0.35, 0.92, 1.0, 0.80 + pulse * 0.15), 2.0)

		if font:
			draw_string(font, Vector2(cx - 50.0, y_bot - 18.0), Loc.t("ỐNG XẢ R10 ⬇"), HORIZONTAL_ALIGNMENT_CENTER, 100, 10, Color(0.35, 0.95, 1.0, 0.95))
			draw_string(font, Vector2(cx - 50.0, rim_y + 46.0), Loc.t("[LỐI RƠI XUỐNG]"), HORIZONTAL_ALIGNMENT_CENTER, 100, 8, Color(0.75, 0.92, 1.0, 0.80))
	else:
		# --- Ống Hút Lên R10 (Suction Lift Tube) ---
		# Cánh tua-bin stator tròn hút khí ngược lên họng ống
		var ang_base := _anim_t * 4.5
		for vi in range(4):
			var va := ang_base + float(vi) * (TAU / 4.0)
			var vp1 := Vector2(cx, rim_y + 2.0)
			var vp2 := vp1 + Vector2(cos(va) * (bell_w_bot * 0.38), sin(va) * 5.0)
			draw_line(vp1, vp2, Color(1.0, 0.85, 0.25, 0.80 + pulse * 0.15), 1.8)

		if font:
			draw_string(font, Vector2(cx - 55.0, y_bot - 18.0), Loc.t("ỐNG HÚT R10 ⬆"), HORIZONTAL_ALIGNMENT_CENTER, 110, 10, Color(1.0, 0.85, 0.25, 0.95))
			draw_string(font, Vector2(cx - 70.0, rim_y + 46.0), Loc.t("[ĐỨNG VÀO ĐỂ HÚT LÊN 2S]"), HORIZONTAL_ALIGNMENT_CENTER, 140, 8, Color(1.0, 0.95, 0.60, 0.90 + pulse * 0.10))

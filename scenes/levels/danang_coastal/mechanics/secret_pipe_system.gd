@tool
extends Node2D
class_name SecretPipeSystem

## Hệ thống 2 Đường Ống Dài Đâm Sâu & Bậc Xuống Khu Bí Mật (Room 10):
## 1. Cơ chế kích hoạt: Chỉ sau khi Sam bám tường Trụ 3 leo lên thành công (r10_pillar3_climb_completed == true)
##    thì toàn bộ khu vực bí ẩn mới xuất hiện (sàn nứt loé sáng, 2 bậc xuống và 2 đường ống thông gió).
## 2. Hai bậc nhảy vách Trụ 4 (SafeLedge 1 tại y=520, SafeLedge 2 tại y=660) được kéo dài rộng rãi (w = 136px) dễ tiếp đất.
## 3. Platform 3 nằm tại x = 7760..7860, y = 680.
## 4. Hai đường ống (Drop Pipe tại x = 7850, Updraft Pipe tại x = 7905) nằm sát cạnh Platform 3,
##    kéo dài đâm sâu từ y = 632 xuống tận y = 1240 (vượt xa chân 4 cột trụ tại y = 844),
##    tạo hiệu ứng 2 trục ống dẫn thông ngầm xuống tận Khoang Bảo Trì Bí Mật!

@export var platform3_x: float = 7664.0
@export var platform3_y: float = 690.0
@export var platform3_w: float = 152.0
@export var platform3_h: float = 26.0

@export var drop_pipe_pos: Vector2 = Vector2(7856.0, 684.0)
@export var updraft_pipe_pos: Vector2 = Vector2(7924.0, 684.0)
@export var secret_hold_target: Vector2 = Vector2(7740.0, 1480.0)

var _secret_revealed := false
var _anim_t := 0.0

@onready var platform3_body: StaticBody2D = $Platform3
@onready var drop_pipe_area: Area2D = $DropPipeArea
@onready var updraft_return_area: Area2D = $UpdraftReturnArea

func _ready() -> void:
	add_to_group("secret_pipe_system")
	if drop_pipe_area:
		drop_pipe_area.body_entered.connect(_on_drop_pipe_entered)
	if updraft_return_area:
		updraft_return_area.body_entered.connect(_on_updraft_return_entered)

	var gm := get_node_or_null("/root/GameManager")
	_secret_revealed = (gm != null and bool(gm.get_meta("r10_pillar3_climb_completed", false))) or Engine.is_editor_hint()
	_update_visibility()
	queue_redraw()

func _physics_process(delta: float) -> void:
	_anim_t += delta

	if not Engine.is_editor_hint():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null:
			if bool(gm.get_meta("danang_secret_energy_core", false)) or bool(gm.get_meta("secret_crystal_viewed", false)):
				if not bool(gm.get_meta("r10_secret_area_completed", false)):
					gm.set_meta("r10_secret_area_completed", true)

			var climb_done: bool = bool(gm.get_meta("r10_pillar3_climb_completed", false))
			if climb_done != _secret_revealed:
				_secret_revealed = climb_done
				_update_visibility()

	queue_redraw()

func show_platform3() -> void:
	_secret_revealed = true
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("r10_pillar3_climb_completed", true)
	_update_visibility()
	queue_redraw()

func _update_visibility() -> void:
	# Bật / tắt hiển thị và va chạm của 2 bậc nhảy xuống SafeLedge_OuterDescend1 và 2
	var parent := get_parent()
	if parent != null:
		var ledge1 := parent.get_node_or_null("SafeLedge_OuterDescend1")
		if is_instance_valid(ledge1):
			ledge1.visible = _secret_revealed
			for col in ledge1.find_children("", "CollisionShape2D"):
				col.set_deferred("disabled", not _secret_revealed)
		var ledge2 := parent.get_node_or_null("SafeLedge_OuterDescend2")
		if is_instance_valid(ledge2):
			ledge2.visible = _secret_revealed
			for col in ledge2.find_children("", "CollisionShape2D"):
				col.set_deferred("disabled", not _secret_revealed)

	# Bật / tắt Platform 3
	if platform3_body:
		platform3_body.visible = _secret_revealed
		for col in platform3_body.find_children("", "CollisionShape2D"):
			col.set_deferred("disabled", not _secret_revealed)

	# Bật / tắt nắp chắn ống thổi (Sam không nhảy vào được từ trên)
	var updraft_cap := get_node_or_null("UpdraftCap") as StaticBody2D
	if updraft_cap:
		updraft_cap.visible = _secret_revealed
		for col in updraft_cap.find_children("", "CollisionShape2D"):
			col.set_deferred("disabled", not _secret_revealed)

	# Bật / tắt vùng kích hoạt ống rơi
	if drop_pipe_area:
		drop_pipe_area.monitoring = _secret_revealed

func _on_drop_pipe_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or not _secret_revealed:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("🌀 Sam chui vào đường ống hút... Trượt thẳng xuống Khoang Bảo Trì!")

	var world := get_tree().get_first_node_in_group("world_controller")
	if world != null:
		world.call_deferred("travel", "Danang_Secret", "from_r10_pipe", self)
	else:
		var full_map_holder := get_tree().root.find_child("KhuAn_KhoangBaoTri", true, false)
		if full_map_holder:
			body.global_position = secret_hold_target
			if body is CharacterBody2D:
				(body as CharacterBody2D).velocity = Vector2(0.0, 160.0)
		else:
			get_tree().change_scene_to_file("res://scenes/levels/danang_coastal/secret_bridge_maintenance.tscn")

func _on_updraft_return_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("r10_secret_area_completed", true)
		gm.notice.emit("💨 Sam đã khám phá Khoang Bảo Trì Bí Mật & được phóng ngược lên! Cổng sang Map 3 (Miền Tây) đã mở!")
	# Đẩy ngược Sam lên lại bệ Platform 3
	body.global_position = Vector2(platform3_x + 50.0, platform3_y - 28.0)
	if body is CharacterBody2D:
		(body as CharacterBody2D).velocity = Vector2(0.0, -260.0)

func _draw() -> void:
	# Chỉ xuất hiện sau khi Sam hoàn thành leo bám trụ lên mặt cầu thành công
	if not _secret_revealed and not Engine.is_editor_hint():
		return

	var pulse := 0.5 + 0.5 * sin(_anim_t * 5.0)

	# 1. Vẽ duy nhất 1 bậc đá màu xám xuống lối ẩn, đồng nhất với sàn bờ kè tại y = 690.0 (x = 7664..7816)
	_draw_stone_descent_slab(7664.0, 7816.0, 690.0, 26.0)

	# 2. Vẽ 2 Đường Ống Siêu Dài giãn đều đâm sâu từ y = 684 xuống tận y = 1240 (vượt xa đáy 4 cột trụ tại y = 844)
	_draw_long_pipe_network(drop_pipe_pos.x, updraft_pipe_pos.x, 684.0, 1240.0, pulse)

## Vẽ bậc đá màu xám xuống lối ẩn, đồng nhất với thiết kế sàn bờ kè bên phải và khớp với hình nền (y0 = 690)
func _draw_stone_descent_slab(x0: float, x1: float, y0: float, h: float) -> void:
	var w := x1 - x0
	# Khối đá xám bê tông bờ kè vững chắc
	draw_rect(Rect2(x0, y0, w, h), Color(0.44, 0.47, 0.52, 0.98), true)
	draw_rect(Rect2(x0, y0 + h - 6.0, w, 6.0), Color(0.22, 0.25, 0.30, 0.98), true)
	# Mép đỉnh bậc đá xám sáng vát cạnh
	draw_rect(Rect2(x0, y0, w, 4.0), Color(0.68, 0.72, 0.76, 0.98), true)
	draw_line(Vector2(x0, y0 + 4.5), Vector2(x1, y0 + 4.5), Color(0.28, 0.31, 0.36, 0.92), 1.5)

	# Các rãnh chia khối đá xám tự nhiên
	var block_w := 44.0
	var bx := x0
	var idx := 0
	while bx < x1:
		var bw := minf(block_w, x1 - bx)
		var tone := 0.03 * float((idx % 3) - 1)
		var slab_col := Color(0.48 + tone, 0.51 + tone, 0.56 + tone, 0.96)
		draw_rect(Rect2(bx + 1.5, y0 + 5.0, maxf(2.0, bw - 3.0), h - 11.0), slab_col, true)
		if bx > x0 + 1.0:
			draw_line(Vector2(bx, y0), Vector2(bx, y0 + h), Color(0.24, 0.27, 0.32, 0.95), 2.0)
		bx += block_w
		idx += 1

## Vẽ Platform 3 địa hình cống nước chuẩn công nghiệp
func _draw_sewer_platform3(px: float, py: float, pw: float, ph: float, pulse: float) -> void:
	# Khung dầm chữ I chịu tải nặng
	draw_rect(Rect2(px, py, pw, ph), Color(0.12, 0.15, 0.22, 0.98), true)
	# Giá đỡ chữ V đôi chống vào trụ bên dưới
	draw_line(Vector2(px + 12.0, py + ph), Vector2(px - 14.0, py + ph + 24.0), Color(0.14, 0.16, 0.24, 0.95), 3.2)
	draw_line(Vector2(px + pw - 12.0, py + ph), Vector2(px + pw + 14.0, py + ph + 24.0), Color(0.14, 0.16, 0.24, 0.95), 3.2)

	# Gờ an toàn trên mép sàn (toe-board) viền sơn vàng đen phản quang
	draw_rect(Rect2(px, py, pw, 4.0), Color(1.0, 0.85, 0.25, 0.98), true)
	var num_s := int(pw / 16.0)
	for si in range(num_s):
		var sx := px + float(si) * 16.0
		draw_line(Vector2(sx, py), Vector2(sx + 7.0, py + 4.0), Color(0.12, 0.10, 0.08, 0.95), 2.2)

	# Các nan thép grating đan chéo
	for gi in range(int(pw / 12.0)):
		var gx := px + 6.0 + float(gi) * 12.0
		draw_line(Vector2(gx, py + 5.0), Vector2(gx + 5.0, py + ph - 2.0), Color(0.42, 0.62, 0.85, 0.70), 1.5)

	# Đèn tín hiệu cống nhấp nháy ở 2 góc bệ
	var light_col := Color(0.35, 0.95, 1.0, 0.85 + pulse * 0.15)
	draw_circle(Vector2(px + 5.0, py + ph * 0.5), 3.0, light_col)
	draw_circle(Vector2(px + pw - 5.0, py + ph * 0.5), 3.0, light_col)

## Vẽ hệ thống 2 đường ống siêu dài đâm sâu qua đáy sông xuống khoang bảo trì
func _draw_long_pipe_network(drop_x: float, updraft_x: float, y_top: float, y_bottom: float, pulse: float) -> void:
	var pipe_w := 38.0
	var water_line_y := 844.0

	# 1. Các thanh giằng thép chịu lực nối 2 ống với nhau dọc theo chiều sâu
	var brace_ys := [720.0, 780.0, 840.0, 920.0, 1020.0, 1140.0, 1220.0]
	for by in brace_ys:
		draw_rect(Rect2(drop_x + pipe_w * 0.4, by - 4.0, (updraft_x - drop_x) - pipe_w * 0.8, 8.0), Color(0.10, 0.12, 0.18, 0.95), true)
		draw_line(Vector2(drop_x + pipe_w * 0.5, by - 6.0), Vector2(updraft_x - pipe_w * 0.5, by + 6.0), Color(0.85, 0.70, 0.22, 0.85), 1.8)
		draw_line(Vector2(drop_x + pipe_w * 0.5, by + 6.0), Vector2(updraft_x - pipe_w * 0.5, by - 6.0), Color(0.85, 0.70, 0.22, 0.85), 1.8)

	# 2. Vẽ Ống Trượt Xuống (Drop Pipe tại drop_x = 7850)
	_draw_single_deep_pipe(drop_x, y_top, y_bottom, water_line_y, pipe_w, true, pulse)

	# 3. Vẽ Ống Gió Phóng Lên (Updraft Pipe tại updraft_x = 7905)
	_draw_single_deep_pipe(updraft_x, y_top, y_bottom, water_line_y, pipe_w, false, pulse)

## Vẽ chi tiết 1 đường ống siêu dài chuẩn công nghiệp chân thực
func _draw_single_deep_pipe(cx: float, y0: float, y1: float, water_y: float, pw: float, is_drop: bool, pulse: float) -> void:
	var x0 := cx - pw * 0.5
	var total_h := y1 - y0

	# 1. Thân ống kim loại hình trụ với hiệu ứng đổ bóng khối 3D (Cylindrical Metallic Gradient)
	# A. Nền thân ống kim loại mạ kẽm (Galvanized Steel)
	draw_rect(Rect2(x0, y0, pw, total_h), Color(0.18, 0.22, 0.30, 0.98), true)
	# Mảng tối bên trái (Occlusion shadow)
	draw_rect(Rect2(x0, y0, 5.0, total_h), Color(0.08, 0.10, 0.15, 0.95), true)
	# Dải bóng sáng kim loại phay xước (Brushed specular highlight streak)
	draw_rect(Rect2(x0 + pw * 0.30, y0, 7.0, total_h), Color(0.48, 0.58, 0.72, 0.65), true)
	draw_rect(Rect2(x0 + pw * 0.36, y0, 2.5, total_h), Color(0.80, 0.90, 1.0, 0.75), true)
	# Mảng bóng phản xạ mép phải
	draw_rect(Rect2(x0 + pw - 4.0, y0, 4.0, total_h), Color(0.10, 0.12, 0.18, 0.85), true)

	# B. Hiệu ứng khúc xạ chìm dưới mặt nước sông Hàn (water_y -> y1)
	if y1 > water_y:
		var sub_h := y1 - water_y
		draw_rect(Rect2(x0, water_y, pw, sub_h), Color(0.06, 0.22, 0.28, 0.45), true)

	# 2. Các đường gân dập nổi xoắn ốc chịu lực (Corrugated Spiral Ribs) mỗi 24px dọc thân ống
	var cur_y := y0 + 14.0
	while cur_y < y1 - 8.0:
		var is_sub := cur_y >= water_y
		var rib_dark := Color(0.07, 0.09, 0.14, 0.95) if not is_sub else Color(0.04, 0.12, 0.18, 0.95)
		var rib_light := Color(0.55, 0.68, 0.82, 0.75) if not is_sub else Color(0.25, 0.50, 0.62, 0.60)
		draw_line(Vector2(x0, cur_y + 2.0), Vector2(x0 + pw, cur_y - 2.0), rib_dark, 2.0)
		draw_line(Vector2(x0 + 2.0, cur_y + 1.0), Vector2(x0 + pw - 2.0, cur_y - 3.0), rib_light, 1.0)
		cur_y += 24.0

	# 3. Các khớp nối mặt bích gang đúc dày bắt bu-lông lục giác (Cast Steel Flanges) mỗi 110px
	var flange_ys := [y0 + 70.0, y0 + 180.0, water_y, water_y + 120.0, water_y + 240.0, water_y + 360.0]
	for fy in flange_ys:
		if fy <= y1:
			var collar_col := Color(0.28, 0.32, 0.42, 0.98)
			var ring_accent := Color(0.85, 0.70, 0.22, 0.95) if is_drop else Color(0.35, 0.88, 1.0, 0.95)
			# Thân mặt bích dày
			draw_rect(Rect2(x0 - 4.0, fy - 5.0, pw + 8.0, 10.0), collar_col, true)
			draw_line(Vector2(x0 - 4.0, fy - 5.0), Vector2(x0 + pw + 4.0, fy - 5.0), Color(0.65, 0.75, 0.88, 0.85), 1.2)
			draw_line(Vector2(x0 - 4.0, fy + 5.0), Vector2(x0 + pw + 4.0, fy + 5.0), Color(0.08, 0.10, 0.14, 0.95), 1.4)
			draw_line(Vector2(x0 - 3.0, fy), Vector2(x0 + pw + 3.0, fy), ring_accent, 1.2)
			# 4 Bu-lông lục giác với bóng đổ 3D
			for bi in range(4):
				var bx := x0 + 1.0 + float(bi) * ((pw - 2.0) / 3.0)
				draw_circle(Vector2(bx, fy + 0.5), 2.2, Color(0.10, 0.12, 0.16, 0.95))
				draw_circle(Vector2(bx - 0.4, fy - 0.4), 1.4, Color(0.82, 0.88, 0.95, 0.95))

	# 4. Vòng sóng bọt nước nơi ống đâm vào mặt sông Hàn (water_y = 844)
	draw_ellipse_ring(Vector2(cx, water_y), pw * 0.75, 5.0, Color(0.70, 0.92, 1.0, 0.85))
	draw_ellipse_ring(Vector2(cx, water_y + 2.5), pw * 0.95, 7.0, Color(0.30, 0.70, 0.95, 0.45))

	# 5. MIỆNG ỐNG THÔNG HƠI CÔNG NGHIỆP TRÊN MẶT CẦU (Industrial Cowl Mouth)
	var cowl_h := 14.0
	var cowl_w := pw + 10.0
	var cowl_col := Color(0.24, 0.28, 0.38, 0.98)
	var accent_col := Color(0.35, 0.92, 1.0, 0.95) if is_drop else Color(1.0, 0.82, 0.25, 0.95)

	# Vành miệng ống loe chịu lực
	draw_rect(Rect2(cx - cowl_w * 0.5, y0, cowl_w, cowl_h), cowl_col, true)
	draw_line(Vector2(cx - cowl_w * 0.5, y0), Vector2(cx + cowl_w * 0.5, y0), Color(0.85, 0.92, 1.0, 0.9), 1.8)
	draw_line(Vector2(cx - cowl_w * 0.5, y0 + cowl_h), Vector2(cx + cowl_w * 0.5, y0 + cowl_h), Color(0.08, 0.10, 0.14, 0.95), 1.5)
	draw_rect(Rect2(cx - cowl_w * 0.5 + 2.0, y0 + cowl_h - 3.5, cowl_w - 4.0, 2.5), accent_col, true)

	# Hàng đinh tán bu-lông quanh miệng ống
	for bolt_i in range(5):
		var bx := cx - cowl_w * 0.5 + 4.0 + float(bolt_i) * ((cowl_w - 8.0) / 4.0)
		draw_circle(Vector2(bx, y0 + cowl_h * 0.45), 1.8, Color(0.12, 0.14, 0.18, 0.95))
		draw_circle(Vector2(bx - 0.4, y0 + cowl_h * 0.45 - 0.4), 1.0, Color(0.85, 0.90, 0.98, 0.9))

	var font := ThemeDB.fallback_font
	if is_drop:
		# --- ỐNG HÚT (INTAKE 01): Miệng hút có lưới bảo vệ kim cương & cánh xoáy khí bên trong ---
		# Lưới thép đan mắt cáo (Safety Wire Mesh) bảo vệ miệng ống
		var mesh_y := y0 - 1.0
		for mi in range(4):
			var mx := cx - pw * 0.4 + float(mi) * (pw * 0.26)
			draw_line(Vector2(mx, mesh_y), Vector2(mx + 6.0, mesh_y + 10.0), Color(0.40, 0.50, 0.65, 0.70), 1.2)
			draw_line(Vector2(mx + 6.0, mesh_y), Vector2(mx, mesh_y + 10.0), Color(0.40, 0.50, 0.65, 0.70), 1.2)

		# Vòm hút khí hình bán nguyệt mạ crom
		draw_arc(Vector2(cx, y0), pw * 0.45, PI, TAU, 14, Color(0.35, 0.88, 1.0, 0.85), 2.0)
		draw_line(Vector2(cx - pw * 0.45, y0), Vector2(cx + pw * 0.45, y0), Color(0.35, 0.88, 1.0, 0.85), 1.5)

		# Chữ stencil công nghiệp: ỐNG HÚT (INTAKE)
		if font:
			draw_string(font, Vector2(cx - 36.0, y0 - 18.0), "ỐNG HÚT ⬇", HORIZONTAL_ALIGNMENT_CENTER, 72, 10, Color(0.35, 0.95, 1.0, 0.95 + pulse * 0.05))
			draw_string(font, Vector2(cx - 36.0, y0 - 7.0), "[NHẢY VÀO]", HORIZONTAL_ALIGNMENT_CENTER, 72, 8, Color(0.85, 0.98, 1.0, 0.75))

		# Cánh tua-bin khí xoáy chìm bên trong ống
		var swirl_ang := _anim_t * 6.0
		for vi in range(3):
			var vang := swirl_ang + float(vi) * (TAU / 3.0)
			var vp1 := Vector2(cx, y0 + 18.0)
			var vp2 := vp1 + Vector2(cos(vang) * 11.0, sin(vang) * 4.0)
			draw_line(vp1, vp2, Color(0.45, 0.90, 1.0, 0.70), 1.8)

		# Hạt bụi/ẩm bị hút cuộn tròn vào miệng ống
		var p_t := fmod(_anim_t * 2.8, 1.0)
		var p_pos := Vector2(cx + cos(_anim_t * 5.0) * (14.0 * (1.0 - p_t)), y0 - 18.0 * (1.0 - p_t) + 3.0)
		draw_circle(p_pos, 1.8 * p_t, Color(0.50, 0.95, 1.0, 0.85))

	else:
		# --- ỐNG THỔI (EXHAUST 02): Miệng xả có các cánh chớp định hướng (Louvers) & đồng hồ áp suất ---
		# Các cánh chớp kim loại xiên (Directional Exhaust Louvers)
		for li in range(3):
			var ly := y0 + 2.0 + float(li) * 3.8
			draw_line(Vector2(cx - pw * 0.42, ly), Vector2(cx + pw * 0.42, ly + 2.0), Color(0.12, 0.14, 0.18, 0.95), 2.2)
			draw_line(Vector2(cx - pw * 0.42, ly - 0.8), Vector2(cx + pw * 0.42, ly + 1.2), Color(0.70, 0.80, 0.95, 0.80), 1.0)

		# Nắp lưới vát chắn bảo vệ bên trên miệng
		draw_rect(Rect2(x0 - 2.0, y0 - 2.0, pw + 4.0, 5.0), Color(0.18, 0.16, 0.12, 0.95), true)
		draw_line(Vector2(x0 - 2.0, y0), Vector2(x0 + pw + 2.0, y0), Color(1.0, 0.85, 0.25, 0.95), 1.8)

		# Chữ stencil công nghiệp: ỐNG THỔI (EXHAUST)
		if font:
			draw_string(font, Vector2(cx - 36.0, y0 - 18.0), "ỐNG THỔI ⬆", HORIZONTAL_ALIGNMENT_CENTER, 72, 10, Color(1.0, 0.86, 0.28, 0.95 + pulse * 0.05))
			draw_string(font, Vector2(cx - 36.0, y0 - 7.0), "[LỐI LÊN]", HORIZONTAL_ALIGNMENT_CENTER, 72, 8, Color(1.0, 0.6, 0.35, 0.85))

		# Đồng hồ đo áp suất cơ học gắn bên hông ống (Analog Pressure Gauge)
		var gauge_c := Vector2(x0 + pw + 6.0, y0 + 24.0)
		# Đế gá bằng đồng
		draw_rect(Rect2(x0 + pw, y0 + 21.0, 6.0, 6.0), Color(0.25, 0.22, 0.16), true)
		# Mặt đồng hồ viền đồng vàng kim
		draw_circle(gauge_c, 6.5, Color(0.10, 0.12, 0.16, 0.98))
		draw_circle(gauge_c, 6.5, Color(0.85, 0.70, 0.25, 0.95), false, 1.4)
		draw_circle(gauge_c, 5.0, Color(0.92, 0.90, 0.82, 0.95))
		# Vạch chia và kim đo màu đỏ rung nhẹ
		draw_line(Vector2(gauge_c.x - 3.0, gauge_c.y), Vector2(gauge_c.x - 1.5, gauge_c.y), Color(0.1, 0.1, 0.1), 1.0)
		draw_line(Vector2(gauge_c.x + 1.5, gauge_c.y), Vector2(gauge_c.x + 3.0, gauge_c.y), Color(0.1, 0.1, 0.1), 1.0)
		var needle_ang := sin(_anim_t * 5.0) * 0.5 - 0.4
		draw_line(gauge_c, gauge_c + Vector2(cos(needle_ang) * 4.2, sin(needle_ang) * 4.2), Color(0.85, 0.15, 0.15, 0.95), 1.4)
		draw_circle(gauge_c, 1.0, Color(0.1, 0.1, 0.1))

		# Luồng khí nén / hơi nước xì nhẹ bốc lên
		for si in range(3):
			var st := fmod(_anim_t * 3.5 + float(si) * 0.33, 1.0)
			var s_pos := Vector2(cx + (float(si) - 1.0) * 7.0, y0 - st * 22.0)
			draw_circle(s_pos, 1.5 + st * 2.5, Color(0.80, 0.95, 1.0, (1.0 - st) * 0.50))

func draw_ellipse_ring(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var segs := 16
	for i in range(segs):
		var ang := float(i) * TAU / float(segs)
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	pts.append(pts[0])
	draw_polyline(pts, col, 1.8, true)

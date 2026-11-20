@tool
extends "res://scenes/world/breakable_gate.gd"

# Cánh Cửa Thép Nứt Vỡ Cuối R01 (Reinforced Laboratory Blast Door with Fractures):
# - Vẽ hình ảnh cửa kim loại thật với khung viền thép đúc, chốt thủy lực, dải sơn vàng-đen cảnh báo,
#   khóa điện tử và các vết nứt rạn nẻ phát sáng do chấn động.
# - Khi Sam đấm [J]: rung lắc, chớp sáng, phát âm thanh kim loại va đập mạnh và văng tia lửa & mảnh vụn thép.
# - Khi phá hủy đủ 3 hit: Cửa nổ tung toang với hiệu ứng mảnh vỡ kim loại văng khắp nơi,
#   phát âm thanh "gate_open" cực kỳ ấn tượng và cho phép Sam qua R02.

var _debris: Array[Dictionary] = []
var _door_anim_time: float = 0.0

func _ready() -> void:
	super._ready()
	z_index = 3
	set_process(true)
	# Ẩn fill và border đơn giản của prefab gốc để vẽ cửa thật chi tiết
	if has_node("Visuals/Fill"):
		$Visuals/Fill.visible = false
	if has_node("Visuals/Border"):
		$Visuals/Border.visible = false
	if has_node("GateLabel"):
		$GateLabel.visible = not broken
		$GateLabel.position = Vector2(-160, -size.y * 0.5 - 28)
		$GateLabel.text = "CỬA PHÒNG THÍ NGHIỆM [NỨT VỠ: %d/3]" % hits_left

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get_meta("r01_exit_door_broken", false)):
		broken = true
		hide()
		for shape in find_children("*", "CollisionShape2D", true, false):
			shape.set_deferred("disabled", true)

	queue_redraw()

func receive_hit(_damage: int, _direction: Vector2, _point: Vector2) -> bool:
	if broken:
		return false
	
	hits_left = maxi(0, hits_left - 1)
	flash_timer = 0.20
	set_process(true)
	_update_gate_label()

	var gm := get_node_or_null("/root/GameManager")
	var cam := get_tree().get_first_node_in_group("camera_rig")

	# Sinh các tia lửa và mảnh kim loại nhỏ khi bị đấm trúng
	for i in range(12):
		var sp_pos := Vector2(randf_range(-size.x * 0.4, size.x * 0.4), randf_range(-size.y * 0.4, size.y * 0.4))
		var sp_vel := Vector2(randf_range(-180.0, 180.0), randf_range(-220.0, 60.0))
		var sp_sz := randf_range(3.0, 8.0)
		_debris.append({"pos": sp_pos, "vel": sp_vel, "rot": 0.0, "spin": randf_range(-12.0, 12.0), "size": sp_sz, "life": 0.7, "color": Color(0.98, 0.85, 0.32, 1.0)})

	if hits_left > 0:
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "boss_hit", 0.04)
			gm.call("play_sfx", "elevator_thud", 0.02)
		if cam != null and cam.has_method("trigger_impulse"):
			cam.call("trigger_impulse", 6.5, 0.18)
		return true

	# Phá hủy hoàn toàn cánh cửa
	broken = true
	load("res://scenes/vfx/event_vfx.gd").spawn(get_parent(),global_position,"door",size)
	if gm != null:
		gm.set_meta("r01_exit_door_broken", true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "gate_open", 0.02)
			gm.call("play_sfx", "secret_glass_shatter", 0.03)
			gm.call("play_sfx", "boss_explosion", 0.04)
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "💥 CỬA PHÒNG THÍ NGHIỆM ĐÃ BỊ PHÁ! LỐI RA PHÍA TRÁI ĐÃ MỞ!")

	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 14.0, 0.4)

	# Sinh nhiều mảnh kim loại lớn văng tung tóe
	for i in range(28):
		var sp_pos := Vector2(randf_range(-size.x * 0.5, size.x * 0.5), randf_range(-size.y * 0.5, size.y * 0.5))
		var sp_vel := Vector2(randf_range(-280.0, 280.0), randf_range(-320.0, 120.0))
		var sp_sz := randf_range(5.0, 16.0)
		var col := Color(0.35, 0.48, 0.60, 1.0) if i % 2 == 0 else Color(0.98, 0.82, 0.28, 1.0)
		_debris.append({"pos": sp_pos, "vel": sp_vel, "rot": 0.0, "spin": randf_range(-20.0, 20.0), "size": sp_sz, "life": 1.4, "color": col})

	for shape in find_children("*", "CollisionShape2D", true, false):
		shape.set_deferred("disabled", true)

	if has_node("GateLabel"):
		$GateLabel.visible = false

	return true

func _update_gate_label() -> void:
	if not has_node("GateLabel"):
		return
	$GateLabel.visible = not broken
	$GateLabel.text = "CỬA PHÒNG THÍ NGHIỆM [NỨT VỠ: %d/3]" % [hits_left]

func _process(dt: float) -> void:
	_door_anim_time += dt
	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - dt)

	# Cập nhật mảnh kim loại văng
	if _debris.size() > 0:
		var has_active := false
		for d in _debris:
			if d["life"] > 0.0:
				d["life"] -= dt
				d["vel"].y += 850.0 * dt
				d["pos"] += d["vel"] * dt
				d["rot"] += d["spin"] * dt
				has_active = true
		if not has_active and broken:
			_debris.clear()
			hide()
			set_process(false)

	queue_redraw()

func _draw() -> void:
	var half := size * 0.5
	var shake_x := sin(flash_timer * 80.0) * (4.5 if hits_left > 0 else 0.0)

	if not broken:
		# 1. Khung cửa đúc thép viền ngoài (Outer Heavy Steel Door Frame)
		var frame_r := Rect2(-half.x - 7.0 + shake_x, -half.y - 6.0, size.x + 14.0, size.y + 12.0)
		draw_rect(frame_r, Color(0.07, 0.10, 0.16, 0.98), true)
		draw_rect(frame_r, Color(0.24, 0.44, 0.62, 0.95), false, 2.5)

		# 2. Cánh cửa chính bằng thép hợp kim dày (Main Armored Plate)
		var body_r := Rect2(-half.x + shake_x, -half.y, size.x, size.y)
		var door_color := Color(0.18, 0.25, 0.36, 1.0)
		if flash_timer > 0.04:
			door_color = Color(0.85, 0.92, 1.0, 1.0) # Chớp sáng khi bị đấm trúng
		draw_rect(body_r, door_color, true)

		# 3. Các tấm giáp phụ trên & dưới (Beveled Armor Segments)
		var seg_h := size.y * 0.28
		# Segment trên
		draw_rect(Rect2(-half.x + 3.0 + shake_x, -half.y + 3.0, size.x - 6.0, seg_h), Color(0.13, 0.18, 0.26, 0.95), true)
		draw_rect(Rect2(-half.x + 3.0 + shake_x, -half.y + 3.0, size.x - 6.0, seg_h), Color(0.32, 0.55, 0.75, 0.85), false, 1.5)
		# Segment dưới
		draw_rect(Rect2(-half.x + 3.0 + shake_x, half.y - seg_h - 3.0, size.x - 6.0, seg_h), Color(0.13, 0.18, 0.26, 0.95), true)
		draw_rect(Rect2(-half.x + 3.0 + shake_x, half.y - seg_h - 3.0, size.x - 6.0, seg_h), Color(0.32, 0.55, 0.75, 0.85), false, 1.5)

		# 4. Chốt khóa thủy lực 2 bên hông cắm vào tường
		draw_rect(Rect2(-half.x - 6.0 + shake_x, -16.0, 6.0, 32.0), Color(0.25, 0.35, 0.45, 1.0), true)
		draw_rect(Rect2(half.x + shake_x, -16.0, 6.0, 32.0), Color(0.25, 0.35, 0.45, 1.0), true)

		# 5. Dải sơn vàng - đen cảnh báo nguy hiểm ở thanh ngang giữa (Hazard Warning Stripes)
		var mid_y := -14.0
		var mid_h := 28.0
		var hazard_r := Rect2(-half.x + 2.0 + shake_x, mid_y, size.x - 4.0, mid_h)
		draw_rect(hazard_r, Color(0.10, 0.12, 0.16, 0.98), true)
		draw_rect(hazard_r, Color(0.95, 0.78, 0.18, 0.9), false, 1.5)

		var sx: float = -half.x + 4.0 + shake_x
		while sx < half.x - 4.0:
			draw_line(Vector2(sx, mid_y + 2.0), Vector2(sx + 8.0, mid_y + mid_h - 2.0), Color(0.95, 0.78, 0.18, 0.95), 2.2)
			sx += 12.0

		# 6. Các đinh ốc tán kim loại (Heavy Hex Rivets) ở các góc
		var rivet_col := Color(0.45, 0.65, 0.85, 0.95)
		draw_circle(Vector2(-half.x + 6.0 + shake_x, -half.y + 8.0), 2.2, rivet_col)
		draw_circle(Vector2(half.x - 6.0 + shake_x, -half.y + 8.0), 2.2, rivet_col)
		draw_circle(Vector2(-half.x + 6.0 + shake_x, half.y - 8.0), 2.2, rivet_col)
		draw_circle(Vector2(half.x - 6.0 + shake_x, half.y - 8.0), 2.2, rivet_col)

		# 7. Đèn khóa điện tử trung tâm (Electronic Keypad / Lock Pin)
		var lock_led_col := Color(1.0, 0.28, 0.25, 0.95) if hits_left > 1 else Color(1.0, 0.65, 0.20, 0.95)
		draw_circle(Vector2(shake_x, 0.0), 4.5, lock_led_col)
		draw_circle(Vector2(shake_x, 0.0), 2.0, Color.WHITE)

		# 8. Các vết nứt nẻ phát sáng do chấn động (Fracture Glow Cracks)
		var crack_col := Color(0.35, 0.95, 1.0, 0.85) if hits_left == 3 else (Color(0.95, 0.65, 0.25, 0.95) if hits_left == 2 else Color(1.0, 0.30, 0.32, 1.0))
		var w: float = 2.0 if hits_left == 3 else (2.8 if hits_left == 2 else 3.6)
		# Vết nứt chính từ khóa tâm lan ra
		draw_polyline(PackedVector2Array([
			Vector2(shake_x, 0.0),
			Vector2(-half.x * 0.4 + shake_x, -half.y * 0.3),
			Vector2(-half.x * 0.8 + shake_x, -half.y * 0.5),
			Vector2(-half.x + 2.0 + shake_x, -half.y * 0.65)
		]), crack_col, w)

		if hits_left <= 2:
			draw_polyline(PackedVector2Array([
				Vector2(shake_x, 0.0),
				Vector2(half.x * 0.5 + shake_x, half.y * 0.35),
				Vector2(half.x * 0.8 + shake_x, half.y * 0.6),
				Vector2(half.x - 2.0 + shake_x, half.y * 0.8)
			]), crack_col, w)

		if hits_left <= 1:
			draw_polyline(PackedVector2Array([
				Vector2(-half.x * 0.4 + shake_x, -half.y * 0.3),
				Vector2(half.x * 0.2 + shake_x, -half.y * 0.7),
				Vector2(-half.x * 0.1 + shake_x, -half.y + 4.0)
			]), crack_col, w)
			draw_polyline(PackedVector2Array([
				Vector2(shake_x, 0.0),
				Vector2(-half.x * 0.6 + shake_x, half.y * 0.4),
				Vector2(-half.x * 0.3 + shake_x, half.y - 4.0)
			]), crack_col, w)

	# 9. Vẽ các mảnh kim loại vụn văng tung tóe khi cửa bị đấm / vỡ
	for d in _debris:
		if d["life"] > 0.0:
			var pos: Vector2 = d["pos"]
			var sz: float = d["size"]
			var r: float = d["rot"]
			var col: Color = d["color"]
			col.a = clampf(d["life"] * 1.5, 0.0, 1.0)
			var p1 := pos + Vector2(-sz, -sz).rotated(r)
			var p2 := pos + Vector2(sz, -sz * 0.6).rotated(r)
			var p3 := pos + Vector2(0.0, sz).rotated(r)
			draw_colored_polygon(PackedVector2Array([p1, p2, p3]), col)
			draw_polyline(PackedVector2Array([p1, p2, p3, p1]), Color(1.0, 1.0, 1.0, col.a * 0.8), 1.2)

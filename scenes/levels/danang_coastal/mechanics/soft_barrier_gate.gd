@tool
extends StaticBody2D
class_name SoftBarrierGate

signal broken

@export var gate_height: float = 180.0:
	set(value):
		gate_height = maxf(value, 64.0)
		_refresh_geometry()

@export var gate_width: float = 28.0:
	set(value):
		gate_width = maxf(value, 16.0)
		_refresh_geometry()
@export var set_meta_on_break: String = ""
@export var custom_break_notice: String = ""
@export var require_ultimate: bool = false
@export var require_sbeam_wave: bool = false

var is_broken := false
var _shake_timer := 0.0
var _spark_flash := 0.0
var _time := 0.0
var _ult_recharge_timer := 0.0

@onready var col_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox

func _ready() -> void:
	add_to_group("soft_barriers")
	_refresh_geometry()
	if Engine.is_editor_hint():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm and not set_meta_on_break.is_empty() and bool(gm.get_meta(set_meta_on_break, false)):
		queue_free()
		return
	if hurtbox:
		hurtbox.add_to_group("hurtboxes")

func _refresh_geometry() -> void:
	if col_shape and col_shape.shape is RectangleShape2D:
		(col_shape.shape as RectangleShape2D).size = Vector2(gate_width, gate_height)
		col_shape.position = Vector2(0, -gate_height * 0.5)
	if hurtbox:
		var hcol := hurtbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if hcol and hcol.shape is RectangleShape2D:
			(hcol.shape as RectangleShape2D).size = Vector2(gate_width + 18.0, gate_height + 4.0)
			hcol.position = Vector2(0, -gate_height * 0.5)
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		queue_redraw()
	if _spark_flash > 0.0:
		_spark_flash = maxf(0.0, _spark_flash - delta * 4.0)
		queue_redraw()
	if not Engine.is_editor_hint() and (require_ultimate or require_sbeam_wave) and not is_broken:
		var gm := get_node_or_null("/root/GameManager")
		if gm and bool(gm.get_meta("has_s_beam", false)) and bool(gm.get("has_ultimate_core")):
			if float(gm.get("ultimate_charge")) < 100.0:
				_ult_recharge_timer += delta
				if _ult_recharge_timer >= 1.6:
					_ult_recharge_timer = 0.0
					gm.call("fill_ultimate_full")
					gm.notice.emit("⚡ Năng lượng Ultimate đã tự sạc đầy! Chém COMBO 3 ĐÒN (J-J-J) phóng Vòng Cung Xanh phá Cổng Sắt!")
			else:
				_ult_recharge_timer = 0.0

func receive_sbeam_wave(_dmg: int, _dir: Vector2, _hit_pos: Vector2) -> bool:
	if is_broken:
		return false
	var gm := get_node_or_null("/root/GameManager")
	var has_s_beam := gm != null and bool(gm.get_meta("has_s_beam", false))
	if not has_s_beam:
		return false
	break_barrier()
	return true

func receive_slash(dmg: int, _dir: Vector2, _hit_pos: Vector2) -> bool:
	if is_broken:
		return false

	var gm := get_node_or_null("/root/GameManager")
	var has_s_beam := gm != null and bool(gm.get_meta("has_s_beam", false))
	var ult_full := gm != null and (float(gm.get("ultimate_charge")) >= 100.0 or bool(gm.get("god_mode_enabled")))
	var is_supernova := dmg >= 40
	var is_third_slash := false

	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		var combat = players[0].get("combat")
		if combat != null and "current_state_name" in combat:
			if str(combat.current_state_name) == "ATTACK3" and has_s_beam:
				is_third_slash = true

	var is_sbeam_wave := has_s_beam and dmg >= 20 and not is_supernova
	var can_break := false
	if require_sbeam_wave:
		# Cửa thử nghiệm trước Trạm Lưu R07: bắt buộc chém Combo 3 (J-J-J) khi Ultimate đầy để phóng Vòng Cung Xanh phá!
		can_break = (is_third_slash or is_sbeam_wave) and ult_full
	elif is_supernova:
		can_break = true
	elif require_ultimate:
		can_break = (is_third_slash or is_sbeam_wave) and ult_full
	else:
		can_break = is_third_slash or (has_s_beam and dmg >= 16)

	if can_break:
		break_barrier()
		return true

	# Phản hồi rung lắc & tóe tia lửa thép khi chưa dùng đúng Combo 3 + Vòng Cung S-Beam
	_shake_timer = 0.22
	_spark_flash = 1.0
	if gm:
		if not has_s_beam:
			gm.notice.emit("🛡️ Cổng Lưới Thép Quá Chắc! Hãy mở Rương Viện Nghiên Cứu lấy Gươm S-Beam trước!")
		elif require_sbeam_wave:
			if is_supernova:
				gm.notice.emit("🛡️ Cần chém COMBO 3 ĐÒN (J-J-J) khi Ultimate đầy để phóng VÒNG CUNG XANH phá cửa này!")
			elif not ult_full:
				gm.notice.emit("🛡️ Cần thanh Ultimate ĐẦY để Combo 3 (J-J-J) phóng Vòng Cung Xanh! (Đang tự sạc lại...)")
			else:
				gm.notice.emit("🛡️ Cổng Lưới Thép Kiên Cố! Hãy chém liên tiếp 3 ĐÒN (J-J-J) để phóng Vòng Cung Xanh S-Beam phá cửa!")
		elif require_ultimate and not ult_full and not is_supernova:
			gm.notice.emit("🛡️ Cần Năng Lượng Ultimate đầy! Chờ sạc lại rồi tung Đòn 3 Tia S-Beam (J-J-J)!")
		else:
			gm.notice.emit("🛡️ Cổng Lưới Thép Kiên Cố! Hãy chém đủ COMBO 3 ĐÒN (J-J-J) để cắt đứt!")
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "parry_clink", 0.08)
	queue_redraw()
	return true

func break_barrier() -> void:
	if is_broken:
		return
	is_broken = true
	broken.emit()
	if col_shape:
		col_shape.set_deferred("disabled", true)
	if hurtbox:
		hurtbox.set_deferred("monitorable", false)
		hurtbox.set_deferred("monitoring", false)

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		if not set_meta_on_break.is_empty():
			gm.set_meta(set_meta_on_break, true)
		var msg := custom_break_notice if not custom_break_notice.is_empty() else "⚡ ĐÒN 3 CẮT ĐỨT CỔNG LƯỚI THÉP! Lối đi đã mở!"
		gm.notice.emit(msg)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "secret_glass_shatter", 0.08)

	var tw = create_tween()
	tw.tween_property(self, "modulate", Color(1.8, 2.2, 2.5, 1.0), 0.08)
	tw.tween_property(self, "scale", Vector2(1.25, 0.92), 0.14)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.22)
	tw.tween_callback(queue_free)

func _draw() -> void:
	if is_broken:
		return
	var shake_x := sin(_time * 85.0) * 3.5 if _shake_timer > 0.0 else 0.0
	var hw := gate_width * 0.5
	var gh := gate_height

	# Nền lưới thép tối bán trong suốt
	draw_rect(Rect2(-hw + shake_x, -gh, gate_width, gh), Color(0.08, 0.11, 0.16, 0.72), true)

	# Mạng lưới thép B40 đan chéo dày dặn (2 lớp sợi thép xám bạc)
	var step := 14.0
	for y in range(int(-gh + 14), -8, int(step)):
		draw_line(Vector2(-hw + 3 + shake_x, y), Vector2(hw - 3 + shake_x, y + step), Color(0.55, 0.68, 0.78, 0.85), 2.2)
		draw_line(Vector2(hw - 3 + shake_x, y), Vector2(-hw + 3 + shake_x, y + step), Color(0.45, 0.58, 0.70, 0.85), 2.2)
	# Sợi thép dọc chịu lực
	draw_line(Vector2(-4 + shake_x, -gh + 10), Vector2(-4 + shake_x, -8), Color(0.35, 0.44, 0.55, 0.75), 1.8)
	draw_line(Vector2(4 + shake_x, -gh + 10), Vector2(4 + shake_x, -8), Color(0.35, 0.44, 0.55, 0.75), 1.8)

	# Hai cột thép chữ I bên hông + thanh khóa ngang + bu-lông
	var steel_col := Color(0.24, 0.29, 0.36, 1.0)
	var rim_col := Color(0.65, 0.75, 0.86, 1.0)
	draw_rect(Rect2(-hw - 4 + shake_x, -gh, 7, gh), steel_col, true)
	draw_rect(Rect2(hw - 3 + shake_x, -gh, 7, gh), steel_col, true)
	draw_rect(Rect2(-hw - 4 + shake_x, -gh, 7, gh), rim_col, false, 1.2)
	draw_rect(Rect2(hw - 3 + shake_x, -gh, 7, gh), rim_col, false, 1.2)

	# Dầm kẹp khóa đỉnh, giữa, đáy với đinh tán vàng đồng
	for by in [-gh + 6, -gh * 0.5, -10.0]:
		draw_rect(Rect2(-hw - 6 + shake_x, by - 5, gate_width + 12, 10), Color(0.18, 0.22, 0.28), true)
		draw_rect(Rect2(-hw - 6 + shake_x, by - 5, gate_width + 12, 10), Color(0.85, 0.65, 0.2, 0.9), false, 1.4)
		draw_circle(Vector2(-hw + shake_x, by), 2.2, Color(0.95, 0.8, 0.3))
		draw_circle(Vector2(hw + shake_x, by), 2.2, Color(0.95, 0.8, 0.3))

	# Đèn cảnh báo chớp đỏ trên đỉnh cổng
	var blink := 0.55 + 0.45 * sin(_time * 6.0)
	draw_circle(Vector2(shake_x, -gh - 6), 5.0, Color(1.0, 0.28, 0.18, blink))
	draw_circle(Vector2(shake_x, -gh - 6), 11.0, Color(1.0, 0.25, 0.15, blink * 0.28))

	# Hiệu ứng tóe tia lửa điện khi vừa bị chém nhầm đòn
	if _spark_flash > 0.0:
		var sp_col := Color(1.0, 0.85, 0.3, _spark_flash)
		for i in range(6):
			var ang := float(i) * 1.05 - 2.6
			draw_line(Vector2(0, -gh * 0.45), Vector2(cos(ang) * 28.0, -gh * 0.45 + sin(ang) * 24.0), sp_col, 2.5)

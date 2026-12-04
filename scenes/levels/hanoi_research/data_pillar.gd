@tool
extends Area2D

## Lu Hồi Máu Lớn (Giant Sci-Fi Healing Vat)
const STAND_STILL_REQUIRED: float = 3.0
const HEAL_COOLDOWN_DURATION: float = 30.0
const SAM_HEAL_VFX = preload("res://systems/progression/sam_heal_vfx.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export var cooldown_duration: float = 30.0
@export var stand_still_duration: float = 3.0

var _cooldown_left: float = 0.0
var _stand_still_time: float = 0.0
var _last_charge_tick: int = 0
var _player_inside: Node2D = null
var _pulse_time: float = 0.0
var _redraw_accum: float = 0.0
var _label_node: Label = null
var _last_label_text: String = ""

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false

	# Ẩn các node khung hình khối cũ
	for child_name in ["OuterFrame", "InnerCore", "BorderLine"]:
		var n := get_node_or_null(child_name) as CanvasItem
		if n != null:
			n.visible = false

	_refresh_label()
	queue_redraw()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(dt: float) -> void:
	_pulse_time += dt
	if Engine.is_editor_hint():
		_redraw_accum += dt
		if _redraw_accum >= 0.066:
			_redraw_accum = 0.0
			queue_redraw()
		return

	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - dt)
		_stand_still_time = 0.0
		_refresh_label()
		_redraw_accum += dt
		if _redraw_accum >= 0.066:
			_redraw_accum = 0.0
			queue_redraw()
		return

	var charging := is_instance_valid(_player_inside)
	if charging:
		var vel := Vector2.ZERO
		if "velocity" in _player_inside:
			vel = _player_inside.get("velocity") as Vector2
		var is_standing_still: bool = absf(vel.x) < 14.0 and absf(vel.y) < 14.0
		if is_standing_still:
			_stand_still_time = minf(stand_still_duration, _stand_still_time + dt)
			var cur_tick: int = int(floor(_stand_still_time * 2.0))
			if cur_tick > _last_charge_tick:
				_last_charge_tick = cur_tick
				var gm := get_node_or_null("/root/GameManager")
				if gm != null and gm.has_method("play_sfx"):
					gm.call("play_sfx", "pillar_charging", 0.04 * float(cur_tick))
			if _stand_still_time >= stand_still_duration - 0.001:
				_last_charge_tick = 0
				_trigger_full_heal(_player_inside)
		else:
			_stand_still_time = maxf(0.0, _stand_still_time - dt * 2.0)
			_last_charge_tick = int(floor(_stand_still_time * 2.0))
	else:
		_stand_still_time = 0.0
		_last_charge_tick = 0

	_refresh_label()
	_redraw_accum += dt
	var step := 0.033 if charging else 0.066
	if _redraw_accum >= step:
		_redraw_accum = 0.0
		queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_player_inside = body
	_stand_still_time = 0.0
	var gm := get_node_or_null("/root/GameManager")
	if _cooldown_left > 0.0:
		if gm != null and gm.has_signal("notice"):
			gm.emit_signal("notice", "Lu Hồi Máu đang nạp lại (%ds)!" % int(ceil(_cooldown_left)))
	else:
		if gm != null and gm.has_signal("notice"):
			gm.emit_signal("notice", "Bước vào Lu Hồi Máu · Đứng yên 3s để hồi đầy máu & khí!")
	_refresh_label()

func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside:
		_player_inside = null
		_stand_still_time = 0.0
		_refresh_label()

func _trigger_full_heal(player: Node2D) -> void:
	_stand_still_time = 0.0
	_cooldown_left = cooldown_duration
	if player.has_method("heal"):
		player.call("heal", 999)

	var vfx := Node2D.new()
	vfx.set_script(SAM_HEAL_VFX)
	var parent_node := player.get_parent() if is_instance_valid(player.get_parent()) else get_tree().current_scene
	if is_instance_valid(parent_node):
		parent_node.add_child(vfx)
		vfx.call("start_heal_vfx", player, 5)

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if gm.has_method("add_qi"):
			gm.call("add_qi", 5.0)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "heal_complete", 0.02)
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "💚 LU HỒI MÁU: ĐÃ HỒI ĐẦY 100% MÁU & KHÍ!")
	_refresh_label()
	queue_redraw()

func _refresh_label() -> void:
	if not is_instance_valid(_label_node):
		_label_node = get_node_or_null("TitleLabel") as Label
		if _label_node == null:
			_label_node = get_node_or_null("Label") as Label
		if _label_node == null:
			return
		_label_node.position = Vector2(-95.0, -165.0)
		_label_node.size = Vector2(190.0, 32.0)
		_label_node.add_theme_font_size_override("font_size", 12)

	var next_text: String
	var next_col: Color
	if _cooldown_left > 0.0:
		next_text = "Lu Hồi Máu (Nạp: %ds)" % int(ceil(_cooldown_left))
		next_col = Color(1.0, 0.72, 0.35, 0.95)
	elif is_instance_valid(_player_inside):
		next_text = "Đang hồi phục: %.1fs / %.0fs" % [_stand_still_time, stand_still_duration]
		next_col = Color(0.4, 1.0, 0.75, 1.0)
	else:
		next_text = "Lu Hồi Máu (Đứng yên 3s)"
		next_col = Color(0.45, 0.95, 0.88, 0.95)
	if next_text != _last_label_text:
		_last_label_text = next_text
		_label_node.text = next_text
		_label_node.modulate = next_col

func _draw() -> void:
	var pulse: float = 0.70 + 0.30 * sin(_pulse_time * 3.8)
	var ready_col := Color(0.25, 0.95, 0.78, 0.95)
	var cd_col := Color(0.95, 0.58, 0.22, 0.85)
	var charging_col := Color(0.45, 1.0, 0.85, 1.0)
	var active_col := cd_col if _cooldown_left > 0.0 else (charging_col if is_instance_valid(_player_inside) else ready_col)

	# 1. Đế Lu bằng đồng/kim loại nặng (Heavy Metal Lu Base, y = 110..135)
	var base_pts := PackedVector2Array([
		Vector2(-80.0, 110.0),
		Vector2(80.0, 110.0),
		Vector2(95.0, 135.0),
		Vector2(-95.0, 135.0)
	])
	draw_colored_polygon(base_pts, Color(0.12, 0.16, 0.24, 0.98))
	draw_polyline(base_pts, active_col, 2.5)

	# 2. Thân Lu Thủy Tinh Khổng Lồ (Curved Giant Jar Silhouette, y = -120..110)
	# Vẽ các điểm tạo dáng phình đặc trưng của cái Lu (Cổ thắt, thân phình tròn, đáy nở)
	var left_rim := PackedVector2Array()
	var right_rim := PackedVector2Array()
	var steps := 16
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var py := lerpf(-120.0, 110.0, t)
		# Đường cong phình lu: hẹp ở cổ (-120), phình to ở giữa (t=0.5), bo dần xuống đáy
		var hw := 52.0 + sin(t * PI) * 38.0
		left_rim.append(Vector2(-hw, py))
		right_rim.insert(0, Vector2(hw, py))

	var lu_poly := PackedVector2Array()
	lu_poly.append_array(left_rim)
	lu_poly.append_array(right_rim)

	# Màu dung dịch dưỡng chất nano bên trong Lu
	var fluid_col := Color(0.06, 0.32, 0.28, 0.38)
	if is_instance_valid(_player_inside):
		fluid_col = Color(0.14, 0.52, 0.42, 0.55 + 0.15 * pulse)
	elif _cooldown_left > 0.0:
		fluid_col = Color(0.28, 0.18, 0.08, 0.32)

	draw_colored_polygon(lu_poly, fluid_col)
	draw_polyline(lu_poly, active_col, 3.0)

	# 3. Hào quang sinh học nano + các hạt ánh sáng chữa lành nổi lên bên trong Lu (thay bong bóng draw_circle cũ)
	var vat_glow_col := Color(0.28, 0.98, 0.76) if _cooldown_left <= 0.0 else Color(1.0, 0.62, 0.24)
	VFX_ART.draw_soft_light(self, Vector2(0.0, 0.0), Vector2(178.0, 240.0) * (0.92 + 0.08 * pulse), vat_glow_col, 0.34 if is_instance_valid(_player_inside) else 0.22)
	VFX_ART.draw_optical_flare(self, Vector2(0.0, 108.0), Vector2(180.0, 32.0), 0.0, vat_glow_col.lightened(0.25), 0.45 * pulse)
	var mote_count := 9
	for b in range(mote_count):
		var by := fposmod(float(b) * 28.0 - _pulse_time * 42.0, 200.0) - 100.0
		var norm_y := (by + 100.0) / 200.0
		var max_bx := 36.0 + sin(norm_y * PI) * 28.0
		var bx := sin(_pulse_time * 2.0 + float(b) * 1.7) * (max_bx * 0.72)
		var m_a := sin(norm_y * PI) * (0.85 if _cooldown_left <= 0.0 else 0.45)
		VFX_ART.draw_optical_flare(self, Vector2(bx, by), Vector2(14.0, 10.0), 0.0, vat_glow_col.lightened(0.35), m_a)

	# 4. Các đai nẹp kim loại bo quanh Lu (Reinforcing Metallic Hoops)
	var hoops: Array[float] = [-60.0, 5.0, 75.0]
	for hoop_y in hoops:
		var t: float = (hoop_y - (-120.0)) / 230.0
		var hw: float = 52.0 + sin(t * PI) * 38.0
		draw_line(Vector2(-hw, hoop_y), Vector2(hw, hoop_y), Color(0.18, 0.28, 0.36, 0.95), 4.5)
		draw_line(Vector2(-hw, hoop_y), Vector2(hw, hoop_y), active_col, 1.5)

	# 5. Vệt ánh sáng phản chiếu trên mặt kính Lu (Glass Sheen / Highlight)
	var sheen_pts := PackedVector2Array()
	for i in range(8):
		var t_val: float = float(i) / 7.0
		var py: float = lerpf(-90.0, 80.0, t_val)
		var hw: float = 52.0 + sin(((py - (-120.0)) / 230.0) * PI) * 38.0
		sheen_pts.append(Vector2(-hw + 8.0, py))
	draw_polyline(sheen_pts, Color(1.0, 1.0, 1.0, 0.32), 2.0)

	# 6. Nắp Vòm Áp Suất đỉnh Lu (Dome Lid & Pressure Cap, y = -142..-120)
	var lid_pts := PackedVector2Array([
		Vector2(-58.0, -120.0),
		Vector2(-35.0, -142.0),
		Vector2(35.0, -142.0),
		Vector2(58.0, -120.0)
	])
	draw_colored_polygon(lid_pts, Color(0.14, 0.20, 0.28, 0.98))
	draw_polyline(lid_pts, active_col, 2.5)

	# Đồng hồ đo năng lượng & vòng cộng hưởng hồi phục ở tâm Lu
	var meter_center := Vector2(0.0, 8.0)
	if _cooldown_left > 0.0:
		var cd_ratio := clampf(1.0 - (_cooldown_left / maxf(1.0, cooldown_duration)), 0.0, 1.0)
		draw_arc(meter_center, 38.0, -PI * 0.5, -PI * 0.5 + TAU * cd_ratio, 36, cd_col, 4.0, true)
	elif _stand_still_time > 0.02:
		var ratio := clampf(_stand_still_time / maxf(0.1, stand_still_duration), 0.0, 1.0)
		VFX_ART.draw_emp_ring(self, meter_center, lerpf(56.0, 26.0, ratio), _pulse_time * 3.5, Color(0.38, 1.0, 0.78), 0.55 + ratio * 0.40)
		VFX_ART.draw_parry_star(self, meter_center, lerpf(32.0, 74.0, ratio), _pulse_time * 2.0, Color(0.88, 1.0, 0.82), 0.45 + ratio * 0.48)
		draw_arc(meter_center, 44.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, Color(0.4, 1.0, 0.8, 0.98), 4.5, true)
		draw_circle(meter_center, 28.0 * ratio, Color(0.35, 1.0, 0.75, 0.35))
	else:
		draw_arc(meter_center, 34.0, 0.0, TAU, 32, Color(ready_col.r, ready_col.g, ready_col.b, 0.35 * pulse), 2.0, true)

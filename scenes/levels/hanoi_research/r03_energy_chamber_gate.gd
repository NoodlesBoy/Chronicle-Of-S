@tool
extends "res://scenes/world/breakable_gate.gd"

## Cổng Năng Lượng Buồng Nghiên Cứu (R03 Plasma Energy Chamber Gate)
## Thiết kế ấn tượng: màng plasma phát sáng liên tục, hồ quang điện giật lóe sáng kích thích người chơi chém phá [J]

var _anim_time: float = 0.0
var _spark_lines: Array[PackedVector2Array] = []
var _spark_regen_timer: float = 0.0

func _ready() -> void:
	super._ready()
	set_process(true)
	if not Engine.is_editor_hint():
		if has_node("Visuals/Fill"):
			$Visuals/Fill.color = Color(0, 0, 0, 0)
		if has_node("Visuals/Border"):
			$Visuals/Border.visible = false

func _process(dt: float) -> void:
	super._process(dt)
	_anim_time += dt
	_spark_regen_timer -= dt
	if _spark_regen_timer <= 0.0:
		_spark_regen_timer = randf_range(0.06, 0.14)
		_regenerate_sparks()
	queue_redraw()

func _regenerate_sparks() -> void:
	_spark_lines.clear()
	var half := size * 0.5
	var num_arcs := randi_range(2, 4)
	for _i in range(num_arcs):
		var y_start := randf_range(-half.y + 12.0, half.y - 12.0)
		var y_end := y_start + randf_range(-25.0, 25.0)
		var pts := PackedVector2Array()
		pts.append(Vector2(-half.x + 4.0, y_start))
		var mid_x := randf_range(-half.x * 0.3, half.x * 0.3)
		var mid_y := (y_start + y_end) * 0.5 + randf_range(-14.0, 14.0)
		pts.append(Vector2(mid_x, mid_y))
		pts.append(Vector2(half.x - 4.0, y_end))
		_spark_lines.append(pts)

func _draw() -> void:
	if broken:
		return

	var half := size * 0.5
	var pulse: float = 0.65 + 0.35 * sin(_anim_time * 5.0)
	var fast_flash: float = 0.5 + 0.5 * sin(_anim_time * 16.0)
	var cyan := Color(0.25, 0.95, 1.0, 0.95)
	var plasma := Color(0.35, 1.0, 0.75, 0.95)
	var glow_col := Color(0.2, 0.9, 1.0, 0.25 + 0.15 * fast_flash)

	# 1. Khung thép cơ khí chịu tải (Left & Right Reinforced Frame)
	var frame_w: float = 7.0
	draw_rect(Rect2(-half.x, -half.y, frame_w, size.y), Color(0.10, 0.16, 0.24, 0.98), true)
	draw_rect(Rect2(-half.x, -half.y, frame_w, size.y), cyan, false, 1.5)
	draw_rect(Rect2(half.x - frame_w, -half.y, frame_w, size.y), Color(0.10, 0.16, 0.24, 0.98), true)
	draw_rect(Rect2(half.x - frame_w, -half.y, frame_w, size.y), cyan, false, 1.5)

	# 2. Hai cực phát năng lượng Đỉnh và Chân (Top & Bottom High-Voltage Electrodes)
	var term_h: float = 14.0
	draw_rect(Rect2(-half.x - 2.0, -half.y, size.x + 4.0, term_h), Color(0.08, 0.12, 0.18, 0.98), true)
	draw_rect(Rect2(-half.x - 2.0, -half.y, size.x + 4.0, term_h), plasma, false, 1.8)
	draw_rect(Rect2(-half.x - 2.0, half.y - term_h, size.x + 4.0, term_h), Color(0.08, 0.12, 0.18, 0.98), true)
	draw_rect(Rect2(-half.x - 2.0, half.y - term_h, size.x + 4.0, term_h), plasma, false, 1.8)

	# Đèn cực phát lóe sáng
	draw_circle(Vector2(0.0, -half.y + term_h * 0.5), 5.0, Color(0.35, 1.0, 0.85, 0.85 + 0.15 * pulse))
	draw_circle(Vector2(0.0, half.y - term_h * 0.5), 5.0, Color(0.35, 1.0, 0.85, 0.85 + 0.15 * pulse))

	# 3. Màng Plasma năng lượng bảo vệ xuyên suốt thân cửa (Glowing Plasma Shield)
	var shield_rect := Rect2(-half.x + frame_w, -half.y + term_h, size.x - frame_w * 2.0, size.y - term_h * 2.0)
	draw_rect(shield_rect, glow_col, true)

	# Lưới vi sóng quét dọc (Scanning Laser Lines)
	var step_y: float = 18.0
	var scroll_y: float = fmod(_anim_time * 60.0, step_y)
	var y_pos: float = shield_rect.position.y + scroll_y
	while y_pos < shield_rect.end.y:
		var line_a := 0.25 + 0.35 * sin(y_pos * 0.05 + _anim_time * 6.0)
		draw_line(
			Vector2(shield_rect.position.x, y_pos),
			Vector2(shield_rect.end.x, y_pos),
			Color(0.35, 0.98, 1.0, line_a),
			1.2
		)
		y_pos += step_y

	# Lõi tia hồ quang điện giật (Electrical Lightning Sparks)
	for spark in _spark_lines:
		draw_polyline(spark, Color(0.9, 1.0, 1.0, 0.95), 1.8)
		draw_polyline(spark, Color(0.25, 0.95, 1.0, 0.45), 3.5)

	# 4. Hiệu ứng rạn nứt khi đã bị chém trúng (Fracture Cracks per hit)
	if hits_left < hits_required:
		var dmg_count := hits_required - hits_left
		var crack_col := Color(1.0, 0.4, 0.3, 0.85) if dmg_count >= 2 else Color(1.0, 0.85, 0.25, 0.85)
		for c in range(dmg_count * 2):
			var cy := -half.y + 40.0 + float(c) * 45.0
			draw_line(Vector2(-half.x + 4.0, cy), Vector2(0.0, cy + 12.0), crack_col, 2.0)
			draw_line(Vector2(0.0, cy + 12.0), Vector2(half.x - 4.0, cy - 6.0), crack_col, 2.0)

	# 5. Viền phát sáng toàn cổng
	draw_rect(Rect2(-half.x, -half.y, size.x, size.y), Color(0.35, 0.98, 1.0, 0.80 * pulse), false, 1.5)

func receive_hit(damage: int, direction: Vector2, point: Vector2) -> bool:
	var ok := super.receive_hit(damage, direction, point)
	if ok:
		if broken: load("res://scenes/vfx/event_vfx.gd").spawn(get_parent(),global_position,"door",size)
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			if broken:
				gm.call("play_sfx", "parry_crit", 0.05)
				gm.call("play_sfx", "boss_phase_start", 0.05)
			else:
				gm.call("play_sfx", "strike_flesh", 0.05)
				gm.call("play_sfx", "laser_fire", 0.03)
	return ok

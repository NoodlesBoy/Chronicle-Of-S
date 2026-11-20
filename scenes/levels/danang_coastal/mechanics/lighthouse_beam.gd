@tool
extends Node2D
class_name LighthouseBeam

## Hải đăng ở nền giữa Room 8: chùm sáng xoay quét qua vùng đường đá.
## Sau khi dọn xong phục kích 3 đợt ở Room 8, chùm sáng quay chiếu thẳng vào Sam & Neo,
## vang lên 1 tiếng còi hú rền vang và mở hộp thoại Neo & Sam.

const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const TEX_NEO: Texture2D = preload("res://assets/characters/boss_neo/boss_neo.png")

enum BeamState { SWEEPING, INTENSE_LOCK, SOFT_TRACKING }
var _beam_state: BeamState = BeamState.SWEEPING

var _angle := -0.45
var _locked_on := false
var _time := 0.0
var _redraw_accum := 0.0
var _dialogue_shown := false
var _beam_overlay: _BeamOverlay = null
var _lighthouse_tex: Texture2D = null

const TEX_LIGHTHOUSE: Texture2D = preload("res://assets/backgrounds/danang/lighthouse_tower.png")

func _get_lighthouse_texture() -> Texture2D:
	if _lighthouse_tex != null:
		return _lighthouse_tex
	_lighthouse_tex = TEX_LIGHTHOUSE
	return _lighthouse_tex

func _ready() -> void:
	add_to_group("lighthouse_beam")
	var gm := get_node_or_null("/root/GameManager")
	if gm and bool(gm.get_meta("r08_lighthouse_watched", false)):
		_beam_state = BeamState.SOFT_TRACKING
		_dialogue_shown = true
	_beam_overlay = _BeamOverlay.new()
	_beam_overlay.owner_lighthouse = self
	_beam_overlay.z_as_relative = false
	_beam_overlay.z_index = 24 # Lớp tiền cảnh rọi thẳng đè lên sàn đá và Sam & Neo
	add_child(_beam_overlay)

func _get_heroes_midpoint() -> Vector2:
	var players := get_tree().get_nodes_in_group("player")
	var neos := get_tree().get_nodes_in_group("neo_companion")
	if players.size() > 0 and neos.size() > 0:
		var p_pos := (players[0] as Node2D).global_position
		var n_pos := (neos[0] as Node2D).global_position
		if p_pos.distance_to(n_pos) <= 420.0:
			return (p_pos + n_pos) * 0.5
		return p_pos
	elif players.size() > 0:
		return (players[0] as Node2D).global_position
	return global_position + Vector2(-120.0, 0.0)

func _process(delta: float) -> void:
	_time += delta
	if Engine.is_editor_hint():
		_angle = -0.35
		queue_redraw()
		if is_instance_valid(_beam_overlay):
			_beam_overlay.queue_redraw()
		return
	match _beam_state:
		BeamState.SWEEPING:
			# Chiếu đèn xoay sang 2 bên trái phải liên tục
			_angle = sin(_time * 0.85) * 1.15
		BeamState.INTENSE_LOCK:
			# Dừng xoay quét và khóa mục tiêu chiếu thẳng vào Sam và Neo với tốc độ phản xạ tức thì
			var mid := _get_heroes_midpoint()
			var d := mid - (global_position + Vector2(0, -315))
			var target_ang := clampf(atan2(d.x, maxf(40.0, d.y)), -1.15, 1.15)
			_angle = lerpf(_angle, target_ang, minf(1.0, delta * 15.0))
		BeamState.SOFT_TRACKING:
			# Cường độ sáng dịu xuống như lúc đầu nhưng bám sát theo Sam di chuyển khắp R08
			var mid := _get_heroes_midpoint()
			var d := mid - (global_position + Vector2(0, -315))
			var target_ang := clampf(atan2(d.x, maxf(40.0, d.y)), -1.35, 1.35)
			_angle = lerpf(_angle, target_ang, minf(1.0, delta * 7.5))
	_redraw_accum += delta
	var interval := 0.05 if OS.has_feature("web") else 0.025
	if _redraw_accum >= interval:
		_redraw_accum = 0.0
		queue_redraw()
		if is_instance_valid(_beam_overlay):
			_beam_overlay.queue_redraw()

func spotlight_on_heroes() -> void:
	_beam_state = BeamState.INTENSE_LOCK
	_locked_on = true
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("r08_lighthouse_watched", true)
		gm.notice.emit("💡 Ngọn Hải Đăng DỪNG QUÉT — chùm sáng cực đại rọi thẳng vào Sam & Neo!")
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "lighthouse_siren", 0.0)
	_play_watched_beat()

func _play_watched_beat() -> void:
	var tree := get_tree()
	if tree:
		await tree.create_timer(0.40, true, false, true).timeout
	if not is_inside_tree() or _dialogue_shown:
		return
	_dialogue_shown = true
	var players := get_tree().get_nodes_in_group("player")
	var player_node: Node = players[0] if players.size() > 0 else null
	var lines := PackedStringArray([
		"Sam: \"Nhờ có Neo yểm trợ chứ không mình không ổn mất?\"",
		"Neo: \"Hầy tôi nghĩ mình vừa bị phát hiện.\"",
		"Sam: \"Bởi ngọn đèn ư?\"",
		"Neo: \"Tôi mong là chỉ có ngọn đèn thôi.\"",
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "TIẾP TỤC (J / Space) ✓"
	get_tree().root.add_child(box)
	box.open_dialogue("NEO & SAM — HẢI ĐĂNG", lines, TEX_NEO, player_node)
	box.closed.connect(func():
		_beam_state = BeamState.SOFT_TRACKING
		_locked_on = false
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			gm.notice.emit("👁️ [Cảm giác bị quan sát] — Ánh đèn hải đăng dịu sáng nhưng dõi theo từng bước chân của Sam!")
	)

func _draw() -> void:
	var pulse := 0.86 + 0.14 * sin(_time * 4.5)
	# 1. Tháp Hải Đăng thực tế từ assets/backgrounds/danang/lighthouse_tower.png
	var tex := _get_lighthouse_texture()
	var tex_h: float = 376.0
	var tex_w: float = tex_h * (559.0 / 1024.0) # ~ 205.2 px
	# Chân tháp đặt vững chắc trên mặt đường đá ven biển tại y = 14.0
	var tex_rect := Rect2(-tex_w * 0.5, 14.0 - tex_h, tex_w, tex_h)
	if tex:
		draw_texture_rect(tex, tex_rect, false)

	# 2. Buồng đèn Fresnel trên đỉnh tháp phát sáng
	var lantern_pos := Vector2(0.0, 14.0 - tex_h + tex_h * 0.125) # ~ -315.0
	var is_intense := (_beam_state == BeamState.INTENSE_LOCK)
	var lamp_alpha: float = 1.0 if is_intense else (0.60 * pulse)
	if is_intense:
		draw_circle(lantern_pos, 42.0, Color(1.0, 0.95, 0.55, 0.45 * pulse))
	draw_circle(lantern_pos, 26.0, Color(1.0, 0.90, 0.48, 0.55 * lamp_alpha))
	draw_circle(lantern_pos, 16.0, Color(1.0, 0.98, 0.80, 0.90 * lamp_alpha))
	draw_circle(lantern_pos, 9.0, Color(1.0, 1.0, 0.95, 1.0))


class _BeamOverlay extends Node2D:
	var owner_lighthouse = null

	func _draw() -> void:
		if owner_lighthouse == null:
			return
		var state: BeamState = owner_lighthouse._beam_state
		var pulse: float = 0.88 + 0.12 * sin(float(owner_lighthouse._time) * 4.5)
		var ang: float = float(owner_lighthouse._angle)
		var top := Vector2(0, -315)
		var dist: float = 720.0
		var local_mid: Vector2 = to_local(owner_lighthouse._get_heroes_midpoint())
		if state != BeamState.SWEEPING:
			dist = clampf((local_mid - top).length() + 110.0, 280.0, 850.0)
		var center_dir := Vector2(sin(ang), cos(ang))
		var perp := Vector2(-center_dir.y, center_dir.x)
		var half_spread: float = 95.0 if state == BeamState.INTENSE_LOCK else 165.0
		var p1 := top + center_dir * dist - perp * half_spread
		var p2 := top + center_dir * dist + perp * half_spread

		if state == BeamState.SWEEPING:
			# Chùm sáng quét nền bình thường
			draw_colored_polygon([top, p1, p2], Color(1.0, 0.96, 0.70, 0.20))
			draw_colored_polygon([
				top,
				top + center_dir * dist - perp * (half_spread * 0.40),
				top + center_dir * dist + perp * (half_spread * 0.40),
			], Color(1.0, 0.99, 0.85, 0.12))
		elif state == BeamState.INTENSE_LOCK:
			# Chùm sáng khóa mục tiêu cực đại — nhiều lớp quang học rực rỡ
			draw_colored_polygon([top, p1, p2], Color(1.0, 0.95, 0.60, 0.45 * pulse))
			draw_colored_polygon([
				top,
				top + center_dir * dist - perp * (half_spread * 0.60),
				top + center_dir * dist + perp * (half_spread * 0.60),
			], Color(1.0, 0.98, 0.75, 0.75 * pulse))
			draw_colored_polygon([
				top,
				top + center_dir * dist - perp * (half_spread * 0.25),
				top + center_dir * dist + perp * (half_spread * 0.25),
			], Color(1.0, 1.0, 0.92, 0.92 * pulse))
			draw_line(top, p1, Color(1.0, 0.98, 0.80, 0.95), 3.2)
			draw_line(top, p2, Color(1.0, 0.98, 0.80, 0.95), 3.2)
			draw_line(top, local_mid + Vector2(0, 18.0), Color(1.0, 1.0, 0.96, 0.85), 3.0)

			# Quầng sáng hội tụ cực mạnh dưới chân Sam & Neo
			draw_circle(local_mid + Vector2(0, 18.0), 115.0, Color(1.0, 0.95, 0.65, 0.45 * pulse))
			draw_circle(local_mid + Vector2(0, 24.0), 75.0, Color(1.0, 0.98, 0.80, 0.70 * pulse))
			draw_circle(local_mid + Vector2(0, 28.0), 40.0, Color(1.0, 1.0, 0.95, 0.92 * pulse))
			draw_arc(local_mid + Vector2(0, 24.0), 85.0, 0, TAU, 36, Color(1.0, 0.98, 0.80, 0.90 * pulse), 3.2)
			draw_arc(local_mid + Vector2(0, 24.0), 105.0, 0, TAU, 36, Color(1.0, 0.95, 0.60, 0.60 * pulse), 2.0)
		elif state == BeamState.SOFT_TRACKING:
			# Cường độ sáng dịu xuống dịu nhẹ nhưng bám theo Sam & Neo tới mọi vị trí
			draw_colored_polygon([top, p1, p2], Color(1.0, 0.96, 0.70, 0.08))
			draw_colored_polygon([
				top,
				top + center_dir * dist - perp * (half_spread * 0.45),
				top + center_dir * dist + perp * (half_spread * 0.45),
			], Color(1.0, 0.99, 0.85, 0.05))
			# Quầng sáng dịu nhẹ bám theo chân Sam & Neo
			draw_circle(local_mid + Vector2(0, 18.0), 65.0, Color(1.0, 0.96, 0.70, 0.07 * pulse))
			draw_circle(local_mid + Vector2(0, 22.0), 38.0, Color(1.0, 0.98, 0.85, 0.10 * pulse))

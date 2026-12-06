extends Node2D

enum Move { WAVE, FOCUS, SNAPSHOT }
enum Stage { RECOVER, CHARGE, ACTIVE, DEFEATED }

const FLOOR := 590.0
const HOME := 680.0
const BOSS_LEFT := 410.0
const BOSS_RIGHT := 870.0
const BODY_HALF_WIDTH := 37.0
const OPENING_DELAY := 0.19
const OPENING_END := 0.84
const WAVE_HEIGHT := 34.0
const WAVE_WIDTH := 31.0
const WAVE_SPEED := 610.0
const OPENING_HITS := 2
const FOCUS_WIDTH := 48.0
const SNAP_WIDTH := 42.0
const SNAP_RELOCATE_TIME := 0.46
const SNAP_COMMAND_TIME := 0.51
const SNAP_HEIGHT := 42.0
const SNAP_INTERVAL := 0.29
const SNAP_TRACK_TIME := 0.21
const SNAP_LUNGE_TIME := 0.33
const SNAP_STRIKE_TIME := 0.14
const SNAP_IMPACT := SNAP_TRACK_TIME + SNAP_LUNGE_TIME
const PHASE_THRESHOLD := 0.6
const PHASE_ONE_PATTERN := [Move.WAVE, Move.FOCUS]
const PHASE_TWO_PATTERN := [Move.SNAPSHOT, Move.FOCUS, Move.SNAPSHOT, Move.WAVE]
const RED := Color("#ff514e")
const HOT := Color("#fff0d2")
const BLUE := Color("#91c8ff")
const WAVE_COLOR := Color("#b4a8ff")
const WAVE_HEAT := Color("#7a4dff")
const WAVE_CORE := Color("#f4efff")
const OPEN_COLOR := Color("#94ffd8")
const BOSS_KEY := "r03_htc_one_m7"
const KienDialogue := preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const KIEN_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const M7_INTRO_SHOWN := &"m7_kcc_intro_shown"

@export var room_id := "Hanoi_R03_HTC"
@export var room_title := "R03-B — M7 / HỆ THỐNG ÂM ẢNH"
@export var camera_bounds := Rect2(0, 0, 1280, 720)
@export var maximum_health := 60

@export_group("💬 Lời thoại KCC (Mở đầu phòng Boss HTC M7)")
@export var kcc_speaker_name: String = "Kiên Cún Con"
@export_multiline var kcc_intro_lines: PackedStringArray = PackedStringArray([
	"Cái gì thế này? Sao HTC M7 lại ở đây? Đây chính là đối thủ đáng gờm của Galaxy S1 đấy....Hãy giúp chúng tôi tiêu diệt nó đi Sam"
])
## Nhập nhanh lời thoại nhiều dòng (mỗi dòng Enter là 1 hộp thoại). Nếu để trống sẽ dùng kcc_intro_lines ở trên.
@export_multiline var kcc_quick_text: String = ""
@export var kcc_portrait: Texture2D = KIEN_PORTRAIT

var health: int
var _intro_playing := false
var current_phase := 1
var _move := Move.WAVE
var _stage := Stage.RECOVER
var _elapsed := 0.0
var _duration := 1.5
var _clock := 0.0
var _step := 0
var _flash := 0.0
var _origin := HOME
var _target := HOME
var _hit := false
var _recover_from := HOME
var _recover_to := HOME
var _echo_x := PackedFloat32Array([0.0, 0.0, 0.0])
var _echo_lock := PackedFloat32Array([0.0, 0.0, 0.0])
var _echo_launch := PackedFloat32Array([0.0, 0.0, 0.0])
var _echo_direction := 1.0
var _speed := 0.0
var _lean := 0.0
var _hits_left := 0
var _block_flash := 0.0
var _block_point := Vector2.ZERO
var _wave_jump := 0.0
var _dive := 0.0
var _sam_side := -1.0

@onready var _sam = $Sam
@onready var _body: CollisionShape2D = $Sam/CollisionShape2D
@onready var _boss: Node2D = $Boss
@onready var _rig = $Boss/Rig
@onready var _hurtbox: Area2D = $Boss/Hurtbox
@onready var _hurtbox_rest_y := _hurtbox.position.y
@onready var _refuges: Array[CollisionShape2D] = [$Terrain/WestRefuge, $Terrain/EastRefuge]

func _ready() -> void:
	var wc := get_tree().get_first_node_in_group("world_controller")
	if wc != null and get_parent() != get_tree().root:
		if is_instance_valid(_sam):
			_sam.queue_free()
		if has_node("HUD"):
			$HUD.queue_free()
		_sam = wc.get("player")
		_body = _sam.get_node("CollisionShape2D") as CollisionShape2D
	else:
		if has_node("HUD/MiniMapLayer"):
			$HUD/MiniMapLayer.hide()
	if has_node("Portals/Portal_To_R03"):
		$Portals/Portal_To_R03.monitoring = _is_boss_defeated()
	if is_instance_valid(_sam) and not _sam.respawned.is_connected(_reset_encounter):
		_sam.respawned.connect(_reset_encounter)
	_reset_encounter()
	var gm := get_node_or_null("/root/GameManager")
	var intro_done: bool = gm != null and bool(gm.get_meta(M7_INTRO_SHOWN, false))
	if not _is_boss_defeated() and not intro_done:
		_intro_playing = true
		_run_kcc_boss_intro.call_deferred()

	if not Engine.is_editor_hint():
		preload("res://scenes/vfx/boss_feedback.gd").attach(self)

func _exit_tree() -> void:
	if is_instance_valid(_sam) and _sam.respawned.is_connected(_reset_encounter):
		_sam.respawned.disconnect(_reset_encounter)

func _is_boss_defeated() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return false
	var defeated = gm.get("defeated_bosses")
	return (defeated is Dictionary and bool(defeated.get(BOSS_KEY, false))) or bool(gm.get_meta(BOSS_KEY, false))

func _apply_already_defeated_state() -> void:
	health = 0
	_hits_left = 0
	_flash = 0.0
	_block_flash = 0.0
	_speed = 0.0
	_lean = 0.0
	_wave_jump = 0.0
	_dive = 0.0
	$Boss/ImpactSound.stop()
	_boss.position.x = HOME
	_boss.reset_physics_interpolation()
	_hurtbox.position.y = _hurtbox_rest_y
	_hurtbox.set_deferred("monitorable", false)
	_stage = Stage.DEFEATED
	_duration = 1.35
	_elapsed = _duration
	if has_node("Portals/Portal_To_R03"):
		$Portals/Portal_To_R03.set_deferred("monitoring", true)
	queue_redraw()

func get_boss_title() -> String:
	return "M7  /  HỆ THỐNG ÂM ẢNH"

func get_boss_phase_threshold() -> float:
	return PHASE_THRESHOLD

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		if _is_boss_defeated():
			return
		_sam.respawn()
		get_viewport().set_input_as_handled()

func _reset_encounter() -> void:
	if _is_boss_defeated():
		_apply_already_defeated_state()
		return
	health = maximum_health
	current_phase = 1
	_step = 0
	_move = Move.WAVE
	_flash = 0.0
	_recover_from = HOME
	_recover_to = HOME
	_speed = 0.0
	_lean = 0.0
	_block_flash = 0.0
	_wave_jump = 0.0
	_dive = 0.0
	_sam_side = -1.0 if _sam.position.x <= HOME else 1.0
	_hurtbox.position.y = _hurtbox_rest_y
	$Boss/ImpactSound.stop()
	_boss.position.x = HOME
	_boss.reset_physics_interpolation()
	_hurtbox.set_deferred("monitorable", true)
	_enter(Stage.RECOVER, 0.88)
	_hits_left = 0

func receive_hit(damage: int, _direction: Vector2, point: Vector2) -> bool:
	if health <= 0 or _sam.is_dead or damage <= 0:
		return false
	if not _can_hit_boss():
		_block_flash = 0.19
		_block_point = to_local(point)
		return false
	_hits_left -= 1
	health = maxi(health - damage, 0)
	_flash = 0.16
	if health == 0:
		_hurtbox.set_deferred("monitorable", false)
		_enter(Stage.DEFEATED, 1.35)
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.get("defeated_bosses") is Dictionary:
			gm.get("defeated_bosses")["r03_htc_one_m7"] = true
		if has_node("Portals/Portal_To_R03"):
			$Portals/Portal_To_R03.set_deferred("monitoring", true)
	elif current_phase == 1 and float(health) / maximum_health < PHASE_THRESHOLD:
		current_phase = 2
		_step = 0
	return true

func _can_hit_boss() -> bool:
	return _stage == Stage.RECOVER and _hits_left > 0 and _elapsed >= OPENING_DELAY and _elapsed < OPENING_END

func _enter(stage: Stage, duration: float) -> void:
	_stage = stage
	_elapsed = 0.0
	_duration = duration
	_hit = false
	_hits_left = OPENING_HITS if stage == Stage.RECOVER else 0

func _start_attack() -> void:
	var pattern := PHASE_TWO_PATTERN if current_phase == 2 else PHASE_ONE_PATTERN
	_move = pattern[_step % pattern.size()]
	_step += 1
	_origin = _boss.position.x
	match _move:
		Move.WAVE:
			_enter(Stage.CHARGE, 0.89 if current_phase == 2 else 0.98)
		Move.FOCUS:
			_target = clampf(_sam.position.x, 45.0, 1235.0)
			_enter(Stage.CHARGE, 0.70)
		Move.SNAPSHOT:
			var sam_x: float = _sam.position.x
			_echo_direction = -1.0 if sam_x <= 640.0 else 1.0
			_target = BOSS_RIGHT if sam_x <= 640.0 else BOSS_LEFT
			for i in range(3):
				_echo_x[i] = 640.0 - _echo_direction * (125.0 + 166.0 * i)
				_echo_lock[i] = sam_x
				_echo_launch[i] = _echo_x[i]
			_enter(Stage.CHARGE, 1.02)

func _run_kcc_boss_intro() -> void:
	if not is_inside_tree():
		_intro_playing = false
		return
	var tree := get_tree()
	if tree == null:
		_intro_playing = false
		return
	var world := tree.get_first_node_in_group("world_controller")
	while is_inside_tree() and is_instance_valid(world) and bool(world.get("transitioning")):
		var step_tree := get_tree()
		if step_tree == null:
			_intro_playing = false
			return
		await step_tree.process_frame
	if not is_inside_tree():
		_intro_playing = false
		return
	await get_tree().create_timer(0.12).timeout
	if not is_inside_tree() or not is_instance_valid(_sam) or _is_boss_defeated():
		_intro_playing = false
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if bool(gm.get_meta(M7_INTRO_SHOWN, false)):
			_intro_playing = false
			return
		gm.set_meta(M7_INTRO_SHOWN, true)
	var dialogue := KienDialogue.new()
	add_child(dialogue)
	var lines_to_show := PackedStringArray()
	if not kcc_quick_text.strip_edges().is_empty():
		for raw_line in kcc_quick_text.split("\n"):
			var trimmed: String = raw_line.strip_edges()
			if not trimmed.is_empty():
				lines_to_show.append(trimmed)
	if lines_to_show.is_empty():
		lines_to_show = kcc_intro_lines
	dialogue.open_dialogue(
		kcc_speaker_name,
		lines_to_show,
		kcc_portrait if kcc_portrait != null else KIEN_PORTRAIT,
		_sam,
		false
	)
	await dialogue.closed
	_intro_playing = false
	if gm != null and gm.has_method("isolate_menu_input"):
		gm.call("isolate_menu_input", _sam)

func _physics_process(delta: float) -> void:
	if _sam.is_dead or _intro_playing:
		return
	var previous := _elapsed
	var previous_x := _boss.position.x
	_elapsed = minf(_elapsed + delta, _duration)
	_flash = maxf(_flash - delta, 0.0)
	_block_flash = maxf(_block_flash - delta, 0.0)
	match _stage:
		Stage.RECOVER:
			_boss.position.x = lerpf(_recover_from, _recover_to, smoothstep(0.0, _duration * 0.56, _elapsed))
			if _elapsed >= _duration:
				_start_attack()
		Stage.CHARGE:
			if _move == Move.SNAPSHOT:
				var shift := smoothstep(0.0, SNAP_RELOCATE_TIME, _elapsed)
				_boss.position.x = lerpf(_origin, _target, shift)
			if _elapsed >= _duration:
				match _move:
					Move.WAVE:
						var reach := maxf(_origin - 36.0, 1244.0 - _origin)
						_enter(Stage.ACTIVE, (reach + WAVE_WIDTH) / WAVE_SPEED)
						$Boss/ImpactSound.play()
					Move.FOCUS:
						_enter(Stage.ACTIVE, 0.34)
					Move.SNAPSHOT:
						_enter(Stage.ACTIVE, SNAP_IMPACT + 2.0 * SNAP_INTERVAL + 0.25)
		Stage.ACTIVE:
			_resolve_attack(previous)
			if _elapsed >= _duration:
				_begin_recovery()
	_speed = (_boss.position.x - previous_x) / delta
	_wave_jump = _wave_jump_progress()
	_hurtbox.position.y = _hurtbox_rest_y - 122.0 * _wave_jump
	_keep_sam_outside_boss()

func _keep_sam_outside_boss() -> void:
	if _stage == Stage.DEFEATED:
		return
	var sam_half := (_body.shape as RectangleShape2D).size * 0.5
	var center := to_local(_body.global_position)
	var gap := center.x - _boss.position.x
	var clearance := BODY_HALF_WIDTH + sam_half.x + 1.0
	var boss_bottom := FLOOR - 122.0 * _wave_jump
	var overlap_y := center.y + sam_half.y > boss_bottom - 172.0 and center.y - sam_half.y < boss_bottom
	var relocating := _move == Move.SNAPSHOT and _stage == Stage.CHARGE and _elapsed < SNAP_RELOCATE_TIME
	if absf(gap) >= clearance or not overlap_y or relocating:
		if not is_zero_approx(gap):
			_sam_side = signf(gap)
		return
	_sam.position.x += _sam_side * clearance - gap
	if _sam.velocity.x * _sam_side < 0.0:
		_sam.velocity.x = 0.0

func _wave_jump_progress() -> float:
	if _stage != Stage.CHARGE or _move != Move.WAVE:
		return 0.0
	var t := _elapsed / _duration
	var rise := 1.0 - pow(1.0 - clampf(inverse_lerp(0.24, 0.60, t), 0.0, 1.0), 2.0)
	var fall := pow(clampf(inverse_lerp(0.67, 1.0, t), 0.0, 1.0), 2.5)
	return rise * (1.0 - fall)

func _begin_recovery() -> void:
	_recover_from = _boss.position.x
	_recover_to = _recover_from
	if _move != Move.SNAPSHOT:
		var gap: float = _sam.position.x - _recover_from
		var shift := clampf(absf(gap) - 64.0, -35.0, 103.0)
		_recover_to = clampf(_recover_from + signf(gap) * shift, BOSS_LEFT, BOSS_RIGHT)
	_enter(Stage.RECOVER, 0.96 if current_phase == 2 else 1.16)

func _resolve_attack(previous: float) -> void:
	if _move == Move.SNAPSHOT:
		_update_echoes(_elapsed - previous)
	if _hit:
		return
	var half_size := (_body.shape as RectangleShape2D).size * 0.5
	var foot := to_local(_body.to_global(Vector2(0, half_size.y)))
	if _move == Move.SNAPSHOT:
		if foot.y >= FLOOR - SNAP_HEIGHT:
			for i in range(3):
				var age := _elapsed - i * SNAP_INTERVAL
				var x := _echo_lock[i]
				if age >= SNAP_IMPACT and age <= SNAP_IMPACT + SNAP_STRIKE_TIME and absf(foot.x - x) <= SNAP_WIDTH + half_size.x:
					_damage_sam(x)
					break
		return
	if _move == Move.FOCUS:
		if _elapsed <= 0.17 and absf(foot.x - _target) <= FOCUS_WIDTH + half_size.x:
			_damage_sam(_target)
		return
	var distance := absf(foot.x - _origin)
	var width := WAVE_WIDTH + half_size.x
	if foot.y >= FLOOR - WAVE_HEIGHT and distance >= previous * WAVE_SPEED - width and distance <= _elapsed * WAVE_SPEED + width:
		_damage_sam(_origin)

func _update_echoes(delta: float) -> void:
	for i in range(3):
		var age := _elapsed - i * SNAP_INTERVAL
		if age < 0.0:
			continue
		if age <= SNAP_TRACK_TIME:
			_echo_lock[i] = clampf(_sam.position.x, 45.0, 1235.0)
			var approach := clampf(_echo_lock[i] - _echo_direction * 104.0, 48.0, 1232.0)
			_echo_x[i] = move_toward(_echo_x[i], approach, 480.0 * delta)
			_echo_launch[i] = _echo_x[i]
		else:
			var lunge := smoothstep(SNAP_TRACK_TIME, SNAP_IMPACT, age)
			_echo_x[i] = lerpf(_echo_launch[i], _echo_lock[i], lunge)

func _damage_sam(source_x: float) -> void:
	_hit = true
	_sam.take_damage(1, to_global(Vector2(source_x, FLOOR - 26)), false)

func _process(delta: float) -> void:
	_clock += delta
	var charge := 0.0
	var release := 0.0
	var collapse := 0.0
	var lift := 0.0
	var tuck := 0.0
	_dive = 0.0
	match _stage:
		Stage.CHARGE:
			charge = smoothstep(0.0, _duration, _elapsed)
			tuck = charge
			lift = charge * [6.0, 26.0, 14.0][_move]
			if _move == Move.WAVE:
				var t := _elapsed / _duration
				var compression := smoothstep(0.0, 0.19, t) * (1.0 - smoothstep(0.20, 0.32, t))
				var gather := smoothstep(0.29, 0.58, t) * (1.0 - smoothstep(0.70, 0.92, t))
				_dive = smoothstep(0.70, 0.96, t)
				lift = 122.0 * _wave_jump - 12.0 * compression
				tuck = 0.96 * compression - 0.48 * gather + 0.97 * _dive
		Stage.ACTIVE:
			charge = 1.0 - smoothstep(0.0, 0.12, _elapsed)
			tuck = charge
			release = smoothstep(0.0, 0.055, _elapsed) * (1.0 - smoothstep(0.065, 0.32, _elapsed))
			lift = charge * [6.0, 26.0, 14.0][_move] + (22.0 * sin(PI * _elapsed / _duration) if _move == Move.SNAPSHOT else 0.0)
			if _move == Move.WAVE:
				var landing := 1.0 - smoothstep(0.06, 0.25, _elapsed)
				var settle := sin(PI * clampf(_elapsed / 0.24, 0.0, 1.0))
				lift = -14.0 * settle
				tuck = landing * 0.82 - release * 0.52
		Stage.RECOVER:
			tuck = -0.30 * sin(PI * clampf(_elapsed / 0.43, 0.0, 1.0))
		Stage.DEFEATED:
			collapse = smoothstep(0.0, _duration, _elapsed)
	var bank := clampf(_speed / 510.0, -1.0, 1.0)
	_lean = lerpf(_lean, bank, 1.0 - exp(-delta * 12.0))
	var command := _snapshot_command()
	var facing_left: bool = _sam.position.x < _boss.position.x
	_rig.pose(_clock, charge, release, _lean, collapse, _flash / 0.16, current_phase == 2,
		Vector2(lift, tuck), _can_hit_boss(), command, facing_left)
	queue_redraw()

func _snapshot_command() -> float:
	if _move != Move.SNAPSHOT:
		return 0.0
	if _stage == Stage.CHARGE:
		return smoothstep(SNAP_COMMAND_TIME, SNAP_COMMAND_TIME + 0.10, _elapsed)
	if _stage == Stage.ACTIVE:
		return 1.0 - smoothstep(0.06, 0.20, _elapsed)
	return 0.0

func _draw() -> void:
	_draw_ambient()
	_draw_refuges()
	var font := ThemeDB.fallback_font
	if _stage == Stage.DEFEATED:
		draw_string(font, Vector2(0, 305), "M7 ĐÃ BỊ VÔ HIỆU HÓA", HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 28, HOT)
		draw_string(font, Vector2(0, 342), "← ĐI SANG TRÁI ĐỂ QUAY VỀ TRUNG TÂM DỮ LIỆU R03", HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 16, OPEN_COLOR)
		return
	_draw_guard()
	if _stage != Stage.CHARGE and _stage != Stage.ACTIVE:
		return
	match _move:
		Move.WAVE:
			_draw_wave()
		Move.FOCUS:
			_draw_focus()
		Move.SNAPSHOT:
			_draw_snapshot()

func _draw_guard() -> void:
	if _block_flash <= 0.0:
		return
	var alpha := _block_flash / 0.19
	for i in range(7):
		var direction := Vector2.from_angle(i * TAU / 7.0)
		var start := _block_point + direction * lerpf(22.0, 4.0, alpha)
		draw_line(start, start + direction * (5.0 + alpha * 10.0), Color(BLUE, alpha), 2.0, true)
	draw_arc(_block_point, lerpf(33.0, 8.0, alpha), 0, TAU, 26, Color(BLUE, alpha), 1.6, true)

func _draw_ambient() -> void:
	for i in range(35):
		var x := 225.0 + fposmod(i * 113.7 + _clock * (6.0 + i % 4), 830.0)
		var y := 568.0 - fposmod(i * 81.3 + _clock * (12.0 + i % 7), 332.0)
		var alpha := 0.12 + 0.09 * sin(_clock * 1.6 + i)
		draw_circle(Vector2(x, y), 0.75 + (i % 3) * 0.36, Color(BLUE, alpha), true, -1, true)
	var alert := current_phase == 2 and health > 0
	var status_color := RED if alert else BLUE
	for i in range(9):
		var x := 465.0 + i * 43.0
		var alpha := 0.22 + 0.18 * sin(_clock * (5.0 if alert else 2.5) - i * 0.73)
		draw_line(Vector2(x, FLOOR + 10), Vector2(x + 16, FLOOR + 10), Color(status_color, alpha), 2, true)

func _draw_refuges() -> void:
	var active := _move == Move.SNAPSHOT and _stage in [Stage.CHARGE, Stage.ACTIVE]
	var cyan := Color("#75bed6")
	for deck in _refuges:
		var half := (deck.shape as RectangleShape2D).size * 0.5
		var left := deck.position.x - half.x
		var right := deck.position.x + half.x
		var top := deck.position.y - half.y
		var hull := PackedVector2Array([Vector2(left, top), Vector2(right, top),
			Vector2(right - 14, top + 15), Vector2(right - 53, top + 19),
			Vector2(left + 53, top + 19), Vector2(left + 14, top + 15)])
		draw_colored_polygon(hull, Color("#1a2939"))
		draw_polyline(PackedVector2Array([hull[1], hull[2], hull[3], hull[4], hull[5], hull[0]]),
			Color("#42566c"), 1.2, true)
		var opacity := 0.55 + (0.29 + 0.13 * sin(_clock * 8.0) if active else 0.0)
		var rail := PackedVector2Array([Vector2(left, top), Vector2(right, top)])
		_glow_line(rail, cyan, opacity, 1.7)
		for i in range(5):
			var x := lerpf(left + 24, right - 24, float(i) / 4.0)
			draw_line(Vector2(x - 6, top + 9), Vector2(x + 6, top + 9), Color(cyan, opacity * 0.78), 2.0, true)
		if active:
			draw_string(ThemeDB.fallback_font, Vector2(left, top - 9), "BỤC AN TOÀN", HORIZONTAL_ALIGNMENT_CENTER,
				half.x * 2.0, 13, Color(cyan, 0.91))

func _floor_ring(x: float, radius: float, color: Color, phase: float, width: float) -> void:
	draw_set_transform(Vector2(x, FLOOR - 2), 0, Vector2(1, 0.22))
	for i in range(4):
		var start := phase + i * TAU / 4.0
		draw_arc(Vector2.ZERO, radius, start, start + 1.19, 22, color, width, true)
	draw_set_transform(Vector2.ZERO)

func _glow_line(points: PackedVector2Array, tint: Color, alpha: float, width: float) -> void:
	draw_polyline(points, Color(tint, alpha * 0.18), width * 4.0, true)
	draw_polyline(points, Color(tint, alpha * 0.49), width * 2.0, true)
	draw_polyline(points, Color(HOT, alpha), width, true)

func _draw_wave() -> void:
	if _stage == Stage.CHARGE:
		var progress := _elapsed / _duration
		_draw_wave_charge(progress)
		return
	_draw_wave_impact()
	for side in [-1.0, 1.0]:
		var direction: float = side
		var x := _origin + direction * _elapsed * WAVE_SPEED
		if x >= -35.0 and x <= 1315.0:
			_draw_sonic_front(Vector2(x, FLOOR), direction)

func _draw_wave_charge(progress: float) -> void:
	var energy := smoothstep(0.04, 0.56, progress)
	var span := lerpf(100.0, 238.0, energy)
	var ground := Vector2(_origin, FLOOR - 4)
	for band in range(3):
		var trace := PackedVector2Array()
		var glow := PackedColorArray()
		var core := PackedColorArray()
		for i in range(81):
			var t := float(i) / 40.0 - 1.0
			var envelope := pow(1.0 - absf(t), 1.65)
			var phase := absf(t) * 20.0 - _clock * 20.0 + band * 1.35
			var carrier := sin(phase) * (0.74 + 0.26 * cos(t * 12.0 + _clock * 6.0))
			var amplitude := (6.0 + 15.0 * energy) * envelope
			trace.append(ground + Vector2(t * (span - band * 25.0), carrier * amplitude - band * 6.0))
			var alpha := energy * envelope * (0.86 - 0.18 * band)
			glow.append(Color(WAVE_HEAT.lerp(WAVE_COLOR, 0.45), alpha * 0.36))
			core.append(Color(WAVE_CORE.lerp(WAVE_COLOR, float(band) / 3.0), alpha))
		draw_polyline_colors(trace, glow, 7.0 - band, true)
		draw_polyline_colors(trace, core, 2.6 - band * 0.45, true)
	for i in range(14):
		var t := fposmod(_clock * (0.95 + i % 4 * 0.17) + i * 0.123, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var point := ground + Vector2(side * (24.0 + t * (span - 24.0)), 3.0 + float(i % 4) * 3.0)
		draw_line(point, point - Vector2(side * (5.0 + (i % 3) * 4.0), 0), Color(WAVE_COLOR, energy * sin(PI * t) * 0.52), 1.7, true)
	if _dive > 0.0:
		var feet_y := FLOOR - 122.0 * _wave_jump
		for i in range(13):
			var x := _origin + (i - 6) * 14.0
			var y := feet_y - 10.0 - (i * 19) % 54
			var length := (25.0 + (i * 13) % 54) * _dive
			draw_line(Vector2(x, y - length), Vector2(x, y), Color(WAVE_COLOR, _dive * 0.46), 1.6, true)

func _draw_wave_impact() -> void:
	if _elapsed >= 0.38:
		return
	var t := _elapsed / 0.38
	var glow := pow(1.0 - t, 2.0)
	var ground := Vector2(_origin, FLOOR)
	for side in [-1.0, 1.0]:
		var direction: float = side
		draw_set_transform(ground, 0.0, Vector2(direction * lerpf(0.62, 1.68, t), 1.0))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -2), Vector2(26, -12), Vector2(53, -5),
			Vector2(100, -1), Vector2(53, 5), Vector2(24, 10)]), Color(WAVE_COLOR, glow * 0.24))
		var fracture := PackedVector2Array([Vector2.ZERO, Vector2(19, -5), Vector2(38, 0),
			Vector2(54, -4), Vector2(76, 1), Vector2(103, -2)])
		draw_polyline(fracture, Color(WAVE_HEAT, glow * 0.58), 7.0, true)
		draw_polyline(fracture, Color(WAVE_CORE, glow), 2.2, true)
		draw_polyline(PackedVector2Array([Vector2(27, -2), Vector2(43, -13), Vector2(63, -12)]),
			Color(WAVE_COLOR, glow * 0.69), 1.7, true)
		draw_polyline(PackedVector2Array([Vector2(54, -4), Vector2(68, 8), Vector2(88, 9)]),
			Color(WAVE_COLOR, glow * 0.55), 1.5, true)
	draw_set_transform(Vector2.ZERO)
	for i in range(16):
		var spread := (i - 7.5) * (7.0 + 14.0 * t)
		var height := (20.0 + (i * 19) % 57) * sin(PI * minf(0.99, 0.12 + t * 0.91))
		var point := ground + Vector2(spread, -height)
		var shard := PackedVector2Array([point, point + Vector2(-signf(spread) * 12, 5),
			point + Vector2(-signf(spread) * 5, 7)])
		draw_colored_polygon(shard, Color(WAVE_COLOR.lerp(WAVE_CORE, 0.45), glow))

func _draw_sonic_front(center: Vector2, direction: float) -> void:
	draw_set_transform(center, 0.0, Vector2(direction, 1.0))
	var crest := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(25):
		var t := float(i) / 24.0
		var x := lerpf(-122.0, WAVE_WIDTH, t)
		var height := WAVE_HEIGHT * pow(maxf(0.0, sin(PI * pow(t, 3.15))), 1.06)
		var point := Vector2(x, -height)
		crest.append(point)
		colors.append(Color(WAVE_HEAT.lerp(WAVE_COLOR, t), pow(t, 1.25) * 0.92))
	draw_polygon(crest, colors)
	var outer := PackedColorArray()
	var hot := PackedColorArray()
	var filaments := PackedVector2Array()
	for i in range(crest.size()):
		var t := float(i) / float(crest.size() - 1)
		var strength := smoothstep(0.0, 0.78, t)
		outer.append(Color(WAVE_HEAT, strength * 0.51))
		hot.append(Color(WAVE_CORE, strength))
		var point := crest[i]
		point.x -= 18.0
		point.y *= 0.67
		filaments.append(point)
	draw_polyline_colors(filaments, outer, 3.0, true)
	draw_polyline_colors(crest, outer, 14.0, true)
	draw_polyline_colors(crest, hot, 2.8, true)
	var floor_trace := PackedVector2Array([Vector2(-150, 3), Vector2(-76, 3), Vector2(7, 1), Vector2(WAVE_WIDTH, 0)])
	var floor_light := PackedColorArray([Color(WAVE_HEAT, 0), Color(WAVE_HEAT, 0.34), Color(WAVE_COLOR, 0.78), Color(WAVE_CORE, 0.92)])
	draw_polyline_colors(floor_trace, floor_light, 3.1, true)
	for i in range(17):
		var t := fposmod(_elapsed * (2.3 + (i % 4) * 0.35) + i * 0.149, 1.0)
		var point := Vector2(18.0 - t * (92.0 + i * 3.0), -3.0 - sin(PI * t) * (6.0 + i % 6 * 5.0))
		draw_line(point, point - Vector2(4.0 + i % 3 * 3.0, 1.4), Color(WAVE_COLOR, 0.86 * (1.0 - t)), 1.6, true)
	draw_set_transform(Vector2.ZERO)

func _draw_focus() -> void:
	var firing := _stage == Stage.ACTIVE
	var progress := clampf(_elapsed / _duration, 0.0, 1.0)
	var ground := Vector2(_target, FLOOR)
	var zone := Rect2(ground - Vector2(FOCUS_WIDTH, 9), Vector2(FOCUS_WIDTH * 2, 9))
	var pulse := 0.5 + 0.5 * sin(_clock * 24.0)
	draw_rect(zone, Color(RED, 0.22 + pulse * 0.16))
	for side in [-1.0, 1.0]:
		var edge := ground + Vector2(side * FOCUS_WIDTH, 0)
		draw_line(edge, edge - Vector2(0, 16), HOT, 2, true)
		draw_dashed_line(edge - Vector2(0, 16), edge - Vector2(0, 280), Color(RED, 0.19 + pulse * 0.14), 1, 11)
	_floor_ring(_target, FOCUS_WIDTH, Color(RED, 0.88), _clock * 2.3, 3)
	if not firing:
		var center := ground - Vector2(0, 45)
		var radius := lerpf(35.0, 13.0, progress)
		draw_arc(center, radius, 0, TAU, 40, Color(HOT, 0.8), 1.5, true)
		for i in range(4):
			var ray := Vector2.from_angle(i * PI / 2.0 + PI / 4.0)
			draw_line(center + ray * radius, center + ray * (radius + 9), RED, 2, true)
		draw_dashed_line(ground - Vector2(0, 65), ground - Vector2(0, 415), Color(HOT, 0.18 + progress * 0.38), 1, 9)
		draw_line(zone.position, zone.position + Vector2(zone.size.x * progress, 0), HOT, 2, true)
		return
	var life := 1.0 - smoothstep(0.09, _duration, _elapsed)
	var width := 6.0 + 14.0 * life
	var tip := ground - Vector2(0, 420)
	draw_set_transform(tip, 0, Vector2(1, 0.29))
	draw_arc(Vector2.ZERO, 21.0 + progress * 23.0, 0, TAU, 42, Color(RED, life * 0.74), 3, true)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(PackedVector2Array([tip - Vector2(2, 0), tip + Vector2(2, 0),
		ground + Vector2(FOCUS_WIDTH, 0), ground - Vector2(FOCUS_WIDTH, 0)]), Color(RED, life * 0.16))
	for filament in range(3):
		var points := PackedVector2Array()
		for i in range(19):
			var t := float(i) / 18.0
			var flare := sin(t * 15.0 + _clock * 29.0 + filament * TAU / 3.0) * t * width
			points.append(tip.lerp(ground, t) + Vector2(flare, 0))
		_glow_line(points, RED, life * 0.88, 2.8)
	_glow_line(PackedVector2Array([tip, ground]), RED, life, width * 0.36)
	_floor_ring(_target, FOCUS_WIDTH + 90.0 * progress, Color(HOT, life * 0.8), -progress, 3)
	for i in range(16):
		var angle := float(i) / 15.0 * PI
		var ray := Vector2(cos(angle), -sin(angle) * 0.58)
		var point := ground + ray * (18 + progress * (72 + i % 5 * 11))
		draw_line(point, point + ray * (17 * life), Color(HOT, life * 0.78), 2, true)

func _draw_snapshot() -> void:
	var reveal := 1.0
	if _stage == Stage.CHARGE:
		_draw_snapshot_command()
		reveal = smoothstep(SNAP_COMMAND_TIME, SNAP_COMMAND_TIME + 0.25, _elapsed)
		if reveal <= 0.0:
			return
	for i in range(3):
		var age := _elapsed - i * SNAP_INTERVAL if _stage == Stage.ACTIVE else -1.0
		var opacity := reveal * (1.0 - smoothstep(SNAP_IMPACT + SNAP_STRIKE_TIME, SNAP_IMPACT + 0.24, age))
		if opacity <= 0.0:
			continue
		var tracking := age >= 0.0 and age <= SNAP_TRACK_TIME
		var locked := age > SNAP_TRACK_TIME
		var striking := age >= SNAP_IMPACT and age <= SNAP_IMPACT + SNAP_STRIKE_TIME
		var tint := RED if locked else BLUE
		var ground := Vector2(_echo_x[i], FLOOR)
		var lunge := smoothstep(SNAP_TRACK_TIME, SNAP_IMPACT, age)
		var running := sin(lunge * PI)
		var direction := signf(_echo_lock[i] - _echo_launch[i]) if locked else signf(_echo_lock[i] - _echo_x[i])
		var tilt := direction * (0.17 + running * 0.22) if age >= 0.0 else 0.0
		if age < 0.0:
			_floor_ring(ground.x, 48.0, Color(BLUE, opacity * 0.68), _clock * 1.8 + i, 2)
		elif tracking:
			var scan := Vector2(_echo_lock[i], FLOOR - 2)
			draw_dashed_line(ground - Vector2(0, 26), scan, Color(BLUE, 0.65), 1.5, 10)
			_floor_ring(scan.x, SNAP_WIDTH, Color(BLUE, 0.63), -_clock * 3.3, 2)
		if running > 0.01:
			for trail in range(1, 4):
				var trail_t := maxf(0.0, lunge - trail * 0.13)
				var trail_x := lerpf(_echo_launch[i], _echo_lock[i], trail_t)
				_rig.draw_echo(self, Vector2(trail_x, FLOOR - 13.0), running * 0.20 / trail, tilt, 1.07)
		var hover := 10.0 + 5.0 * sin(_clock * 5.0 + i * 1.3) + running * 9.0
		_rig.draw_echo(self, ground - Vector2(0, hover), opacity * (0.50 if age < 0.0 else 0.82), tilt)
		if locked:
			_draw_echo_strike(_echo_lock[i], age, direction, opacity, striking)
		else:
			var mark := ground - Vector2(19, 233 + hover)
			draw_string(ThemeDB.fallback_font, mark, "%02d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 38, 15, Color(tint, opacity))
			var scan_y := fposmod(_clock * 114.0 + i * 59.0, 168.0)
			draw_line(ground + Vector2(-76, -scan_y - 18), ground + Vector2(76, -scan_y - 18), Color(BLUE, opacity * 0.36), 1.5, true)

func _draw_snapshot_command() -> void:
	if _elapsed < SNAP_RELOCATE_TIME:
		var direction := signf(_target - _origin)
		for i in range(3):
			var t := smoothstep(0.0, SNAP_RELOCATE_TIME, maxf(0.0, _elapsed - (i + 1) * 0.032))
			var x := lerpf(_origin, _target, t)
			_rig.draw_echo(self, Vector2(x, FLOOR - 12.0), sin(PI * t) * 0.24 / (i + 1), direction * 0.10)
	var command := _snapshot_command()
	if command <= 0.0:
		return
	var hand: Vector2 = to_local(_rig.command_hand())
	var target := Vector2(_sam.position.x, FLOOR - 39.0)
	var marker := hand.lerp(target, 0.86)
	draw_dashed_line(hand, marker, Color(BLUE, command * 0.5), 1.5, 10.0, true, true)
	var pulse := fposmod((_elapsed - SNAP_COMMAND_TIME) * 2.5, 1.0)
	var packet := hand.lerp(marker, pulse)
	draw_line(packet - Vector2(5, 0), packet + Vector2(5, 0), Color("#d2f8ff", command), 2.5, true)

func _draw_echo_strike(x: float, age: float, direction: float, opacity: float, striking: bool) -> void:
	var ground := Vector2(x, FLOOR)
	var zone := Rect2(ground - Vector2(SNAP_WIDTH, SNAP_HEIGHT), Vector2(SNAP_WIDTH * 2, SNAP_HEIGHT))
	draw_rect(zone, Color(RED, opacity * (0.28 if striking else 0.12)))
	draw_rect(zone, Color(RED, opacity * 0.96), false, 1.5)
	if not striking:
		var progress := smoothstep(SNAP_TRACK_TIME, SNAP_IMPACT, age)
		draw_line(zone.position, zone.position + Vector2(zone.size.x * progress, 0), HOT, 2, true)
		return
	var sweep := 1.0 if direction == 0.0 else direction
	for trail in range(3):
		var points := PackedVector2Array()
		for i in range(22):
			var t := float(i) / 21.0
			points.append(ground + Vector2(lerpf(-SNAP_WIDTH, SNAP_WIDTH, t) * sweep,
				-SNAP_HEIGHT * sin(t * PI * 0.83) + trail * 7.0))
		_glow_line(points, RED, opacity * (1.0 - trail * 0.23), 3.1)

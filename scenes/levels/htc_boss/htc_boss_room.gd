extends Node2D

enum Move { WAVE, FOCUS, RAM, PUNCH }
enum Stage { RECOVER, CHARGE, ACTIVE, DEFEATED }

const FLOOR := 590.0
const ARENA_LEFT := 1400.0
const ARENA_RIGHT := 2680.0
const HOME := 2080.0
const RAM_LEFT_EDGE := 1628.0
const RAM_RIGHT_EDGE := 2452.0
const BODY_HALF_WIDTH := 37.0
const HIT_IFRAME := 0.22
const OPENING_DELAY := 0.19
const OPENING_END := 0.84
const WAVE_HEIGHT := 60.0
const WAVE_WIDTH := 31.0
const WAVE_SPEED := 545.0
const RAM_SPEED := 920.0
const CHASE_SPEED := 220.0
const CHASE_STOP := 105.0
const PUNCH_TRIGGER := 180.0
const PUNCH_HALF_WIDTH := 74.0
const PUNCH_HEIGHT := 62.0
const PUNCH_COOLDOWN := 2.8
const FOCUS_WIDTH := 48.0
const PHASE_THRESHOLD := 0.6
const PHASE_ONE_PATTERN := [Move.WAVE, Move.FOCUS]
const PHASE_TWO_PATTERN := [Move.RAM, Move.WAVE, Move.FOCUS, Move.RAM, Move.FOCUS]

const RED := Color("#ff6845")
const HOT := Color("#fff0d2")
const BLUE := Color("#91c8ff")
const WAVE_COLOR := Color("#ffc65e")
const WAVE_HEAT := Color("#ff612e")
const WAVE_CORE := Color("#fff5d8")
const OPEN_COLOR := Color("#94ffd8")

const BOSS_KEY := "r03_htc_one_m7"
const KienDialogue := preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const KIEN_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")

@export var room_id := "Hanoi_R03_HTC"
@export var room_title := "R03-B — KHO LINH KIỆN HTC M7"
@export var camera_bounds := Rect2(0, 0, 2680, 720)

@export_group("💬 Lời thoại Sự kiện Camera & Boss HTC One M7")
@export var m7_speaker_name: String = "HTC One M7"
@export_multiline var m7_camera_line: String = "Cameraaaaa của ta.....Camera của ta.....Đừng hòng lấy Camera của ta....."
@export var kcc_speaker_name: String = "Kiên Cún Con"
@export_multiline var kcc_intro_lines: PackedStringArray = PackedStringArray([
	"Sao HTC One M7 lại ở đây? Nó đang tìm các linh kiện bỏ đi của Samsung để tự nâng cấp mình sao? Cẩn thận nhé Sam, nó khá nguy hiểm đó"
])
@export var kcc_portrait: Texture2D = KIEN_PORTRAIT

@export var maximum_health := 48
var health: int = 48
var current_phase := 1
var _move := Move.WAVE
var _stage := Stage.RECOVER
var _elapsed := 0.0
var _duration := 1.0
var _clock := 0.0
var _step := 0
var _flash := 0.0
var _iframe_timer := 0.0
var _origin := HOME
var _target := HOME
var _hit := false
var _hits_left := 0
var _sam_side := -1.0
var _block_flash := 0.0
var _block_point := Vector2.ZERO
var _ram_direction := -1.0
var _previous_foot := Vector2.ZERO
var _punch_cooldown := 0.0
var _punch_side := -1.0
var _walk_clock := 0.0
var _walking := false

var _boss_active := false
var _intro_playing := false

var _sam: CharacterBody2D
var _body: CollisionShape2D
@onready var _boss: Node2D = $Boss
@onready var _rig = $Boss/Rig
@onready var _hurtbox: Area2D = $Boss/Hurtbox
@onready var _camera_pickup: Area2D = get_node_or_null("CameraPickup")
@onready var _arena_gate_col: CollisionShape2D = get_node_or_null("Terrain/ArenaLeftGate/CollisionShape2D")
@onready var _portal_to_r03: Area2D = get_node_or_null("Portals/Portal_To_R03")


func _ready() -> void:
	if not Engine.is_editor_hint() and get_parent() == get_tree().root:
		call_deferred("_launch_standalone_preview")
		return
	_resolve_shared_sam()
	if is_instance_valid(_camera_pickup):
		if _is_boss_defeated():
			_camera_pickup.visible = false
			_camera_pickup.set_deferred("monitoring", false)
		elif _camera_pickup.has_signal("triggered"):
			_camera_pickup.connect("triggered", _on_camera_pickup_triggered)
	if is_instance_valid(_sam) and not _sam.respawned.is_connected(_reset_encounter):
		_sam.respawned.connect(_reset_encounter)
	_reset_encounter()
	if not Engine.is_editor_hint():
		load("res://scenes/vfx/boss_feedback.gd").attach(self)


func _launch_standalone_preview() -> void:
	if not is_inside_tree() or get_parent() != get_tree().root:
		return
	get_tree().set_meta("opening_start_room", room_id)
	if not scene_file_path.is_empty():
		get_tree().set_meta("opening_start_scene", scene_file_path)
	get_tree().change_scene_to_file("res://scenes/main/main.tscn")


func _resolve_shared_sam() -> void:
	var wc := get_tree().get_first_node_in_group("world_controller")
	if wc != null:
		_sam = wc.get("player") as CharacterBody2D
	if not is_instance_valid(_sam):
		_sam = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(_sam):
		_body = _sam.get_node_or_null("CollisionShape2D") as CollisionShape2D


func _exit_tree() -> void:
	if is_instance_valid(_sam) and _sam.respawned.is_connected(_reset_encounter):
		_sam.respawned.disconnect(_reset_encounter)


func _is_boss_defeated() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return false
	var defeated = gm.get("defeated_bosses")
	return (defeated is Dictionary and bool(defeated.get(BOSS_KEY, false))) or bool(gm.get_meta(BOSS_KEY, false))


func get_boss_title() -> String:
	return "HTC ONE M7  /  KHO LINH KIỆN"


func get_boss_phase_threshold() -> float:
	return PHASE_THRESHOLD


func _set_arena_locked(locked: bool) -> void:
	if is_instance_valid(_arena_gate_col):
		_arena_gate_col.set_deferred("disabled", not locked)
	if is_instance_valid(_portal_to_r03):
		_portal_to_r03.set_deferred("monitoring", not locked)


func _reset_encounter() -> void:
	if not is_instance_valid(_sam):
		_resolve_shared_sam()
	_intro_playing = false
	_boss_active = false
	if is_in_group("bosses"):
		remove_from_group("bosses")
	_set_arena_locked(false)

	if _is_boss_defeated():
		health = 0
		_enter(Stage.DEFEATED, 1.85)
		_elapsed = _duration
		_boss.visible = false
		_boss.position = Vector2(HOME, FLOOR)
		_hurtbox.set_deferred("monitorable", false)
		if is_instance_valid(_camera_pickup):
			_camera_pickup.visible = false
			_camera_pickup.set_deferred("monitoring", false)
		return

	health = maximum_health
	current_phase = 1
	_step = 0
	_flash = 0.0
	_iframe_timer = 0.0
	_block_flash = 0.0
	_punch_cooldown = 0.0
	_walk_clock = 0.0
	_walking = false
	if is_instance_valid(_rig) and _rig.has_method("reset_death_shatter"):
		_rig.call("reset_death_shatter")
	_boss.visible = false
	_boss.position = Vector2(HOME, FLOOR)
	_boss.reset_physics_interpolation()
	if is_instance_valid(_sam):
		_sam_side = -1.0 if _sam.position.x <= HOME else 1.0
	if is_instance_valid(_body):
		_previous_foot = _foot()
	_hurtbox.set_deferred("monitorable", false)
	$Boss/ImpactSound.stop()
	_enter(Stage.RECOVER, 1.1)
	_hits_left = 0

	# Re-arm the Camera relic if Sam died during the boss fight
	if is_instance_valid(_camera_pickup):
		_camera_pickup.set("_collected", false)
		_camera_pickup.visible = true
		_camera_pickup.set_deferred("monitoring", true)


func _on_camera_pickup_triggered(_player_body: Node2D) -> void:
	if _intro_playing or _boss_active or _is_boss_defeated():
		return
	_intro_playing = true
	_play_camera_ambush_sequence.call_deferred()


func _play_camera_ambush_sequence() -> void:
	if not is_inside_tree():
		_intro_playing = false
		return
	if not is_instance_valid(_sam):
		_resolve_shared_sam()
	var gm := get_node_or_null("/root/GameManager")
	var prev_pause := get_tree().paused
	get_tree().paused = true
	if gm != null and gm.has_method("isolate_menu_input"):
		gm.call("isolate_menu_input", _sam)

	# 1. Text box from HTC One M7
	var m7_box := KienDialogue.new()
	add_child(m7_box)
	m7_box.open_dialogue(
		m7_speaker_name,
		PackedStringArray([m7_camera_line]),
		null,
		_sam,
		true,
		{"show_portrait": false}
	)
	m7_box.previous_pause = true
	await m7_box.closed

	# 2. Boss M7 drops down from the sky into the arena
	_boss.visible = true
	_boss.position = Vector2(HOME, -180.0)
	_boss.reset_physics_interpolation()
	var drop_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	drop_tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop_tw.tween_property(_boss, "position:y", FLOOR, 0.46)
	await drop_tw.finished

	$Boss/ImpactSound.play()
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 13.0, 0.30)

	var settle_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	settle_tw.tween_interval(0.28)
	await settle_tw.finished

	# 3. Kiên Cún Con warning text box (always full official name "Kiên Cún Con")
	var kcc_box := KienDialogue.new()
	add_child(kcc_box)
	kcc_box.open_dialogue(
		"Kiên Cún Con",
		kcc_intro_lines,
		kcc_portrait if kcc_portrait != null else KIEN_PORTRAIT,
		_sam,
		false
	)
	kcc_box.previous_pause = prev_pause
	await kcc_box.closed

	# 4. Begin boss fight (now show boss health bar on HUD)
	get_tree().paused = prev_pause
	_boss_active = true
	_intro_playing = false
	if not is_in_group("bosses"):
		add_to_group("bosses")
	_set_arena_locked(true)
	_hurtbox.set_deferred("monitorable", true)
	if is_instance_valid(_sam):
		_sam_side = -1.0 if _sam.position.x <= HOME else 1.0
	if is_instance_valid(_body):
		_previous_foot = _foot()
	_enter(Stage.RECOVER, 0.9)
	if gm != null and gm.has_method("set_zone_bgm"):
		gm.call("set_zone_bgm", "BOSS")
	if gm != null and gm.has_method("isolate_menu_input"):
		gm.call("isolate_menu_input", _sam)


func _can_hit_boss() -> bool:
	return _boss_active and health > 0 and _stage != Stage.DEFEATED and _iframe_timer <= 0.0


func receive_hit(damage: int, _direction: Vector2, _point: Vector2) -> bool:
	if not _boss_active or health <= 0 or _stage == Stage.DEFEATED or (is_instance_valid(_sam) and _sam.is_dead) or damage <= 0:
		return false
	if _iframe_timer > 0.0:
		return false
	_iframe_timer = HIT_IFRAME
	health = maxi(0, health - damage)
	_flash = 0.16
	if health == 0:
		_boss_active = false
		if is_in_group("bosses"):
			remove_from_group("bosses")
		_hurtbox.set_deferred("monitorable", false)
		_enter(Stage.DEFEATED, 1.85)
		_set_arena_locked(false)
		if is_instance_valid(_rig) and _rig.has_method("trigger_death_shatter"):
			_rig.call("trigger_death_shatter")
		$Boss/ImpactSound.play()
		var cam := get_tree().get_first_node_in_group("camera_rig")
		if cam != null and cam.has_method("trigger_impulse"):
			cam.call("trigger_impulse", 16.0, 0.42)
		var gm := get_node_or_null("/root/GameManager")
		if gm != null:
			if gm.get("defeated_bosses") is Dictionary:
				gm.get("defeated_bosses")[BOSS_KEY] = true
			if gm.has_method("set_zone_bgm"):
				gm.call("set_zone_bgm", "R03")
	elif current_phase == 1 and float(health) / maximum_health < PHASE_THRESHOLD:
		current_phase = 2
		_step = 0
	return true


func _enter(stage: Stage, duration: float) -> void:
	_stage = stage
	_duration = duration
	_elapsed = 0.0
	_hit = false
	_hits_left = 2 if stage == Stage.RECOVER else 0


func _start_attack() -> void:
	if _close_to_sam():
		_start_punch()
		return
	var pattern := PHASE_TWO_PATTERN if current_phase == 2 else PHASE_ONE_PATTERN
	_move = pattern[_step % pattern.size()]
	_step += 1
	_origin = _boss.position.x
	match _move:
		Move.WAVE:
			_enter(Stage.CHARGE, 0.86)
		Move.FOCUS:
			_target = clampf(_sam.position.x, ARENA_LEFT + 45.0, ARENA_RIGHT - 45.0)
			_enter(Stage.CHARGE, 0.82)
		Move.RAM:
			_ram_direction = -1.0 if _sam.position.x < _origin else 1.0
			_target = RAM_LEFT_EDGE if _ram_direction < 0.0 else RAM_RIGHT_EDGE
			if absf(_target - _origin) < 1.0:
				_move = Move.FOCUS
				_target = clampf(_sam.position.x, ARENA_LEFT + 45.0, ARENA_RIGHT - 45.0)
				_enter(Stage.CHARGE, 0.82)
			else:
				_enter(Stage.CHARGE, 0.95)


func _close_to_sam() -> bool:
	return _punch_cooldown <= 0.0 and absf(_sam.position.x - _boss.position.x) <= PUNCH_TRIGGER and _foot().y >= FLOOR - 90.0


func _start_punch() -> void:
	_move = Move.PUNCH
	_origin = _boss.position.x
	_punch_side = -1.0 if _sam.position.x < _origin else 1.0
	_target = clampf(_origin + _punch_side * 125.0, ARENA_LEFT + 60.0, ARENA_RIGHT - 60.0)
	_punch_cooldown = PUNCH_COOLDOWN
	_enter(Stage.CHARGE, 0.64)


func _chase_sam(delta: float, pace: float = 1.0) -> void:
	var gap: float = _sam.position.x - _boss.position.x
	if absf(gap) <= CHASE_STOP:
		return
	var speed := CHASE_SPEED * (1.22 if current_phase == 2 else 1.0) * pace
	var advance := minf(absf(gap) - CHASE_STOP, speed * delta)
	var next := clampf(_boss.position.x + signf(gap) * advance, RAM_LEFT_EDGE, RAM_RIGHT_EDGE)
	_walking = not is_equal_approx(next, _boss.position.x)
	_boss.position.x = next
	if _walking:
		_walk_clock += delta * clampf(pace, 0.55, 1.35)


func _foot() -> Vector2:
	if not is_instance_valid(_body):
		return Vector2.ZERO
	var half := (_body.shape as RectangleShape2D).size * 0.5
	return to_local(_body.to_global(Vector2(0, half.y)))


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_sam):
		_resolve_shared_sam()
	if _stage == Stage.DEFEATED and _boss.visible:
		_elapsed = minf(_duration, _elapsed + delta)
		_flash = maxf(0.0, _flash - delta)
		if _elapsed >= _duration and (not is_instance_valid(_rig) or not _rig.has_method("is_shatter_active") or not bool(_rig.call("is_shatter_active"))):
			_boss.visible = false
		return
	if not _boss_active or not is_instance_valid(_sam) or _sam.is_dead or _intro_playing:
		return
	var previous := _elapsed
	var previous_x := _boss.position.x
	_elapsed = minf(_duration, _elapsed + delta)
	_flash = maxf(0.0, _flash - delta)
	_iframe_timer = maxf(0.0, _iframe_timer - delta)
	_block_flash = maxf(0.0, _block_flash - delta)
	_punch_cooldown = maxf(0.0, _punch_cooldown - delta)
	_walking = false
	match _stage:
		Stage.RECOVER:
			if _elapsed >= OPENING_DELAY and _elapsed < OPENING_END:
				_chase_sam(delta, 0.28)
			if _elapsed >= OPENING_END:
				_chase_sam(delta)
				if _close_to_sam():
					_start_punch()
			if _elapsed >= _duration:
				_start_attack()
		Stage.CHARGE:
			if _elapsed >= _duration:
				match _move:
					Move.WAVE:
						var reach := maxf(_origin - (ARENA_LEFT + 36.0), (ARENA_RIGHT - 36.0) - _origin)
						_enter(Stage.ACTIVE, (reach + WAVE_WIDTH) / WAVE_SPEED)
						$Boss/ImpactSound.play()
					Move.FOCUS:
						_enter(Stage.ACTIVE, 0.34)
					Move.RAM:
						_enter(Stage.ACTIVE, absf(_target - _origin) / RAM_SPEED)
					Move.PUNCH:
						_enter(Stage.ACTIVE, 0.32)
						$Boss/ImpactSound.play()
		Stage.ACTIVE:
			_resolve_attack(previous, previous_x)
			if _move == Move.WAVE and _elapsed > 0.40:
				_chase_sam(delta)
			if _elapsed >= _duration:
				_enter(Stage.RECOVER, 1.18 if current_phase == 2 else 1.30)
	_separate_bodies()
	_previous_foot = _foot()


func _resolve_attack(previous: float, previous_x: float) -> void:
	if _move == Move.RAM:
		_boss.position.x = lerpf(_origin, _target, _elapsed / _duration)
	if _hit:
		return
	var foot := _foot()
	var half := (_body.shape as RectangleShape2D).size * 0.5
	match _move:
		Move.WAVE:
			var old_radius := previous * WAVE_SPEED
			var radius := _elapsed * WAVE_SPEED
			if foot.y < FLOOR - WAVE_HEIGHT:
				return
			for side in [-1.0, 1.0]:
				var old_gap: float = _previous_foot.x - (_origin + side * old_radius)
				var gap: float = foot.x - (_origin + side * radius)
				if minf(old_gap, gap) <= WAVE_WIDTH + half.x and maxf(old_gap, gap) >= -WAVE_WIDTH - half.x:
					_damage_sam(_origin)
					return
		Move.FOCUS:
			if _elapsed <= 0.17 and absf(foot.x - _target) <= FOCUS_WIDTH + half.x:
				_damage_sam(_target)
		Move.RAM:
			var old_gap := _previous_foot.x - previous_x
			var gap := foot.x - _boss.position.x
			if foot.y >= FLOOR - 66.0 and minf(old_gap, gap) <= BODY_HALF_WIDTH + half.x and maxf(old_gap, gap) >= -BODY_HALF_WIDTH - half.x:
				_damage_sam(_boss.position.x)
		Move.PUNCH:
			if _elapsed <= 0.16 and foot.y >= FLOOR - PUNCH_HEIGHT and absf(foot.x - _target) <= PUNCH_HALF_WIDTH + half.x:
				_damage_sam(_origin)


func _damage_sam(source_x: float) -> void:
	_hit = true
	_sam.take_damage(1, to_global(Vector2(source_x, FLOOR - 26)), false)


func _separate_bodies() -> void:
	if not _boss_active or _stage == Stage.DEFEATED or not is_instance_valid(_body):
		return
	var foot := _foot()
	var gap := foot.x - _boss.position.x
	var clearance := BODY_HALF_WIDTH + 10.0
	var body_height := 66.0 if _move == Move.RAM and _stage == Stage.ACTIVE else 282.0
	var top: float = _body.global_position.y - (_body.shape as RectangleShape2D).size.y * 0.5
	if absf(gap) >= clearance or foot.y <= FLOOR - body_height or top >= FLOOR:
		if absf(gap) > 1.0:
			_sam_side = signf(gap)
		return
	_sam.position.x += _sam_side * clearance - gap
	if _sam.velocity.x * _sam_side < 0.0:
		_sam.velocity.x = 0.0


func _process(delta: float) -> void:
	_clock += delta
	if _boss.visible:
		var face_left: bool = is_instance_valid(_sam) and _sam.position.x < _boss.position.x
		if _move == Move.RAM and _stage in [Stage.CHARGE, Stage.ACTIVE]:
			face_left = _ram_direction < 0.0
		if _move == Move.PUNCH and _stage in [Stage.CHARGE, Stage.ACTIVE]:
			face_left = _punch_side < 0.0
		_rig.animate(_move, _stage, _elapsed, _duration, face_left, _flash / 0.16, false, _walking, _walk_clock)
	queue_redraw()


func _draw() -> void:
	# Arena left barrier glow while boss is active
	if _boss_active:
		var b_alpha := 0.55 + 0.25 * sin(_clock * 8.0)
		draw_line(Vector2(1384, 20), Vector2(1384, 590), Color(0.95, 0.28, 0.36, b_alpha), 4.0)

	if _stage == Stage.DEFEATED or not _boss_active:
		return

	if _block_flash > 0.0:
		var alpha := _block_flash / 0.18
		for i in range(8):
			var ray := Vector2.from_angle(i * TAU / 8.0)
			draw_line(_block_point + ray * 4, _block_point + ray * (25 - alpha * 14), Color(BLUE, alpha), 2, true)
	if _stage == Stage.RECOVER:
		return
	match _move:
		Move.WAVE:
			_draw_wave()
		Move.FOCUS:
			_draw_focus()
		Move.RAM:
			_draw_ram()
		Move.PUNCH:
			_draw_punch()


func _draw_punch() -> void:
	var ground := Vector2(_target, FLOOR)
	var zone := Rect2(ground - Vector2(PUNCH_HALF_WIDTH, PUNCH_HEIGHT), Vector2(PUNCH_HALF_WIDTH * 2, PUNCH_HEIGHT))
	var windup := _stage == Stage.CHARGE
	var progress := _elapsed / _duration
	if windup:
		var hand := to_local(_rig.punch_hand())
		var pulse := 0.6 + 0.4 * sin(_clock * 31.0)
		var tint := Color("#bba8ff")
		for i in range(12):
			var angle := i * TAU / 12.0 + _clock * 2.2
			var ray := Vector2.from_angle(angle)
			var distance := lerpf(35.0, 10.0, progress) + (i % 3) * 3.0
			draw_line(hand + ray * distance, hand + ray * (distance + 5.0 + progress * 7.0),
				Color(tint, 0.45 + pulse * progress * 0.45), 2.0, true)
		draw_circle(hand, 5.0 + progress * 6.0, Color(tint, progress * 0.3), true, -1, true)
		draw_circle(hand, 2.0 + progress * 3.0, Color("#f6edff", progress * 0.85), true, -1, true)
		for side in [-1.0, 1.0]:
			var corner := ground + Vector2(side * PUNCH_HALF_WIDTH, -2)
			var mark := PackedVector2Array([corner - Vector2(0, 10), corner,
				corner - Vector2(side * 16, 0)])
			draw_polyline(mark, Color(tint, 0.45 + pulse * 0.4), 2.0, true)
		for i in range(7):
			var t := fposmod(_clock * 1.5 + i * 0.143, 1.0)
			var x := _target + (i - 3) * 17.0
			var y := FLOOR - 6.0 - t * 43.0
			draw_line(Vector2(x, y), Vector2(x, y - 4.0), Color(tint, sin(PI * t) * progress * 0.72), 1.5, true)
		return
	var life := 1.0 - progress
	draw_rect(zone, Color(RED, life * 0.13))
	for i in range(13):
		var offset := float(i - 6)
		var base := ground + Vector2(offset * 9.0, 0)
		var tip := base + Vector2(offset * 5.0 * progress, -(19 + i * 17 % 39) * sin(PI * progress))
		draw_line(base, tip, Color(WAVE_COLOR, life), 2.5, true)
	var fracture := PackedVector2Array([ground - Vector2(72, 0), ground - Vector2(43, 7),
		ground - Vector2(25, 1), ground - Vector2(7, 8), ground + Vector2(22, -2),
		ground + Vector2(47, -7), ground + Vector2(72, 0)])
	_glow_line(fracture, RED, life, 2.5)


func _draw_ram() -> void:
	var windup := _stage == Stage.CHARGE
	var alpha := 0.35 + 0.25 * sin(_clock * 24.0)
	var left := minf(_origin, _target) - BODY_HALF_WIDTH
	var right := maxf(_origin, _target) + BODY_HALF_WIDTH
	if windup:
		draw_rect(Rect2(left, FLOOR - 66, right - left, 66), Color(RED, 0.06))
		draw_dashed_line(Vector2(left, FLOOR - 66), Vector2(right, FLOOR - 66), Color(RED, alpha), 1.8, 14)
		for i in range(7):
			var x := lerpf(_origin, _target, float(i) / 6.0)
			draw_line(Vector2(x - 8, FLOOR - 3), Vector2(x + 8, FLOOR - 3), Color(HOT, alpha), 2, true)
	else:
		for i in range(16):
			var t := fposmod(_elapsed * 3.3 + i * 0.17, 1.0)
			var p := _boss.position + Vector2(-_ram_direction * (30 + t * 130), -8 - i % 5 * 13)
			draw_line(p, p - Vector2(_ram_direction * 23, 0), Color(HOT, (1 - t) * 0.55), 2, true)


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
		if x >= ARENA_LEFT - 35.0 and x <= ARENA_RIGHT + 35.0:
			_draw_sonic_front(Vector2(x, FLOOR), direction)


func _draw_wave_charge(progress: float) -> void:
	var energy := smoothstep(0.0, 0.8, progress)
	for side in [-1.0, 1.0]:
		var center := Vector2(_origin + side * 79, FLOOR - 1)
		for band in range(3):
			var points := PackedVector2Array()
			for i in range(29):
				var t := float(i) / 28.0
				points.append(center + Vector2(lerpf(-50, 50, t), -sin(t * PI) * (7 + band * 5) * energy))
			draw_polyline(points, Color(WAVE_COLOR, energy * (0.7 - band * 0.17)), 1.6, true)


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

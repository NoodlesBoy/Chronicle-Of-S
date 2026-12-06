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

const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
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

@export_range(0.0, 1.2, 0.05) var refuge_light_gain := 1.0
@export var maximum_health := 48
var health: int = 48
var current_phase := 1
var _move := Move.WAVE
var _stage := Stage.RECOVER
var _elapsed := 0.0
var _duration := 1.0
var _clock := 0.0
var _phase_fx_at := -10.0
var _punch_vfx: Node2D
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
var _landing_vfx_progress := 1.0
var _lock_vfx_at := -1.0
var _release_vfx_at := -1.0
var _shutdown_at := Vector2.ZERO

var _sam: CharacterBody2D
var _body: CollisionShape2D
@onready var _refuges: Array[Node2D] = [get_node_or_null("Terrain/WestRefuge"), get_node_or_null("Terrain/EastRefuge")]
@onready var _soft_glow := PARTICLES.soft_texture()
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
	_punch_vfx = Node2D.new()
	_punch_vfx.name = "M7PunchVFX"
	_punch_vfx.z_index = 2
	_punch_vfx.draw.connect(_draw_punch_detail)
	add_child(_punch_vfx)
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
		preload("res://scenes/vfx/boss_feedback.gd").attach(self)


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
	_landing_vfx_progress = 1.0
	_lock_vfx_at = -1.0
	_release_vfx_at = -1.0
	queue_redraw()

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
	_phase_fx_at = -10.0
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
	_set_landing_vfx_progress(0.0)
	settle_tw.tween_method(_set_landing_vfx_progress, 0.0, 1.0, 0.28)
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
	_lock_vfx_at = _clock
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
		_release_vfx_at = _clock
		_shutdown_at = _boss.position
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
		_phase_fx_at = _clock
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
	if _punch_vfx != null:
		_punch_vfx.queue_redraw()
	queue_redraw()


func _set_landing_vfx_progress(progress: float) -> void:
	_landing_vfx_progress = progress
	queue_redraw()


func _draw() -> void:
	_draw_arena_transition()
	_draw_shutdown()

	if _stage == Stage.DEFEATED or not _boss_active:
		return

	_draw_arena_response()
	_draw_refuge_lights()
	if _block_flash > 0.0:
		var alpha := _block_flash / 0.18
		VFX_ART.draw_parry_star(self, _block_point, lerpf(36.0, 68.0, 1.0 - alpha), 0.18, BLUE.lightened(0.35), alpha * 0.92)
		VFX_ART.draw_emp_ring(self, _block_point, lerpf(12.0, 32.0, 1.0 - alpha), 0.0, BLUE, alpha * 0.72)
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


func _draw_arena_transition() -> void:
	if _intro_playing and _landing_vfx_progress < 1.0:
		var reach := lerpf(18.0, 148.0, ease(_landing_vfx_progress, 0.32))
		var alpha := 1.0 - _landing_vfx_progress
		var impact := _boss.position + Vector2(0.0, -3.0)
		_draw_spill(impact, Vector2(reach * 2.0, 24.0), WAVE_CORE, alpha * 0.72)
		for side in [-1.0, 1.0]:
			var front := impact + Vector2(reach * side, 0.0)
			draw_line(front - Vector2(side * 22.0, 0.0), front, Color(HOT, alpha), 2.5, true)

	if not is_instance_valid(_arena_gate_col) or not _arena_gate_col.shape is RectangleShape2D:
		return
	var half := (_arena_gate_col.shape as RectangleShape2D).size * 0.5
	var gate := to_local(_arena_gate_col.global_position)
	var top := Vector2(gate.x, maxf(20.0, gate.y - half.y))
	var sill := Vector2(gate.x, minf(FLOOR, gate.y + half.y) - 2.0)
	if _boss_active:
		_draw_arena_lock(top, sill)
	elif _stage == Stage.DEFEATED:
		_draw_arena_release(top, sill)


func _draw_arena_lock(top: Vector2, sill: Vector2) -> void:
	var lock_color := Color("#ff7773")
	var sweep := clampf((_clock - _lock_vfx_at) / 0.44, 0.0, 1.0)
	var head := top.lerp(sill, ease(sweep, 1.9))
	var flash := 1.0 - sweep
	var strength := 0.56 + 0.12 * sin(_clock * 6.0)
	if sweep > 0.0:
		draw_line(top, head, Color(lock_color, 0.24), 12.0, true)
		draw_line(top, head, Color(lock_color, strength), 3.2, true)
	if flash > 0.0:
		_draw_spill(head, Vector2(86.0, 57.0), lock_color, 0.68)
		draw_line(head + Vector2(-9.0, 0.0), head + Vector2(9.0, 0.0), HOT, 3.0, true)
	_draw_spill(sill, Vector2(122.0, 28.0), lock_color, 0.25 * sweep)


func _draw_arena_release(top: Vector2, sill: Vector2) -> void:
	# These idle contact lights also describe a room restored from its existing defeat flag.
	_draw_spill(sill + Vector2(0.0, -5.0), Vector2(136.0, 27.0), OPEN_COLOR, 0.36)
	for side in [-1.0, 1.0]:
		var contact := sill + Vector2(side * 11.0, -5.0)
		var ledge := contact + Vector2(side * 14.0, 0.0)
		var points := PackedVector2Array([contact, ledge, ledge + Vector2(side * 7.0, -6.0)])
		draw_polyline(points, Color(OPEN_COLOR, 0.29), 6.0, true)
		draw_polyline(points, Color(OPEN_COLOR.lightened(0.45), 0.83), 2.2, true)
	if _release_vfx_at < 0.0:
		return
	var age := _clock - _release_vfx_at
	if age < 0.28:
		var retreat := smoothstep(0.0, 0.28, age)
		var head := top.lerp(sill, retreat)
		draw_line(head, sill, Color(RED, (1.0 - retreat) * 0.74), 3.0, true)
		_draw_spill(head, Vector2(57.0, 34.0), OPEN_COLOR, (1.0 - retreat) * 0.75)
	elif age < 0.83:
		var spill := (age - 0.28) / 0.55
		var cursor := sill + Vector2(lerpf(-10.0, -176.0, ease(spill, 0.42)), -3.0)
		draw_line(cursor + Vector2(30.0, 0.0), cursor, Color(OPEN_COLOR, 0.75 * (1.0 - spill)), 3.0, true)
		_draw_spill(cursor, Vector2(74.0, 23.0), OPEN_COLOR, 0.67 * (1.0 - spill))


func _draw_arena_response() -> void:
	var phase_age := _clock - _phase_fx_at
	var relay := 1.0 - smoothstep(0.04, 0.90, phase_age)
	var tint := Color("#e98068") if current_phase == 2 else Color("#6590b7")
	if phase_age >= 0.0 and phase_age < 0.74:
		var contact := _boss.position - Vector2(0.0, 4.0)
		var short_flash := smoothstep(0.018, 0.10, phase_age) * (1.0 - smoothstep(0.20, 0.74, phase_age))
		_draw_spill(contact, Vector2(188.0 + phase_age * 200.0, 35.0), WAVE_HEAT, short_flash * 0.59)
		for side in [-1.0, 1.0]:
			var tip := contact + Vector2(side * (24.0 + phase_age * 264.0), 0.0)
			draw_polyline_colors(PackedVector2Array([tip - Vector2(side * 51.0, 0.0), tip]),
				PackedColorArray([Color(RED, 0.0), Color(WAVE_CORE, short_flash * 0.78)]), 2.45, true)
	var baseline := 0.25 if current_phase == 2 else 0.14
	for side in [-1.0, 1.0]:
		var edge := ARENA_LEFT + 13.0 if side < 0.0 else ARENA_RIGHT - 13.0
		var strength := baseline + relay * 0.43
		if _move == Move.WAVE and _stage == Stage.ACTIVE:
			var arrival: float = (absf(edge - _origin) - 24.0) / WAVE_SPEED
			var elapsed := _elapsed - arrival
			strength = minf(0.94, strength + 0.78 * smoothstep(0.0, 0.045, elapsed) * (1.0 - smoothstep(0.052, 0.21, elapsed)))
		# A soft spill sits on the existing end bulkhead and reflects at its base.
		_draw_spill(Vector2(edge, FLOOR - 107.0), Vector2(152.0, 225.0), tint, strength * 0.70)
		_draw_spill(Vector2(edge + side * -25.0, FLOOR - 4.0), Vector2(202.0, 22.0), tint, strength)
		if strength > 0.41:
			var age := clampf(phase_age / 0.90, 0.0, 1.0)
			for index in 3:
				var tail := Vector2(edge - side * (8 + index * 7), FLOOR - 169.0 + index * 15 + age * age * 106)
				draw_line(tail, tail + Vector2(side * -4.0, 9.0 + age * 6.0), Color(tint.lightened(0.4), (strength - 0.41) * 0.62), 1.2, true)
	var center := (ARENA_LEFT + ARENA_RIGHT) * 0.5
	_draw_spill(Vector2(center, 53.0), Vector2(830.0, 174.0), tint, baseline + relay * 0.53)
	if relay > 0.001:
		# The phase pulse runs along the existing ceiling seam and falls away before the next tell.
		for side in [-1.0, 1.0]:
			var head: float = center + side * minf(598.0, phase_age * 1050.0)
			var tail := lerpf(head, center, 0.20)
			draw_polyline_colors(PackedVector2Array([Vector2(tail, 24.0), Vector2(head, 24.0)]),
				PackedColorArray([Color(tint, 0.0), Color(tint.lightened(0.48), relay * 0.85)]), 3.0, true)


func _draw_shutdown() -> void:
	if _stage != Stage.DEFEATED or _release_vfx_at < 0.0:
		return
	var age := _clock - _release_vfx_at
	if age >= 0.86:
		return
	# The rig owns shattering. Light falls to its feet and fades into the real floor.
	var flash := 1.0 - smoothstep(0.018, 0.15, age)
	var drift := 1.0 - smoothstep(0.18, 0.86, age)
	_draw_spill(_shutdown_at - Vector2(0.0, 88.0), Vector2(138.0, 209.0), WAVE_CORE, flash * 0.69)
	_draw_spill(_shutdown_at - Vector2(0.0, 4.0), Vector2(225.0 + age * 235.0, 35.0), WAVE_HEAT, drift * 0.63)
	for i in range(13):
		var lane := float(i - 6)
		var offset := Vector2(lane * (13.0 + age * 22.0), -64.0 - float(i * 23 % 95))
		var head := _shutdown_at + offset + Vector2(lane * age * 19.0, age * age * 530.0)
		if head.y >= _shutdown_at.y:
			continue
		var tail := head + Vector2(-lane * 1.7, -6.0 - age * 28.0)
		var glow := drift * (0.41 + flash * 0.56)
		var spark := WAVE_HEAT.lerp(WAVE_CORE, float(i % 5) / 4.0)
		draw_polyline_colors(PackedVector2Array([tail, tail.lerp(head, 0.72), head]),
			PackedColorArray([Color(spark, 0.0), Color(spark, glow * 0.82), Color(HOT, glow)]), 1.6, true)


func _draw_spill(center: Vector2, extent: Vector2, color: Color, strength: float, canvas: CanvasItem = null) -> void:
	var ink: CanvasItem = self if canvas == null else canvas
	ink.draw_texture_rect(_soft_glow, Rect2(center - extent * 0.5, extent), false, Color(color, strength))


func _draw_refuge_lights() -> void:
	if not _boss_active or _move != Move.WAVE or _stage not in [Stage.CHARGE, Stage.ACTIVE]:
		return
	var light := Color("#70eef9")
	for deck in _refuges:
		if not is_instance_valid(deck):
			continue
		var collider := deck.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collider == null or not collider.shape is RectangleShape2D:
			continue
		var half := (collider.shape as RectangleShape2D).size * 0.5
		var edge_left := to_local(collider.to_global(Vector2(-half.x + 6.0, -half.y - 1.0)))
		var edge_right := to_local(collider.to_global(Vector2(half.x - 6.0, -half.y - 1.0)))
		var middle := (edge_left + edge_right) * 0.5
		var is_charging := _stage == Stage.CHARGE
		var until_passed := absf(middle.x - _origin) + half.x + WAVE_WIDTH
		var passed := 1.0 - smoothstep(until_passed, until_passed + 44.0, _elapsed * WAVE_SPEED) if not is_charging else 1.0
		var rise := smoothstep(0.0, 0.18, _elapsed) if is_charging else 1.0
		var pulse := 0.64 + 0.36 * (0.5 + 0.5 * cos(_clock * 9.0))
		var clarity := pulse * rise * passed * refuge_light_gain
		if clarity <= 0.001:
			continue
		var span := edge_left.distance_to(edge_right)
		draw_texture_rect(_soft_glow, Rect2(middle - Vector2(span * 0.66, 27.0), Vector2(span * 1.32, 49.0)),
			false, Color(light, clarity * 0.56))
		draw_line(edge_left, edge_right, Color(light, clarity * 0.24), 4.8, true)
		draw_line(edge_left, edge_right, Color(light, clarity * 0.72), 1.45, true)
		var lead := fposmod(_clock * 0.74, 1.0)
		for index in range(5):
			var cursor := (float(index) + 0.5) / 5.0
			var led := edge_left.lerp(edge_right, cursor) + Vector2(0.0, -4.0)
			var glow := 0.38 + 0.62 * exp(-pow((cursor - lead) * 4.5, 2.0))
			draw_line(led - Vector2(5.0, 0.0), led + Vector2(5.0, 0.0), Color(light.lightened(0.46), clarity * glow), 2.1, true)


func _draw_punch() -> void:
	if _stage != Stage.CHARGE:
		return
	var ground := Vector2(_target, FLOOR)
	var violet := Color("#a89aff")
	var energy := smoothstep(0.08, 0.88, _elapsed / _duration)
	_draw_spill(ground - Vector2(0.0, 3.0), Vector2(143.0, 23.0), violet, 0.27 + energy * 0.36)
	for side in [-1.0, 1.0]:
		var edge := ground + Vector2(side * PUNCH_HALF_WIDTH, -2.0)
		var mark := PackedVector2Array([edge - Vector2(0.0, 11.0), edge, edge - Vector2(side * 18.0, 0.0)])
		draw_polyline(mark, Color(violet, 0.44 + energy * 0.48), 1.8, true)


func _draw_punch_detail() -> void:
	if not _boss_active or not _boss.visible or _move != Move.PUNCH or _stage not in [Stage.CHARGE, Stage.ACTIVE]:
		return
	var ink := _punch_vfx
	var violet := Color("#ad99ff")
	var progress := clampf(_elapsed / _duration, 0.0, 1.0)
	if _stage == Stage.CHARGE:
		var hand := to_local(_rig.punch_hand())
		var energy := smoothstep(0.08, 0.88, progress)
		_draw_spill(hand, Vector2(84.0, 74.0), violet, energy * 0.85, ink)
		VFX_ART.draw_emp_ring(ink, hand, lerpf(32.0, 14.0, energy), progress * 4.5, violet.lightened(0.28), energy * 0.88)
		VFX_ART.draw_parry_star(ink, hand, lerpf(24.0, 56.0, energy), progress * 2.2, violet.lightened(0.55), energy * 0.92)
		return

	var ground := Vector2(_target, FLOOR - 7.0)
	var flash := 1.0 - smoothstep(0.025, 0.18, _elapsed)
	var life := 1.0 - smoothstep(0.16, 1.0, progress)
	_draw_spill(ground - Vector2(0.0, 4.0), Vector2(172.0, 46.0), violet, flash * 0.85, ink)
	VFX_ART.draw_muzzle_blast(ink, ground, Vector2.UP, 96.0 * (0.7 + progress * 0.4), 118.0, violet.lightened(0.35), life * 0.92)
	VFX_ART.draw_emp_ring(ink, ground, lerpf(22.0, 78.0, progress), progress * 2.8, violet.lightened(0.45), life * 0.82)
	VFX_ART.draw_motion_frame(ink, ground + Vector2(64.0 * progress, -8.0), Vector2.RIGHT, 92.0, 48.0, 1, mini(3, int(progress * 4.0)), violet.lightened(0.3), life * 0.78)
	VFX_ART.draw_motion_frame(ink, ground + Vector2(-64.0 * progress, -8.0), Vector2.LEFT, 92.0, 48.0, 1, mini(3, int(progress * 4.0)), violet.lightened(0.3), life * 0.78)


func _draw_ram() -> void:
	var progress := clampf(_elapsed / _duration, 0.0, 1.0)
	var tint := Color("#ff9565")
	if _stage == Stage.CHARGE:
		var rise := smoothstep(0.06, 0.62, progress)
		var left := minf(_origin, _target) - BODY_HALF_WIDTH
		var right := maxf(_origin, _target) + BODY_HALF_WIDTH
		var mid := Vector2((left + right) * 0.5, FLOOR - 12.0)
		_draw_spill(mid, Vector2(right - left, 44.0), RED, 0.34 * rise)
		VFX_ART.draw_energy_beam(self, Vector2(left, FLOOR - 42.0), Vector2(right, FLOOR - 42.0), 10.0, RED.lightened(0.2), 0.38 * rise)
		for index in 6:
			var step := float(index + 1) / 7.0
			var head := Vector2(lerpf(_origin, _target, step), FLOOR - 16.0)
			var lead := exp(-pow((step - progress) * 4.2, 2.0))
			VFX_ART.draw_approved_cell(self, head, Vector2(_ram_direction, 0.0), 54.0, 28.0, 4, tint.lightened(0.28), (0.22 + lead * 0.68) * rise, true)
		return

	var wake := _boss.position - Vector2(_ram_direction * 125.0, 8.0)
	_draw_spill(wake, Vector2(268.0, 46.0), tint, 0.62)
	var nose := _boss.position + Vector2(_ram_direction * 54.0, -24.0)
	_draw_spill(nose, Vector2(150.0, 68.0), RED, 0.58)
	var frame := posmod(int(_elapsed * 22.0), 4)
	VFX_ART.draw_approved_cell(self, nose + Vector2(_ram_direction * 24.0, 0.0), Vector2(_ram_direction, 0.0), 128.0, 74.0, 4, HOT, 0.88)
	VFX_ART.draw_motion_frame(self, _boss.position - Vector2(_ram_direction * 34.0, 12.0), Vector2(-_ram_direction, 0.0), 165.0, 64.0, 0, frame, tint.lightened(0.22), 0.82)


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
	var energy := smoothstep(0.0, 0.88, progress)
	var base := Vector2(_origin, FLOOR - 10.0)
	_draw_spill(base, Vector2(370.0, 44.0), WAVE_HEAT, energy * 0.68)
	VFX_ART.draw_emp_ring(self, base, lerpf(96.0, 28.0, progress), progress * 3.0, WAVE_COLOR, energy * 0.72)
	for side in [-1.0, 1.0]:
		var frame := posmod(int(progress * 12.0), 4)
		VFX_ART.draw_motion_frame(self, base + Vector2(side * lerpf(160.0, 42.0, progress), -6.0), Vector2(-side, 0.0), 96.0, 42.0, 2, frame, WAVE_CORE, energy * 0.75)


func _draw_wave_impact() -> void:
	if _elapsed >= 0.36:
		return
	var t := clampf(_elapsed / 0.36, 0.0, 1.0)
	var ground := Vector2(_origin, FLOOR)
	var flash := 1.0 - smoothstep(0.01, 0.16, _elapsed)
	var fade := 1.0 - smoothstep(0.15, 1.0, t)
	var spill := Vector2(lerpf(116.0, 220.0, t), 28.0)
	draw_texture_rect(_soft_glow, Rect2(ground - spill * 0.5, spill), false, Color(WAVE_COLOR, flash * 0.56))
	VFX_ART.draw_muzzle_blast(self, ground, Vector2.UP, 92.0 * (0.75 + t * 0.4), 130.0, WAVE_CORE, fade * 0.85)
	for side in [-1.0, 1.0]:
		VFX_ART.draw_motion_frame(self, ground + Vector2(side * (42.0 + t * 88.0), -12.0), Vector2(side, 0.0), 115.0, 52.0, 0, mini(3, int(t * 4.0)), WAVE_COLOR, fade * 0.82)


func _draw_sonic_front(center: Vector2, direction: float) -> void:
	_draw_spill(center - Vector2(direction * 43.0, 4.0), Vector2(304.0, 42.0), WAVE_HEAT, 0.66)
	var dir_v := Vector2(direction, 0.0)
	var frame := posmod(int(_elapsed * 20.0), 4)
	# Painted golden-amber sonic blade crest + trailing floor shock dust (zero jagged polygon)
	VFX_ART.draw_approved_cell(self, center + Vector2(direction * 22.0, -WAVE_HEIGHT * 0.48), dir_v, 138.0, WAVE_HEIGHT * 1.45, 4, WAVE_CORE, 0.94)
	VFX_ART.draw_motion_frame(self, center + Vector2(direction * 14.0, -WAVE_HEIGHT * 0.42), dir_v, 168.0, WAVE_HEIGHT * 1.25, 2, frame, WAVE_COLOR, 0.88)
	VFX_ART.draw_motion_frame(self, center - Vector2(direction * 24.0, 16.0), dir_v, 142.0, 48.0, 0, frame, WAVE_HEAT.lightened(0.25), 0.72)
	VFX_ART.draw_optical_flare(self, center + Vector2(0.0, -4.0), Vector2(110.0, 26.0), 0.0, WAVE_CORE, 0.82)


func _draw_focus() -> void:
	var progress := clampf(_elapsed / _duration, 0.0, 1.0)
	var ground := Vector2(_target, FLOOR)
	var tip := Vector2(_target, 40.0)
	if _stage == Stage.CHARGE:
		var energy := smoothstep(0.02, 0.87, progress)
		_draw_spill(ground - Vector2(0.0, 7.0), Vector2(146.0, 38.0), RED, 0.30 + energy * 0.36)
		for side in [-1.0, 1.0]:
			var edge := ground + Vector2(side * FOCUS_WIDTH, -3.0)
			var end := tip + Vector2(side * FOCUS_WIDTH, 0.0)
			VFX_ART.draw_energy_beam(self, end, edge, 6.0, RED.lightened(0.2), 0.32 + energy * 0.42)
		var cursor := tip.lerp(ground, smoothstep(0.0, 0.92, progress))
		_draw_spill(cursor, Vector2(64.0, 52.0), RED, energy * 0.62)
		VFX_ART.draw_optical_flare(self, cursor, Vector2(76.0, 24.0), 0.0, HOT, energy * 0.92)
		VFX_ART.draw_emp_ring(self, ground - Vector2(0.0, 4.0), lerpf(FOCUS_WIDTH * 1.15, FOCUS_WIDTH * 0.55, progress), progress * 3.0, RED.lightened(0.3), energy * 0.68)
		return

	var life := 1.0 - smoothstep(0.10, _duration, _elapsed)
	var energized := 1.0 - smoothstep(0.14, 0.19, _elapsed)
	var frame := int(_clock * 30.0)
	_draw_spill((tip + ground) * 0.5, Vector2(156.0, 692.0), RED, life * 0.68)
	_draw_spill(ground - Vector2(0.0, 7.0), Vector2(210.0, 50.0), HOT, life * 0.65)
	# Layered plasma column + painted branching lightning arcs (replaces 19-segment vector fork)
	VFX_ART.draw_energy_beam(self, tip, ground, FOCUS_WIDTH * 1.65, RED, life * 0.65)
	VFX_ART.draw_energy_beam(self, tip, ground, FOCUS_WIDTH * 0.72, HOT, life * lerpf(0.35, 0.98, energized))
	VFX_ART.draw_lightning_arc(self, tip, ground, FOCUS_WIDTH * 2.1, HOT, life * 0.92, frame * 2)
	VFX_ART.draw_painted_bolt(self, tip, ground, FOCUS_WIDTH * 1.75, WAVE_COLOR.lightened(0.3), life * 0.85, frame % 2 == 0)
	VFX_ART.draw_muzzle_blast(self, ground, Vector2.UP, 118.0, 128.0, HOT, life * 0.92)
	VFX_ART.draw_emp_ring(self, ground - Vector2(0.0, 4.0), lerpf(24.0, 86.0, progress), progress * 2.5, RED.lightened(0.35), life * 0.78)

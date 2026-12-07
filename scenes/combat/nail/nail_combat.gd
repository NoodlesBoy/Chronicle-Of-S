extends Node2D

const VFX_STYLE := preload("res://assets/vfx/sam/hollow_knight_style.tres")
const BOSS_FEEDBACK := preload("res://scenes/vfx/boss_feedback.gd")

signal attack_started(direction: Vector2, alternate: bool)
signal attack_finished
signal hit_confirmed(receiver: Node, direction: Vector2)
signal parry_succeeded(accurate: bool, source_pos: Vector2)

# Nine Sols PlayerStateType Combat FSM + PlayerInputCommandQueue
# Exact @60Hz frame timings & hitbox dimensions from PPlayer (PID=60869) & CatanaStat (PID=73953).
const BODY_U := 1.80
const WORLD_U := 2.95
const FRAME_SEC := 1.0 / 60.0
const ATTACK_SPEED_SCALE := 0.70
const ATTACK_TIME_SCALE := 1.0 / ATTACK_SPEED_SCALE
const CHARGE_HOLD_SECONDS := 0.70

enum CombatState {
	NONE,
	ATTACK1,
	ATTACK2,
	ATTACK3,
	AIR_ATTACK,
	CHARGED_ATTACK,
	PARRY,
	BOW_SHOOT
}

@export var actor: CharacterBody2D
@export var tuning: Resource

var state: CombatState = CombatState.NONE
var current_state_name := "NONE"
var unarmed_mode: bool = false
var attacking := false
var attack_age := 0.0
var state_duration := 0.3333
var startup_time := 0.0833
var active_end_time := 0.1167
var break_time := 0.1667
var can_move_time := 0.2000
var allow_parry_time := 0.1667

var can_break_cancel := true
var can_move_cancel := true
var allow_parry_cancel := true
var parry_is_accurate_window := false
var parry_deflected_this_cast := false
var parry_whiff_cooldown := 0.0

# Charged Strike (hold attack >= 0.70s)
var charge_hold_time := 0.0
var charge_ready := false

var _proactive_parry_cooldown := 0.0

# Azure Bow active arrows
var active_arrows: Array[Dictionary] = []

var cooldown_left := 0.0
var buffer_left := 0.0
var parry_buffer_left := 0.0
var bow_buffer_left := 0.0
var since_last_attack := 10.0
var combo_step := 0
var next_alternate := false
var alternate := false
var direction := Vector2.RIGHT
var active := false
var hit_ids: Dictionary = {}
var pogo_applied := false
var debug_enabled := false
var _shape_query := PhysicsShapeQueryParameters2D.new()
var _arrow_query := PhysicsShapeQueryParameters2D.new()
var _arrow_shape := RectangleShape2D.new()

@onready var hitbox: Area2D = $Hitbox
@onready var collision: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var slash: Node2D = $SlashVisual

var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref

func _ready() -> void:
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false
	_arrow_shape.size = Vector2(56.0, 18.0)
	_arrow_query.shape = _arrow_shape
	_arrow_query.collide_with_areas = true
	_arrow_query.collide_with_bodies = false
	# Hollow Knight-style hit feedback: hit-stop, shake, impact sparks.
	var feedback := HitFeedback.new()
	feedback.name = "HitFeedback"
	add_child(feedback)

func _get_camera() -> Camera2D:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("camera_rig") as Camera2D

func _trigger_camera_impulse(strength: float, dur: float) -> void:
	var cam := _get_camera()
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", strength, dur)

func _physics_process(dt: float) -> void:
	_update_arrows(dt)
	if debug_enabled or not active_arrows.is_empty():
		queue_redraw()
	if not is_instance_valid(actor):
		return

	cooldown_left = maxf(0.0, cooldown_left - dt)
	parry_whiff_cooldown = maxf(0.0, parry_whiff_cooldown - dt)
	_proactive_parry_cooldown = maxf(0.0, _proactive_parry_cooldown - dt)
	buffer_left = maxf(0.0, buffer_left - dt)
	parry_buffer_left = maxf(0.0, parry_buffer_left - dt)
	bow_buffer_left = maxf(0.0, bow_buffer_left - dt)
	since_last_attack += dt

	if actor.is_dead or actor.menu_input_lock > 0.0 or _is_weapon_locked() or bool(actor.get("opening_slow_walk_mode")):
		cancel_attack()
		buffer_left = 0.0
		parry_buffer_left = 0.0
		bow_buffer_left = 0.0
		charge_hold_time = 0.0
		charge_ready = false
		return

	# 1. Nine Sols Charged Strike Hold (0.70s hold on attack button)
	if Input.is_action_pressed("attack"):
		charge_hold_time += dt
		if charge_hold_time >= CHARGE_HOLD_SECONDS and not charge_ready:
			charge_ready = true
	elif charge_hold_time > 0.0:
		var released_ready := charge_ready
		charge_hold_time = 0.0
		charge_ready = false
		if released_ready and (state == CombatState.NONE or can_break_cancel):
			_start_charged_attack()
			return

	# 2. Nine Sols Input Command Queue buffering
	if Input.is_action_just_pressed("attack"):
		buffer_left = 0.15
	if Input.is_action_just_pressed("parry"):
		parry_buffer_left = 0.15
	if Input.is_action_just_pressed("bow"):
		bow_buffer_left = 0.15

	# 3. Advance active CombatState @60Hz timeline
	if state != CombatState.NONE:
		attack_age += dt
		can_break_cancel = attack_age >= break_time - 0.0001
		can_move_cancel = attack_age >= can_move_time - 0.0001
		allow_parry_cancel = attack_age >= allow_parry_time - 0.0001

		match state:
			CombatState.ATTACK1, CombatState.ATTACK2, CombatState.ATTACK3, CombatState.AIR_ATTACK, CombatState.CHARGED_ATTACK:
				active = attack_age >= startup_time - 0.0001 and attack_age < active_end_time - 0.0001
				if active:
					query_hits()
				if attack_age >= state_duration - 0.0001:
					finish_attack()

			CombatState.PARRY:
				active = attack_age < active_end_time - 0.0001
				parry_is_accurate_window = attack_age < (9.0 * FRAME_SEC)
				if active and not parry_deflected_this_cast and _proactive_parry_cooldown <= 0.0001:
					_query_parry_box_overlap()
				if attack_age >= state_duration - 0.0001:
					if not parry_deflected_this_cast:
						parry_whiff_cooldown = 0.20
					finish_attack()

			CombatState.BOW_SHOOT:
				if not hit_ids.has(-888) and attack_age >= (5.0 * FRAME_SEC):
					hit_ids[-888] = true
					_spawn_cloud_piercer_arrow()
				if attack_age >= state_duration - 0.0001:
					finish_attack()

	# 4. Priority transitions from PlayerInputCommandQueue:
	# Priority 1: Parry (0-frame startup, interrupts AllowParry windows)
	if parry_buffer_left > 0.0001 and _can_start_parry():
		parry_buffer_left = 0.0
		_start_parry()
		return

	# Priority 2: Azure Bow (ShootArrow, consumes 1 Qi)
	if bow_buffer_left > 0.0001 and (state == CombatState.NONE or can_break_cancel):
		if _has_qi_available():
			bow_buffer_left = 0.0
			_start_bow_shoot()
			return

	# Priority 3: 3-Hit Normal Attack Combo / Directional Air Slash
	if buffer_left > 0.0001 and can_attack():
		start_attack()

func _has_qi_available() -> bool:
	if actor != null and actor.is_god_mode():
		return true
	return progression != null and int(progression.get("energy")) >= 1

func _can_start_parry() -> bool:
	if actor == null or actor.is_dead or actor.menu_input_lock > 0.0 or parry_whiff_cooldown > 0.0001:
		return false
	if state == CombatState.NONE:
		return true
	return allow_parry_cancel

func request_attack() -> void:
	if not actor.is_dead and actor.menu_input_lock <= 0.0 and not _is_weapon_locked():
		buffer_left = 0.15

func get_charge_feedback_progress() -> float:
	return clampf(charge_hold_time / CHARGE_HOLD_SECONDS, 0.0, 1.0)

func _is_weapon_locked() -> bool:
	return progression != null and progression.current_room_id == "Hanoi_R01" and not progression.has_crowbar

func slash_weapon() -> int:
	if progression == null:
		return 0
	if bool(progression.get_meta("has_s_beam", false)):
		return 2
	# Before the S-Beam chest, the coastal chapter still uses its own plain rod.
	if progression.current_room_id.begins_with("Danang_"):
		return 0
	if bool(progression.get_meta("hanoi_r02_memory_chip_collected", false)):
		return 2
	return 1 if progression.has_crowbar else 0

func can_attack() -> bool:
	if actor == null or actor.is_dead or actor.menu_input_lock > 0.0 or actor.dash_left > 0.00001 or _is_weapon_locked():
		return false
	if state == CombatState.NONE:
		return cooldown_left <= 0.00001
	if state in [CombatState.ATTACK1, CombatState.ATTACK2] and can_break_cancel:
		return true
	return can_break_cancel and cooldown_left <= 0.00001

func start_attack() -> void:
	if not can_attack():
		return
	var vertical := Input.get_axis("look_up", "look_down")
	direction = Vector2(actor.facing, 0.0)
	if vertical < -0.1:
		direction = Vector2.UP
	elif vertical > 0.1 and not actor.is_on_floor():
		direction = Vector2.DOWN

	if since_last_attack > 0.55 * ATTACK_TIME_SCALE or not actor.is_on_floor() or direction.y != 0.0:
		combo_step = 1
	else:
		combo_step = (combo_step % 3) + 1

	since_last_attack = 0.0
	attack_age = 0.0
	buffer_left = 0.0
	attacking = true
	active = false
	pogo_applied = false
	hit_ids.clear()

	if not actor.is_on_floor() or direction.y != 0.0:
		# Nine Sols JumpAttack scaled by ATTACK_TIME_SCALE (-30% attack speed)
		state = CombatState.AIR_ATTACK
		current_state_name = "AIR_ATTACK"
		state_duration = 21.0 * FRAME_SEC * ATTACK_TIME_SCALE
		startup_time = 2.0 * FRAME_SEC * ATTACK_TIME_SCALE
		active_end_time = 8.0 * FRAME_SEC * ATTACK_TIME_SCALE
		break_time = 12.0 * FRAME_SEC * ATTACK_TIME_SCALE
		can_move_time = 14.0 * FRAME_SEC * ATTACK_TIME_SCALE
		allow_parry_time = 10.0 * FRAME_SEC * ATTACK_TIME_SCALE
		cooldown_left = 0.18 * ATTACK_TIME_SCALE
		alternate = false
		configure_hitbox()
		slash.play_slash(direction, alternate, "AIR", VFX_STYLE.normal_sweep, startup_time)
	elif combo_step == 1:
		# Nine Sols Attack1 scaled by ATTACK_TIME_SCALE (-30% attack speed)
		state = CombatState.ATTACK1
		current_state_name = "ATTACK1"
		state_duration = 20.0 * FRAME_SEC * ATTACK_TIME_SCALE
		startup_time = 2.0 * FRAME_SEC * ATTACK_TIME_SCALE
		active_end_time = 8.0 * FRAME_SEC * ATTACK_TIME_SCALE
		break_time = 10.0 * FRAME_SEC * ATTACK_TIME_SCALE
		allow_parry_time = 10.0 * FRAME_SEC * ATTACK_TIME_SCALE
		can_move_time = 12.0 * FRAME_SEC * ATTACK_TIME_SCALE
		cooldown_left = 0.16 * ATTACK_TIME_SCALE
		alternate = false
		configure_hitbox()
		slash.play_slash(direction, false, "CLEAN_FIRST", VFX_STYLE.normal_sweep, startup_time)
	elif combo_step == 2:
		# Nine Sols Attack2 scaled by ATTACK_TIME_SCALE (-30% attack speed)
		state = CombatState.ATTACK2
		current_state_name = "ATTACK2"
		state_duration = 20.0 * FRAME_SEC * ATTACK_TIME_SCALE
		startup_time = 2.0 * FRAME_SEC * ATTACK_TIME_SCALE
		active_end_time = 8.0 * FRAME_SEC * ATTACK_TIME_SCALE
		break_time = 10.0 * FRAME_SEC * ATTACK_TIME_SCALE
		allow_parry_time = 10.0 * FRAME_SEC * ATTACK_TIME_SCALE
		can_move_time = 12.0 * FRAME_SEC * ATTACK_TIME_SCALE
		cooldown_left = 0.16 * ATTACK_TIME_SCALE
		alternate = true
		configure_hitbox()
		slash.play_slash(direction, true, "SECOND", VFX_STYLE.normal_sweep, startup_time)
	else:
		# Nine Sols Attack3 scaled by ATTACK_TIME_SCALE (-30% attack speed)
		state = CombatState.ATTACK3
		current_state_name = "ATTACK3"
		state_duration = 40.0 * FRAME_SEC * ATTACK_TIME_SCALE
		startup_time = 10.0 * FRAME_SEC * ATTACK_TIME_SCALE
		active_end_time = 17.0 * FRAME_SEC * ATTACK_TIME_SCALE
		break_time = 20.0 * FRAME_SEC * ATTACK_TIME_SCALE
		allow_parry_time = 20.0 * FRAME_SEC * ATTACK_TIME_SCALE
		can_move_time = 25.0 * FRAME_SEC * ATTACK_TIME_SCALE
		cooldown_left = 0.28 * ATTACK_TIME_SCALE
		alternate = false
		configure_hitbox()
		slash.play_slash(direction, false, "THIRD", VFX_STYLE.heavy_sweep, startup_time)

	can_break_cancel = false
	can_move_cancel = false
	allow_parry_cancel = false
	attack_started.emit(direction, alternate)

func _start_charged_attack() -> void:
	# Nine Sols ChargedAttack scaled by ATTACK_TIME_SCALE (-30% attack speed)
	direction = Vector2(actor.facing, 0.0)
	state = CombatState.CHARGED_ATTACK
	current_state_name = "CHARGED_ATTACK"
	attack_age = 0.0
	state_duration = 40.0 * FRAME_SEC * ATTACK_TIME_SCALE
	startup_time = 4.0 * FRAME_SEC * ATTACK_TIME_SCALE
	active_end_time = 10.0 * FRAME_SEC * ATTACK_TIME_SCALE
	break_time = 21.0 * FRAME_SEC * ATTACK_TIME_SCALE
	allow_parry_time = 18.0 * FRAME_SEC * ATTACK_TIME_SCALE
	can_move_time = 20.0 * FRAME_SEC * ATTACK_TIME_SCALE
	attacking = true
	active = false
	hit_ids.clear()
	can_break_cancel = false
	can_move_cancel = false
	allow_parry_cancel = false
	# Stationary heavy slash in place (no forward lunge)
	if actor.is_on_floor():
		actor.velocity.x = 0.0
	configure_hitbox()
	slash.play_slash(direction, false, "CHARGED", VFX_STYLE.charged_sweep, startup_time)
	if progression != null and progression.has_method("play_sfx"):
		progression.play_sfx("charged_slash", 0.03)
	_trigger_camera_impulse(8.0, 0.15)
	attack_started.emit(direction, false)

func _start_parry() -> void:
	# Nine Sols Instant 0-Frame Parry (25f = 0.4167s @60Hz: active F0..F16, Accurate F0..F9, CanMove F15)
	slash.stop()
	state = CombatState.PARRY
	current_state_name = "PARRY"
	attack_age = 0.0
	state_duration = 25.0 * FRAME_SEC
	startup_time = 0.0
	active_end_time = 16.0 * FRAME_SEC
	break_time = 15.0 * FRAME_SEC
	can_move_time = 15.0 * FRAME_SEC
	allow_parry_time = 16.0 * FRAME_SEC
	attacking = true
	active = true
	parry_is_accurate_window = true
	parry_deflected_this_cast = false
	hit_ids.clear()
	configure_hitbox()

func _start_bow_shoot() -> void:
	# Nine Sols ShootArrow (20f = 0.3333s @60Hz: arrow release at F5 = 0.0833s)
	direction = Vector2(float(actor.facing), 0.0)
	state = CombatState.BOW_SHOOT
	current_state_name = "BOW_SHOOT"
	attack_age = 0.0
	state_duration = 20.0 * FRAME_SEC
	startup_time = 5.0 * FRAME_SEC
	active_end_time = 6.0 * FRAME_SEC
	break_time = 12.0 * FRAME_SEC
	can_move_time = 15.0 * FRAME_SEC
	allow_parry_time = 10.0 * FRAME_SEC
	attacking = true
	active = false
	hit_ids.clear()

func _spawn_cloud_piercer_arrow() -> void:
	if progression != null:
		var used: int = int(progression.consume_qi(1))
		if used <= 0 and not actor.is_god_mode():
			return
	var facing_f: float = float(actor.facing)
	var arrow_origin: Vector2 = global_position + Vector2(facing_f * 28.0, 8.0)
	active_arrows.append({
		"pos": arrow_origin,
		"dir": Vector2(facing_f, 0.0),
		"speed": 1250.0,
		"life": 0.65,
		"hit_ids": {}
	})
	_trigger_camera_impulse(7.0, 0.12)
	if progression != null:
		progression.notice.emit("CUNG XUYÊN VÂN (Azure Bow · Xuyên Phá!)")

func _update_arrows(dt: float) -> void:
	if active_arrows.is_empty():
		return
	var space_state := get_world_2d().direct_space_state
	_arrow_query.collision_mask = hitbox.collision_mask
	for i in range(active_arrows.size() - 1, -1, -1):
		var arr: Dictionary = active_arrows[i]
		var life := float(arr["life"]) - dt
		arr["life"] = life
		if life <= 0.0:
			active_arrows.remove_at(i)
			continue
		var dir: Vector2 = arr["dir"]
		var step: Vector2 = dir * float(arr["speed"]) * dt
		var new_pos: Vector2 = (arr["pos"] as Vector2) + step
		arr["pos"] = new_pos
		# Query hits along arrow box using pre-allocated shape query
		_arrow_query.transform = Transform2D(0.0, new_pos)
		var hits_dict: Dictionary = arr["hit_ids"]
		for res in space_state.intersect_shape(_arrow_query, 16):
			var receiver: Node = res.collider
			if receiver == null or not receiver.has_method("receive_hit"):
				continue
			var cid: int = receiver.get_combat_id() if receiver.has_method("get_combat_id") else receiver.get_instance_id()
			if hits_dict.has(cid):
				continue
			hits_dict[cid] = true
			receiver.receive_hit(14, dir, new_pos)

# Called by Sam.take_damage() when an enemy attack or projectile hits Sam!
func try_deflect_incoming_attack(_incoming_damage: int, source_position: Vector2) -> bool:
	if state != CombatState.PARRY or attack_age > (16.0 * FRAME_SEC):
		return false

	# Ground Parry requires facing toward the attack; Air Parry (ParryAreaAir) is 360-degree omnidirectional!
	var is_air_parry := not actor.is_on_floor()
	var to_source_x := source_position.x - actor.global_position.x
	if not is_air_parry and absf(to_source_x) > 8.0 and signf(to_source_x) != signf(float(actor.facing)):
		# Auto-turn within first 3 frames or if overlapping body center
		if attack_age <= (4.0 * FRAME_SEC) or absf(to_source_x) <= 28.0:
			actor.facing = signf(to_source_x)
		else:
			return false

	parry_deflected_this_cast = true
	parry_whiff_cooldown = 0.0
	var accurate := attack_age <= (9.0 * FRAME_SEC)
	if accurate:
		# Accurate Deflect (F0..F9 = 0.15s): 0 damage, +1.0 Qi
		if progression != null:
			progression.add_qi(1.0)
			progression.notice.emit("PARRY CHÍNH XÁC! (+1 Khí Qi)")
		_trigger_camera_impulse(7.5, 0.12)
	else:
		# Inaccurate Deflect (F9..F16): 0 direct damage, +0.5 Qi
		if progression != null:
			progression.add_qi(0.5)
			progression.notice.emit("PARRY THÀNH CÔNG! (+0.5 Khí Qi)")
		_trigger_camera_impulse(5.0, 0.10)

	if is_instance_valid(actor.visuals) and actor.visuals.has_method("trigger_parry_flash"):
		actor.visuals.trigger_parry_flash(accurate)
	# Allow immediate counter-slash or re-parry after successful deflect!
	can_break_cancel = true
	allow_parry_cancel = true
	parry_succeeded.emit(accurate, source_position)
	return true

func configure_hitbox() -> void:
	var shape: RectangleShape2D = collision.shape
	# Foot anchor in Sam local space is y = +55.625 px.
	# Sam is ~1.4x original (~98 px visual, 25.2x75.6 collider).
	var foot_y := 55.625
	var torso_u := BODY_U * 1.35
	match state:
		CombatState.ATTACK1, CombatState.ATTACK2, CombatState.AIR_ATTACK:
			if direction.y == 0.0:
				shape.size = Vector2(maxf(90.0, 74.73 * BODY_U), maxf(68.0, 35.17 * BODY_U * 1.2))
				hitbox.position = Vector2((33.15 * BODY_U) * direction.x, foot_y - 19.72 * torso_u)
				slash.position = Vector2(0.0, foot_y - 19.72 * torso_u)
			else:
				shape.size = tuning.vertical_size if tuning != null else Vector2(64.0, 84.0)
				hitbox.position = (tuning.up_offset + Vector2(0.0, -20.0)) if direction.y < 0.0 else tuning.down_offset
				slash.position = Vector2(0.0, -10.0 if direction.y < 0.0 else 40.0)
		CombatState.ATTACK3:
			shape.size = Vector2(72.10 * BODY_U, 72.70 * BODY_U * 1.2)
			hitbox.position = Vector2((22.35 * BODY_U) * direction.x, foot_y - 18.65 * torso_u)
			slash.position = Vector2(0.0, foot_y - 18.65 * torso_u)
		CombatState.CHARGED_ATTACK:
			shape.size = Vector2(177.23 * BODY_U, 30.00 * BODY_U * 1.4)
			hitbox.position = Vector2((57.88 * BODY_U) * direction.x, foot_y - 17.50 * torso_u)
			slash.position = Vector2(direction.x * 36.0, foot_y - 17.50 * torso_u)
		CombatState.PARRY:
			if actor != null and not actor.is_on_floor():
				shape.size = Vector2(40.0 * BODY_U * 1.3, 60.0 * BODY_U * 1.4)
				hitbox.position = Vector2(0.0, foot_y - 20.0 * torso_u)
			else:
				shape.size = Vector2(30.0 * BODY_U * 1.3, 40.0 * BODY_U * 1.5)
				hitbox.position = Vector2((9.25 * BODY_U) * actor.facing, foot_y - 20.0 * torso_u)

func _get_current_attack_damage() -> int:
	match state:
		CombatState.ATTACK3:
			return 3
		CombatState.CHARGED_ATTACK:
			return 5
		_:
			return tuning.damage if tuning != null else 2

func _get_current_qi_gain() -> float:
	match state:
		CombatState.ATTACK3:
			return 0.50
		CombatState.CHARGED_ATTACK:
			return 0.65
		_:
			return 0.35

func query_hits() -> void:
	_shape_query.shape = collision.shape
	_shape_query.transform = collision.global_transform
	_shape_query.collision_mask = hitbox.collision_mask
	var dmg := _get_current_attack_damage()
	for result in get_world_2d().direct_space_state.intersect_shape(_shape_query, 32):
		var receiver: Node = result.collider
		if not receiver.has_method("receive_hit"):
			continue
		var id: int = receiver.get_combat_id() if receiver.has_method("get_combat_id") else receiver.get_instance_id()
		if hit_ids.has(id):
			continue
		hit_ids[id] = true
		var boss_contact: Dictionary = BOSS_FEEDBACK.capture_contact(receiver)
		if not receiver.receive_hit(dmg, direction, hitbox.global_position):
			continue
		BOSS_FEEDBACK.confirm_contact(boss_contact, receiver, direction, hitbox.global_position, current_state_name)
		if progression != null:
			progression.add_qi(_get_current_qi_gain())
		hit_confirmed.emit(receiver, direction)
		if direction.y > 0.0 and receiver.pogo_enabled and not pogo_applied:
			pogo_applied = true
			actor.apply_pogo(tuning.pogo_speed if tuning != null else 480.0, tuning.pogo_duration if tuning != null else 0.25)
		elif direction.y == 0.0 and state in [CombatState.ATTACK1, CombatState.ATTACK2, CombatState.ATTACK3]:
			actor.apply_attack_recoil(-direction.x * (tuning.recoil_speed if tuning != null else 150.0), tuning.recoil_duration if tuning != null else 0.10)

func _query_parry_box_overlap() -> void:
	_shape_query.shape = collision.shape
	_shape_query.transform = collision.global_transform
	_shape_query.collision_mask = hitbox.collision_mask
	for result in get_world_2d().direct_space_state.intersect_shape(_shape_query, 16):
		var receiver: Node = result.collider
		if receiver == null or receiver.get_parent() == null:
			continue
		var enemy := receiver.get_parent() as Node2D
		if enemy == null or not parent_has_health(enemy):
			continue
		var enemy_attacking := false
		if enemy.has_method("is_parryable_attack"):
			enemy_attacking = bool(enemy.call("is_parryable_attack"))
		else:
			var is_aggro_flag: bool = ("is_aggro" in enemy) and bool(enemy.get("is_aggro"))
			var is_active_state: bool = (("state" in enemy) and int(enemy.get("state")) > 0) or (("_state" in enemy) and int(enemy.get("_state")) > 0)
			enemy_attacking = is_aggro_flag or is_active_state
		if enemy_attacking:
			_proactive_parry_cooldown = 0.45
			if enemy.has_method("on_parried"):
				enemy.call("on_parried")
			try_deflect_incoming_attack(1, enemy.global_position)
			return

func parent_has_health(node: Node) -> bool:
	if "health" in node:
		return int(node.get("health")) > 0
	if "_hits_remaining" in node:
		return int(node.get("_hits_remaining")) > 0
	return false

func finish_attack() -> void:
	state = CombatState.NONE
	current_state_name = "NONE"
	attacking = false
	active = false
	can_break_cancel = true
	can_move_cancel = true
	allow_parry_cancel = true
	parry_is_accurate_window = false
	if debug_enabled:
		queue_redraw()
	attack_finished.emit()

func cancel_attack() -> void:
	if attacking or state != CombatState.NONE:
		finish_attack()
	slash.stop()

func reset_combat() -> void:
	cancel_attack()
	cooldown_left = 0.0
	parry_whiff_cooldown = 0.0
	_proactive_parry_cooldown = 0.0
	buffer_left = 0.0
	parry_buffer_left = 0.0
	bow_buffer_left = 0.0
	since_last_attack = 10.0
	combo_step = 0
	next_alternate = false
	charge_hold_time = 0.0
	charge_ready = false
	active_arrows.clear()
	hit_ids.clear()

func _draw() -> void:
	# Draw active Azure Bow Cloud Piercer arrows
	for arr in active_arrows:
		var local_p := to_local(arr["pos"] as Vector2)
		var dir: Vector2 = arr["dir"]
		draw_line(local_p - dir * 34.0, local_p + dir * 24.0, Color(0.35, 0.96, 1.0, 0.95), 4.0, true)
		draw_line(local_p - dir * 24.0, local_p + dir * 28.0, Color.WHITE, 2.0, true)

	if debug_enabled and active and is_instance_valid(collision):
		var rect_shape := collision.shape as RectangleShape2D
		if rect_shape == null:
			return
		var size: Vector2 = rect_shape.size
		var fill_col := Color(0.4, 1.0, 0.8, 0.25)
		var line_col := Color(0.4, 1.0, 0.8, 0.9)
		if state == CombatState.PARRY:
			fill_col = Color(0.2, 1.0, 0.55, 0.25) if parry_is_accurate_window else Color(1.0, 0.8, 0.2, 0.25)
			line_col = Color(0.2, 1.0, 0.55, 0.95) if parry_is_accurate_window else Color(1.0, 0.8, 0.2, 0.95)
		draw_rect(Rect2(hitbox.position - size * 0.5, size), fill_col, true)
		draw_rect(Rect2(hitbox.position - size * 0.5, size), line_col, false, 1.5)

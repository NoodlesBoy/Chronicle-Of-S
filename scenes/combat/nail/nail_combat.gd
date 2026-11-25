extends Node2D

const VFX_STYLE := preload("res://assets/vfx/sam/hollow_knight_style.tres")

signal attack_started(direction: Vector2, alternate: bool)
signal attack_finished
signal hit_confirmed(receiver: Node, direction: Vector2)
signal parry_succeeded(accurate: bool, source_pos: Vector2)

# Nine Sols PlayerStateType Combat FSM + PlayerInputCommandQueue
# Exact @60Hz frame timings & hitbox dimensions from PPlayer (PID=60869) & CatanaStat (PID=73953).
const BODY_U := 1.80
const WORLD_U := 2.95
const FRAME_SEC := 1.0 / 60.0

enum CombatState {
	NONE,
	ATTACK1,
	ATTACK2,
	ATTACK3,
	AIR_ATTACK,
	CHARGED_ATTACK,
	PARRY,
	TAICHI_KICK,
	UNBOUNDED_HOLD,
	UNBOUNDED_DEFENSE,
	UNBOUNDED_COUNTER,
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

# Unbounded Counter (hold parry on ground >= 0.42s)
var unbounded_hold_time := 0.0
var unbounded_ready := false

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

	if actor.is_dead or actor.menu_input_lock > 0.0 or _is_weapon_locked():
		cancel_attack()
		buffer_left = 0.0
		parry_buffer_left = 0.0
		bow_buffer_left = 0.0
		charge_hold_time = 0.0
		charge_ready = false
		unbounded_hold_time = 0.0
		unbounded_ready = false
		return

	# 1. Nine Sols Charged Strike Hold (0.70s hold on attack button)
	if Input.is_action_pressed("attack"):
		charge_hold_time += dt
		if charge_hold_time >= 0.70 and not charge_ready:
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
			CombatState.ATTACK1, CombatState.ATTACK2, CombatState.ATTACK3, CombatState.AIR_ATTACK, CombatState.CHARGED_ATTACK, CombatState.UNBOUNDED_COUNTER:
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
				# Check if player continues holding parry on ground to charge Unbounded Counter (0.42s..1.25s)
				if actor.is_on_floor() and Input.is_action_pressed("parry") and not parry_deflected_this_cast:
					unbounded_hold_time += dt
					if unbounded_hold_time >= 0.35:
						_enter_unbounded_hold()
						return
				if attack_age >= state_duration - 0.0001:
					if not parry_deflected_this_cast:
						parry_whiff_cooldown = 0.20
					finish_attack()

			CombatState.TAICHI_KICK:
				active = attack_age < active_end_time - 0.0001
				if active:
					_query_taichi_kick()
				if attack_age >= state_duration - 0.0001:
					finish_attack()

			CombatState.UNBOUNDED_HOLD:
				unbounded_hold_time += dt
				if unbounded_hold_time >= 0.42:
					unbounded_ready = true
				if not Input.is_action_pressed("parry") or unbounded_hold_time >= 1.25:
					if unbounded_ready:
						_start_unbounded_defense()
					else:
						finish_attack()

			CombatState.UNBOUNDED_DEFENSE:
				active = attack_age < (21.0 * FRAME_SEC)
				if active:
					# Proactively counter nearby aggressive enemy within ParryArea if they are in close range
					_query_unbounded_proactive()
				if attack_age >= state_duration - 0.0001:
					finish_attack()

			CombatState.BOW_SHOOT:
				if not hit_ids.has(-888) and attack_age >= (5.0 * FRAME_SEC):
					hit_ids[-888] = true
					_spawn_cloud_piercer_arrow()
				if attack_age >= state_duration - 0.0001:
					finish_attack()

	# 4. Priority transitions from PlayerInputCommandQueue:
	# Priority 1: Parry / Tai-Chi Kick (0-frame startup, interrupts AllowParry windows)
	if parry_buffer_left > 0.0001 and _can_start_parry():
		parry_buffer_left = 0.0
		if not actor.is_on_floor() and (Input.get_action_strength("look_down") > 0.25 or _has_enemy_below()):
			_start_taichi_kick()
		else:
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

func _has_enemy_below() -> bool:
	_shape_query.shape = collision.shape
	var rect := collision.shape as RectangleShape2D
	if rect != null:
		rect.size = Vector2(44.0 * BODY_U, 44.0 * BODY_U)
	_shape_query.transform = Transform2D(0.0, global_position + Vector2(0.0, 42.0))
	_shape_query.collision_mask = hitbox.collision_mask
	for res in get_world_2d().direct_space_state.intersect_shape(_shape_query, 8):
		if res.collider != null and res.collider.has_method("receive_hit"):
			return true
	return false

func request_attack() -> void:
	if not actor.is_dead and actor.menu_input_lock <= 0.0 and not _is_weapon_locked():
		buffer_left = 0.15

func _is_weapon_locked() -> bool:
	return progression != null and progression.current_room_id == "Hanoi_R01" and not progression.has_crowbar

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

	if since_last_attack > 0.55 or not actor.is_on_floor() or direction.y != 0.0:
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
		# Nine Sols JumpAttack (21f = 0.35s @60Hz: startup 6f, active F6..F8, Break F12, CanMove F14)
		state = CombatState.AIR_ATTACK
		current_state_name = "AIR_ATTACK"
		state_duration = 21.0 * FRAME_SEC
		startup_time = 2.0 * FRAME_SEC
		active_end_time = 8.0 * FRAME_SEC
		break_time = 12.0 * FRAME_SEC
		can_move_time = 14.0 * FRAME_SEC
		allow_parry_time = 10.0 * FRAME_SEC
		cooldown_left = 0.18
		alternate = false
		configure_hitbox()
		slash.play_slash(direction, alternate, "AIR", VFX_STYLE.normal_sweep, startup_time)
	elif combo_step == 1:
		# Nine Sols Attack1 (20f = 0.3333s @60Hz: startup F0..F4, active F5..F7, Break/AllowParry F10, CanMove F12)
		state = CombatState.ATTACK1
		current_state_name = "ATTACK1"
		state_duration = 20.0 * FRAME_SEC
		startup_time = 2.0 * FRAME_SEC
		active_end_time = 8.0 * FRAME_SEC
		break_time = 10.0 * FRAME_SEC
		allow_parry_time = 10.0 * FRAME_SEC
		can_move_time = 12.0 * FRAME_SEC
		cooldown_left = 0.16
		alternate = false
		configure_hitbox()
		slash.play_slash(direction, false, "CLEAN_FIRST", VFX_STYLE.normal_sweep, startup_time)
	elif combo_step == 2:
		# Nine Sols Attack2 (20f = 0.3333s @60Hz: startup F0..F4, active F5..F7, Break/AllowParry F10, CanMove F12)
		state = CombatState.ATTACK2
		current_state_name = "ATTACK2"
		state_duration = 20.0 * FRAME_SEC
		startup_time = 2.0 * FRAME_SEC
		active_end_time = 8.0 * FRAME_SEC
		break_time = 10.0 * FRAME_SEC
		allow_parry_time = 10.0 * FRAME_SEC
		can_move_time = 12.0 * FRAME_SEC
		cooldown_left = 0.16
		alternate = true
		configure_hitbox()
		slash.play_slash(direction, true, "SECOND", VFX_STYLE.normal_sweep, startup_time)
	else:
		# Nine Sols Attack3 (40f = 0.6667s @60Hz: startup 14f, active F14..F16, Break/AllowParry F20, CanMove F25)
		state = CombatState.ATTACK3
		current_state_name = "ATTACK3"
		state_duration = 40.0 * FRAME_SEC
		startup_time = 10.0 * FRAME_SEC
		active_end_time = 17.0 * FRAME_SEC
		break_time = 20.0 * FRAME_SEC
		allow_parry_time = 20.0 * FRAME_SEC
		can_move_time = 25.0 * FRAME_SEC
		cooldown_left = 0.28
		alternate = false
		configure_hitbox()
		slash.play_slash(direction, false, "THIRD", VFX_STYLE.heavy_sweep, startup_time)

	can_break_cancel = false
	can_move_cancel = false
	allow_parry_cancel = false
	attack_started.emit(direction, alternate)

func _start_charged_attack() -> void:
	# Nine Sols ChargedAttack (40f = 0.6667s @60Hz: +50.03 u lunge, active F4..F10, Break F21, CanMove F35)
	direction = Vector2(actor.facing, 0.0)
	state = CombatState.CHARGED_ATTACK
	current_state_name = "CHARGED_ATTACK"
	attack_age = 0.0
	state_duration = 40.0 * FRAME_SEC
	startup_time = 4.0 * FRAME_SEC
	active_end_time = 10.0 * FRAME_SEC
	break_time = 21.0 * FRAME_SEC
	allow_parry_time = 18.0 * FRAME_SEC
	can_move_time = 35.0 * FRAME_SEC
	attacking = true
	active = false
	hit_ids.clear()
	can_break_cancel = false
	can_move_cancel = false
	allow_parry_cancel = false
	# Forward root lunge (+50.03 u over 0.10s -> 500.3 u/s)
	if actor.has_method("apply_combat_lunge"):
		actor.apply_combat_lunge(Vector2(actor.facing * 50.03 * WORLD_U / 0.10, 0.0), 0.10)
	configure_hitbox()
	slash.play_slash(direction, false, "CHARGED", VFX_STYLE.charged_sweep, startup_time)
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
	unbounded_hold_time = 0.0
	unbounded_ready = false
	hit_ids.clear()
	configure_hitbox()

func _start_taichi_kick() -> void:
	# Nine Sols JumpSpinKick / Tai-Chi Kick (30f = 0.500s @60Hz: 0-frame startup, active F0..F11, R = 22.0 u)
	slash.stop()
	state = CombatState.TAICHI_KICK
	current_state_name = "TAICHI_KICK"
	attack_age = 0.0
	state_duration = 30.0 * FRAME_SEC
	startup_time = 0.0
	active_end_time = 11.0 * FRAME_SEC
	break_time = 11.0 * FRAME_SEC
	can_move_time = 11.0 * FRAME_SEC
	allow_parry_time = 11.0 * FRAME_SEC
	attacking = true
	active = true
	hit_ids.clear()
	configure_hitbox()
	_query_taichi_kick()

func _enter_unbounded_hold() -> void:
	state = CombatState.UNBOUNDED_HOLD
	current_state_name = "UNBOUNDED_HOLD"
	attack_age = 0.0
	state_duration = 1.25
	attacking = true
	active = false

func _start_unbounded_defense() -> void:
	# Nine Sols ParryCounterDefense (37f = 0.6167s @60Hz: active F0..F21 omnidirectional)
	state = CombatState.UNBOUNDED_DEFENSE
	current_state_name = "UNBOUNDED_DEFENSE"
	attack_age = 0.0
	state_duration = 37.0 * FRAME_SEC
	startup_time = 0.0
	active_end_time = 21.0 * FRAME_SEC
	break_time = 22.0 * FRAME_SEC
	can_move_time = 25.0 * FRAME_SEC
	allow_parry_time = 21.0 * FRAME_SEC
	attacking = true
	active = true
	hit_ids.clear()
	configure_hitbox()

func _trigger_unbounded_counter_attack() -> void:
	# Nine Sols ParryCounterAttack (CounterAttack = 159.2 x 44.2 u AoE burst)
	direction = Vector2(float(actor.facing), 0.0)
	state = CombatState.UNBOUNDED_COUNTER
	current_state_name = "UNBOUNDED_COUNTER"
	attack_age = 0.0
	state_duration = 28.0 * FRAME_SEC
	startup_time = 0.0
	active_end_time = 10.0 * FRAME_SEC
	break_time = 16.0 * FRAME_SEC
	can_move_time = 18.0 * FRAME_SEC
	allow_parry_time = 14.0 * FRAME_SEC
	attacking = true
	active = true
	hit_ids.clear()
	configure_hitbox()
	slash.play_slash(direction, false, "COUNTER", VFX_STYLE.counter_sweep, startup_time)
	_trigger_camera_impulse(14.0, 0.22)
	if progression != null:
		progression.add_qi(2.0)
		progression.notice.emit("UNBOUNDED COUNTER! (Phản Đòn Vô Cực · +2 Khí Qi)")
	query_hits()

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
	var arrow_origin: Vector2 = global_position + Vector2(facing_f * 24.0, 24.0)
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
func try_deflect_incoming_attack(incoming_damage: int, source_position: Vector2) -> bool:
	if state == CombatState.UNBOUNDED_DEFENSE and attack_age <= (21.0 * FRAME_SEC):
		# Unbounded Counter omnidirectional defense!
		parry_deflected_this_cast = true
		_inflict_internal_injury_near(source_position, 18.0)
		if is_instance_valid(actor.visuals) and actor.visuals.has_method("trigger_parry_flash"):
			actor.visuals.trigger_parry_flash(true)
		_trigger_unbounded_counter_attack()
		parry_succeeded.emit(true, source_position)
		return true

	if state == CombatState.TAICHI_KICK and attack_age <= (11.0 * FRAME_SEC):
		parry_deflected_this_cast = true
		actor.apply_pogo(actor.jump_speed_u * WORLD_U, 0.20)
		if progression != null:
			progression.add_qi(1.0)
		_inflict_internal_injury_near(source_position, 10.0)
		if is_instance_valid(actor.visuals) and actor.visuals.has_method("trigger_parry_flash"):
			actor.visuals.trigger_parry_flash(true)
		_trigger_camera_impulse(8.0, 0.12)
		parry_succeeded.emit(true, source_position)
		return true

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
		# Accurate Deflect (F0..F9 = 0.15s): 0 damage, 0 Internal Injury, +1.0 Qi, inflicts Internal Injury on attacker!
		if progression != null:
			progression.add_qi(1.0)
			progression.notice.emit("PARRY CHÍNH XÁC! (+1 Khí Qi)")
		_inflict_internal_injury_near(source_position, 6.0)
		_trigger_camera_impulse(7.5, 0.12)
	else:
		# Inaccurate Deflect (F9..F16): 0 direct damage, Sam takes recoverable Internal Injury, +0.5 Qi!
		if actor.has_method("apply_inaccurate_parry_internal_injury"):
			actor.apply_inaccurate_parry_internal_injury(incoming_damage)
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

func _inflict_internal_injury_near(world_pos: Vector2, injury_pts: float) -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and node is Node2D:
			if (node as Node2D).global_position.distance_squared_to(world_pos) <= 220.0 * 220.0:
				if node.has_method("add_internal_injury"):
					node.call("add_internal_injury", injury_pts)
	# Also check CombatTargets children if not in group
	var world := get_tree().get_first_node_in_group("world_controller")
	if world != null and is_instance_valid(world.get("current_room")):
		var targets := (world.get("current_room") as Node).get_node_or_null("CombatTargets")
		if targets != null:
			for child in targets.get_children():
				if is_instance_valid(child) and child is Node2D:
					if (child as Node2D).global_position.distance_squared_to(world_pos) <= 220.0 * 220.0:
						if child.has_method("add_internal_injury"):
							child.call("add_internal_injury", injury_pts)

func configure_hitbox() -> void:
	var shape: RectangleShape2D = collision.shape
	# Foot anchor in Sam local space is y = +55.625 px.
	# In Nine Sols, offsets are measured upward from foot pivot (0, 0).
	var foot_y := 55.625
	match state:
		CombatState.ATTACK1, CombatState.ATTACK2, CombatState.AIR_ATTACK:
			if direction.y == 0.0:
				# AttackFront: 74.73 x 35.17 u (with BODY_U=1.80 -> 134.5 x 63.3 px)
				shape.size = Vector2(maxf(80.0, 74.73 * BODY_U), maxf(50.0, 35.17 * BODY_U))
				hitbox.position = Vector2((33.15 * BODY_U) * direction.x, foot_y - 19.72 * BODY_U)
				slash.position = Vector2(0.0, foot_y - 19.72 * BODY_U)
			else:
				shape.size = tuning.vertical_size if tuning != null else Vector2(64.0, 84.0)
				hitbox.position = tuning.up_offset if direction.y < 0.0 else tuning.down_offset
				slash.position = Vector2(0.0, 22.0 if direction.y < 0.0 else 40.0)
		CombatState.ATTACK3:
			# Third Attack: 72.10 x 72.70 u -> 129.8 x 130.9 px
			shape.size = Vector2(72.10 * BODY_U, 72.70 * BODY_U)
			hitbox.position = Vector2((22.35 * BODY_U) * direction.x, foot_y - 18.65 * BODY_U)
			slash.position = Vector2(0.0, foot_y - 18.65 * BODY_U)
		CombatState.CHARGED_ATTACK:
			# ChargedAttackFront: 177.23 x 30.00 u -> 319.0 x 54.0 px
			shape.size = Vector2(177.23 * BODY_U, 30.00 * BODY_U)
			hitbox.position = Vector2((57.88 * BODY_U) * direction.x, foot_y - 17.50 * BODY_U)
			slash.position = Vector2(direction.x * 36.0, foot_y - 17.50 * BODY_U)
		CombatState.PARRY, CombatState.UNBOUNDED_DEFENSE:
			if actor != null and not actor.is_on_floor():
				# ParryAreaAir: 40.0 x 60.0 u omnidirectional -> 72.0 x 108.0 px
				shape.size = Vector2(40.0 * BODY_U, 60.0 * BODY_U)
				hitbox.position = Vector2(0.0, foot_y - 20.0 * BODY_U)
			else:
				# ParryArea: 30.0 x 40.0 u -> 54.0 x 72.0 px
				shape.size = Vector2(30.0 * BODY_U, 40.0 * BODY_U)
				hitbox.position = Vector2((9.25 * BODY_U) * actor.facing, foot_y - 20.0 * BODY_U)
		CombatState.TAICHI_KICK:
			# JumpSpinKick: R = 22.0 u -> 44.0 x 44.0 u -> 79.2 x 79.2 px
			shape.size = Vector2(44.0 * BODY_U, 44.0 * BODY_U)
			hitbox.position = Vector2(0.0, foot_y - 16.0 * BODY_U)
		CombatState.UNBOUNDED_COUNTER:
			# CounterAttack: 159.2 x 44.2 u -> 286.6 x 79.6 px
			shape.size = Vector2(159.2 * BODY_U, 44.2 * BODY_U)
			hitbox.position = Vector2((28.0 * BODY_U) * direction.x, foot_y - 20.0 * BODY_U)
			slash.position = Vector2(0.0, foot_y - 20.0 * BODY_U)

func _get_current_attack_damage() -> int:
	match state:
		CombatState.ATTACK3:
			return 5
		CombatState.CHARGED_ATTACK:
			return 9
		CombatState.UNBOUNDED_COUNTER:
			return 12
		_:
			return tuning.damage if tuning != null else 3

func _get_current_qi_gain() -> float:
	match state:
		CombatState.ATTACK3:
			return 0.50
		CombatState.CHARGED_ATTACK:
			return 0.65
		CombatState.UNBOUNDED_COUNTER:
			return 0.0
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
		var id: int = receiver.get_combat_id()
		if hit_ids.has(id):
			continue
		hit_ids[id] = true
		var boss_contact: Dictionary = preload("res://scenes/vfx/boss_feedback.gd").capture_contact(receiver)
		if not receiver.receive_hit(dmg, direction, hitbox.global_position):
			continue
		preload("res://scenes/vfx/boss_feedback.gd").confirm_contact(boss_contact,receiver,direction,hitbox.global_position,current_state_name)
		var parent_enemy := receiver.get_parent()
		if state == CombatState.CHARGED_ATTACK and parent_enemy != null and parent_enemy.has_method("add_internal_injury"):
			parent_enemy.call("add_internal_injury", 8.0)
		elif state == CombatState.UNBOUNDED_COUNTER and parent_enemy != null and parent_enemy.has_method("add_internal_injury"):
			parent_enemy.call("add_internal_injury", 18.0)
		if progression != null:
			progression.add_qi(_get_current_qi_gain())
		hit_confirmed.emit(receiver, direction)
		if direction.y > 0.0 and receiver.pogo_enabled and not pogo_applied:
			pogo_applied = true
			actor.apply_pogo(tuning.pogo_speed if tuning != null else 480.0, tuning.pogo_duration if tuning != null else 0.25)
		elif direction.y == 0.0 and state in [CombatState.ATTACK1, CombatState.ATTACK2, CombatState.ATTACK3]:
			actor.apply_attack_recoil(-direction.x * (tuning.recoil_speed if tuning != null else 150.0), tuning.recoil_duration if tuning != null else 0.10)

func _query_taichi_kick() -> void:
	_shape_query.shape = collision.shape
	_shape_query.transform = collision.global_transform
	_shape_query.collision_mask = hitbox.collision_mask
	for result in get_world_2d().direct_space_state.intersect_shape(_shape_query, 16):
		var receiver: Node = result.collider
		if receiver == null or not receiver.has_method("receive_hit"):
			continue
		var id: int = receiver.get_combat_id()
		if hit_ids.has(id):
			continue
		hit_ids[id] = true
		var parent_enemy := receiver.get_parent()
		if parent_enemy != null and parent_enemy.has_method("add_internal_injury"):
			parent_enemy.call("add_internal_injury", 10.0)
		if parent_enemy != null and parent_enemy.has_method("on_parried"):
			parent_enemy.call("on_parried")
		receiver.receive_hit(3, Vector2.DOWN, hitbox.global_position)
		actor.apply_pogo(actor.jump_speed_u * WORLD_U, 0.20)
		if progression != null:
			progression.add_qi(1.0)
			progression.notice.emit("THÁI CỰC CƯỚC! (+1 Khí Qi)")
		_trigger_camera_impulse(8.0, 0.12)
		break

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
		var is_aggro_flag: bool = ("is_aggro" in enemy) and bool(enemy.get("is_aggro"))
		var is_active_state: bool = (("state" in enemy) and int(enemy.get("state")) > 0) or (("_state" in enemy) and int(enemy.get("_state")) > 0)
		var enemy_attacking: bool = is_aggro_flag or is_active_state
		if enemy_attacking:
			_proactive_parry_cooldown = 0.45
			if enemy.has_method("on_parried"):
				enemy.call("on_parried")
			try_deflect_incoming_attack(1, enemy.global_position)
			return

func _query_unbounded_proactive() -> void:
	_shape_query.shape = collision.shape
	_shape_query.transform = collision.global_transform
	_shape_query.collision_mask = hitbox.collision_mask
	for result in get_world_2d().direct_space_state.intersect_shape(_shape_query, 16):
		var receiver: Node = result.collider
		if receiver != null and receiver.get_parent() != null:
			var enemy := receiver.get_parent()
			var is_aggro_flag: bool = ("is_aggro" in enemy) and bool(enemy.get("is_aggro"))
			var is_active_state: bool = (("state" in enemy) and int(enemy.get("state")) > 1) or (("_state" in enemy) and int(enemy.get("_state")) > 1)
			if is_aggro_flag or is_active_state:
				if enemy.has_method("on_parried"):
					enemy.call("on_parried")
				_trigger_unbounded_counter_attack()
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
	unbounded_hold_time = 0.0
	unbounded_ready = false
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
		if state == CombatState.PARRY or state == CombatState.UNBOUNDED_DEFENSE:
			fill_col = Color(0.2, 1.0, 0.55, 0.25) if parry_is_accurate_window else Color(1.0, 0.8, 0.2, 0.25)
			line_col = Color(0.2, 1.0, 0.55, 0.95) if parry_is_accurate_window else Color(1.0, 0.8, 0.2, 0.95)
		draw_rect(Rect2(hitbox.position - size * 0.5, size), fill_col, true)
		draw_rect(Rect2(hitbox.position - size * 0.5, size), line_col, false, 1.5)

@tool
extends Node2D

signal damaged(amount: int)
signal phase_changed(new_phase: int)
signal defeated

enum State {
	IDLE,
	STALK,
	RECOVERY,
	P1_SLAM_WINDUP,
	P1_SLAM_IMPACT,
	P1_CHARGE_WINDUP,
	P1_CHARGE_RUN,
	P1_LEAP_WINDUP,
	P1_LEAP_AIR,
	PHASE_TRANSITION,
	P2_BARRAGE_WINDUP,
	P2_BARRAGE_FIRE,
	P2_METEOR_LEAP,
	P2_METEOR_DROP,
	P2_STAMPEDE_1,
	P2_STAMPEDE_TURN,
	P2_STAMPEDE_2,
	P2_NOVA_CHARGE,
	P2_NOVA_BURST,
	DEAD
}

@export var maximum_health := 60
@export_range(0.0, 2.0, 0.01) var hit_invulnerability_duration := 0.20
@export_group("M8 Boss AI & Arena")
@export var ai_enabled := true
@export var detection_range := 1400.0
@export var active_distance := 3800.0
@export var contact_damage := 1
@export var phase1_walk_speed := 130.0
@export var phase2_walk_speed := 210.0
@export var phase1_charge_speed := 460.0
@export var phase2_charge_speed := 620.0
@export var use_arena_bounds := true
@export var arena_min_x := -3460.0
@export var custom_boss_title := ""
@export var arena_max_x := 150.0
@export var boss_id := ""

const HALF_WIDTH := 88.0
const HEIGHT := 185.0
const GRAVITY := 1450.0

var health := 60
var internal_injury := 0.0
var contact_cooldown := 0.0
var current_phase := 1
var state: State = State.IDLE
var state_timer := 0.0
var state_duration := 0.5
var flash_left := 0.0
var hit_invulnerability_left := 0.0
var death_elapsed := 0.0

var spawn_position := Vector2.ZERO
var velocity := Vector2.ZERO
var facing := 1.0
var move_index := 0
var barrage_shots_left := 0
var barrage_shot_cooldown := 0.0

var active_shockwaves: Array[Dictionary] = []
var active_projectiles: Array[Dictionary] = []
var roar_ring_radius := 0.0
var roar_ring_alpha := 0.0

var _sam_ref: CharacterBody2D
var _ray_query := PhysicsRayQueryParameters2D.new()
var _last_modulate := Color.WHITE

@onready var hurtbox: Area2D = $Hurtbox
@onready var visuals: Node2D = $Visuals

func _get_boss_save_key() -> String:
	if not boss_id.is_empty():
		return boss_id
	var scene_path := owner.scene_file_path if owner != null else ""
	return "%s:%s" % [scene_path, name]

func _ready() -> void:
	if not Engine.is_editor_hint():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.get("defeated_bosses") is Dictionary:
			if bool(gm.get("defeated_bosses").get(_get_boss_save_key(), false)):
				queue_free()
				return
		add_to_group("enemies")
		add_to_group("bosses")
	_ray_query.collision_mask = 1
	spawn_position = position
	health = maximum_health
	internal_injury = 0.0
	hit_invulnerability_left = 0.0
	current_phase = 1
	update_label()
	if not Engine.is_editor_hint():
		set_process(false)
		call_deferred("_snap_to_floor_initial")

	if not Engine.is_editor_hint():
		load("res://scenes/vfx/boss_feedback.gd").attach(self)

func add_internal_injury(amount: float) -> void:
	if health <= 0 or amount <= 0.0:
		return
	internal_injury = minf(float(health), internal_injury + amount)
	update_label()

func _set_visual_modulate(col: Color) -> void:
	if _last_modulate != col:
		_last_modulate = col
		visuals.modulate = col

func _raycast_world(from: Vector2, to: Vector2) -> Dictionary:
	if not is_inside_tree() or get_world_2d() == null:
		return {}
	_ray_query.from = from
	_ray_query.to = to
	return get_world_2d().direct_space_state.intersect_ray(_ray_query)

func _snap_to_floor_initial() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	await get_tree().physics_frame
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var hit := _raycast_world(global_position + Vector2(0.0, -60.0), global_position + Vector2(0.0, 420.0))
	if not hit.is_empty():
		global_position.y = hit.position.y
	if use_arena_bounds:
		global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
	spawn_position = position
	reset_physics_interpolation()

func _is_outside_arena_step(next_x: float) -> bool:
	if not use_arena_bounds:
		return false
	return next_x < arena_min_x or next_x > arena_max_x

func _clamp_to_arena() -> void:
	if use_arena_bounds:
		global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)

func _is_sam_in_arena(sam: CharacterBody2D) -> bool:
	if sam == null or bool(sam.get("is_dead")):
		return false
	if not use_arena_bounds:
		return global_position.distance_squared_to(sam.global_position) <= detection_range * detection_range
	return sam.global_position.x >= (arena_min_x - 160.0) and sam.global_position.x <= (arena_max_x + 110.0) and sam.global_position.y <= (global_position.y + 120.0) and sam.global_position.y >= (global_position.y - 1200.0)

func _is_wall_ahead(dir: float, dist := 28.0) -> bool:
	if use_arena_bounds:
		var test_x := global_position.x + dir * dist
		if test_x <= arena_min_x or test_x >= arena_max_x:
			return true
	var h1 := _raycast_world(
		global_position + Vector2(0.0, -45.0),
		global_position + Vector2(dir * (HALF_WIDTH + dist), -45.0)
	)
	if not h1.is_empty():
		return true
	var h2 := _raycast_world(
		global_position + Vector2(0.0, -120.0),
		global_position + Vector2(dir * (HALF_WIDTH + dist), -120.0)
	)
	return not h2.is_empty()

func _is_ledge_ahead(dir: float) -> bool:
	var probe_x := global_position.x + dir * (HALF_WIDTH + 24.0)
	var hit := _raycast_world(
		Vector2(probe_x, global_position.y - 24.0),
		Vector2(probe_x, global_position.y + 64.0)
	)
	return hit.is_empty()

func _move_grounded(dx: float, stop_at_ledge := true) -> bool:
	if absf(dx) < 0.001:
		return false
	var dir := signf(dx)
	if _is_outside_arena_step(global_position.x + dx):
		_clamp_to_arena()
		return true
	if _is_wall_ahead(dir, absf(dx) + 12.0):
		return true
	if stop_at_ledge and _is_ledge_ahead(dir):
		return true
	global_position.x += dx
	_clamp_to_arena()
	var floor_hit := _raycast_world(
		global_position + Vector2(0.0, -40.0),
		global_position + Vector2(0.0, 48.0)
	)
	if not floor_hit.is_empty():
		global_position.y = floor_hit.position.y
	return false

func _find_sam() -> CharacterBody2D:
	if is_instance_valid(_sam_ref):
		return _sam_ref
	if not is_inside_tree():
		return null
	_sam_ref = get_tree().get_first_node_in_group("player") as CharacterBody2D
	return _sam_ref

func receive_hit(amount: int, _direction: Vector2, _point: Vector2) -> bool:
	if health <= 0 or state == State.DEAD or hit_invulnerability_left > 0.00001:
		return false
	var actual_dmg := maxi(1, int(ceil(amount * 0.5))) if state == State.PHASE_TRANSITION else amount
	health = maxi(0, health - actual_dmg)
	internal_injury = minf(internal_injury, float(health))
	hit_invulnerability_left = hit_invulnerability_duration
	flash_left = 0.09
	_set_visual_modulate(Color(3.0, 3.0, 3.0, 1.0))
	set_process(true)
	visuals.play_hit()
	update_label()
	damaged.emit(actual_dmg)

	if health == 0:
		_enter_dead_state()
		return true

	if current_phase == 1 and health <= int(maximum_health * 0.5) and state != State.PHASE_TRANSITION:
		_start_phase_transition()
	elif state == State.IDLE:
		_enter_state(State.STALK, 0.35)
	return true

func _enter_dead_state() -> void:
	state = State.DEAD
	velocity = Vector2.ZERO
	internal_injury = 0.0
	active_shockwaves.clear()
	active_projectiles.clear()
	roar_ring_alpha = 0.0
	if has_node("/root/GameManager"):
		var gm := get_node("/root/GameManager")
		if gm.get("defeated_bosses") is Dictionary:
			gm.get("defeated_bosses")[_get_boss_save_key()] = true
		gm.award_enemy_energy(3)
	update_label()
	defeated.emit()

func _start_phase_transition() -> void:
	current_phase = 2
	move_index = 0
	velocity = Vector2.ZERO
	roar_ring_radius = 20.0
	roar_ring_alpha = 0.95
	_enter_state(State.PHASE_TRANSITION, 1.25)
	update_label()
	phase_changed.emit(2)

func _enter_state(new_state: State, duration: float) -> void:
	state = new_state
	state_timer = duration
	state_duration = maxf(0.01, duration)

func _spawn_ground_shockwaves(speed: float, height: float, width: float) -> void:
	for dir in [-1.0, 1.0]:
		active_shockwaves.append({
			"world_pos": global_position + Vector2(dir * 65.0, 0.0),
			"dir": dir,
			"speed": speed,
			"h": height,
			"w": width,
			"life": 2.4
		})

func _spawn_plasma_orb(world_origin: Vector2, vel: Vector2, radius := 14.0) -> void:
	active_projectiles.append({
		"world_pos": world_origin,
		"vel": vel,
		"r": radius,
		"life": 3.8
	})

func _fire_aimed_fan(sam: CharacterBody2D, count: int, spread_deg: float, speed: float) -> void:
	get_node("/root/GameManager").play_sfx("monster_laser",0.02,global_position)
	var origin := global_position + Vector2(0.0, -108.0)
	var base_dir := Vector2(facing, 0.15).normalized()
	if sam != null:
		var to_sam := (sam.global_position + Vector2(0.0, 24.0)) - origin
		if to_sam.length_squared() > 1.0:
			base_dir = to_sam.normalized()
	var half_count := (count - 1) * 0.5
	for i in range(count):
		var angle_ofs := deg_to_rad((i - half_count) * spread_deg)
		var dir := base_dir.rotated(angle_ofs)
		_spawn_plasma_orb(origin, dir * speed, 14.0)

func _fire_radial_ring(count: int, speed: float) -> void:
	get_node("/root/GameManager").play_sfx("monster_laser",0.02,global_position)
	var origin := global_position + Vector2(0.0, -108.0)
	for i in range(count):
		var ang := (TAU * float(i)) / float(count)
		_spawn_plasma_orb(origin, Vector2(cos(ang), sin(ang)) * speed, 13.0)

func _update_hazards_and_contact(dt: float, sam: CharacterBody2D) -> void:
	if contact_cooldown > 0.0:
		contact_cooldown = maxf(0.0, contact_cooldown - dt)
	var sam_alive: bool = sam != null and not bool(sam.get("is_dead"))
	var sam_vulnerable: bool = sam_alive and not bool(sam.get("is_invincible")) and contact_damage > 0 and contact_cooldown <= 0.0
	var sam_center: Vector2 = (sam.global_position + Vector2(0.0, 28.0)) if sam_alive else Vector2.ZERO

	# 1. Boss body contact damage
	if sam_vulnerable:
		var dx := absf(sam_center.x - global_position.x)
		var dy := sam_center.y - (global_position.y - 92.0)
		if dx <= 86.0 and absf(dy) <= 88.0:
			if sam.has_method("take_damage"):
				contact_cooldown = 0.45
				sam.take_damage(contact_damage, global_position)
				sam_vulnerable = false

	# 2. Update ground shockwaves
	for i in range(active_shockwaves.size() - 1, -1, -1):
		var w: Dictionary = active_shockwaves[i]
		var life_left: float = float(w["life"]) - dt
		w["life"] = life_left
		var step_x: float = float(w["dir"]) * float(w["speed"]) * dt
		var wpos: Vector2 = w["world_pos"]
		wpos.x += step_x
		if use_arena_bounds and (wpos.x < arena_min_x - 60.0 or wpos.x > arena_max_x + 60.0):
			active_shockwaves.remove_at(i)
			continue
		var f_hit := _raycast_world(wpos + Vector2(0.0, -30.0), wpos + Vector2(0.0, 40.0))
		if f_hit.is_empty() or life_left <= 0.0:
			active_shockwaves.remove_at(i)
			continue
		wpos.y = f_hit.position.y
		w["world_pos"] = wpos
		w["x"] = wpos.x - global_position.x
		w["y"] = wpos.y - global_position.y

		if sam_vulnerable:
			var wh: float = float(w["h"])
			var ww: float = float(w["w"])
			if absf(sam_center.x - wpos.x) <= ww * 0.65 and sam_center.y >= (wpos.y - wh) and sam_center.y <= (wpos.y + 16.0):
				if sam.has_method("take_damage"):
					contact_cooldown = 0.45
					sam.take_damage(contact_damage, wpos)
					sam_vulnerable = false

	# 3. Update plasma orbs
	for i in range(active_projectiles.size() - 1, -1, -1):
		var orb: Dictionary = active_projectiles[i]
		var life_left: float = float(orb["life"]) - dt
		orb["life"] = life_left
		var opos: Vector2 = (orb["world_pos"] as Vector2) + (orb["vel"] as Vector2) * dt
		if use_arena_bounds and (opos.x < arena_min_x - 80.0 or opos.x > arena_max_x + 80.0):
			active_projectiles.remove_at(i)
			continue
		orb["world_pos"] = opos
		orb["pos"] = opos - global_position
		if life_left <= 0.0:
			active_projectiles.remove_at(i)
			continue

		if sam_alive and not bool(sam.get("is_invincible")):
			var hit_r: float = float(orb["r"]) + 16.0
			if sam_center.distance_squared_to(opos) <= hit_r * hit_r:
				if sam.has_method("take_damage"):
					sam.take_damage(contact_damage, opos)
				active_projectiles.remove_at(i)

func _choose_next_attack(sam: CharacterBody2D) -> void:
	if sam != null and absf(sam.global_position.x - global_position.x) > 4.0:
		facing = signf(sam.global_position.x - global_position.x)

	if current_phase == 1:
		var choice := move_index % 3
		move_index += 1
		match choice:
			0:
				_enter_state(State.P1_SLAM_WINDUP, 0.62)
			1:
				_enter_state(State.P1_CHARGE_WINDUP, 0.52)
			2:
				_enter_state(State.P1_LEAP_WINDUP, 0.45)
	else:
		var choice := move_index % 4
		move_index += 1
		match choice:
			0:
				barrage_shots_left = 2
				_enter_state(State.P2_BARRAGE_WINDUP, 0.48)
			1:
				_enter_state(State.P2_METEOR_LEAP, 0.55)
				var raw_target_x := sam.global_position.x if sam != null else (global_position.x + facing * 180.0)
				if use_arena_bounds:
					raw_target_x = clampf(raw_target_x, arena_min_x, arena_max_x)
				var dx := clampf(raw_target_x - global_position.x, -420.0, 420.0)
				velocity = Vector2(dx / 0.55, -780.0)
			2:
				_enter_state(State.P2_STAMPEDE_1, 0.72)
			3:
				roar_ring_radius = 185.0
				roar_ring_alpha = 0.35
				_enter_state(State.P2_NOVA_CHARGE, 0.58)

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	hit_invulnerability_left = maxf(0.0, hit_invulnerability_left - dt)
	if health <= 0 or state == State.DEAD:
		visuals.sync_visuals(facing, current_phase, "DEAD", 1.0, true, active_shockwaves, active_projectiles, 0.0, 0.0)
		return
	if not ai_enabled:
		visuals.sync_visuals(facing, current_phase, "IDLE", 0.0, false, active_shockwaves, active_projectiles, 0.0, 0.0)
		return

	var sam := _find_sam()
	if sam != null:
		var sleeping := global_position.distance_squared_to(sam.global_position) > active_distance * active_distance and state == State.IDLE
		visuals.set_process(not sleeping)
		if sleeping:
			return

	_update_hazards_and_contact(dt, sam)

	if roar_ring_alpha > 0.0 and state != State.P2_NOVA_CHARGE:
		roar_ring_radius += 420.0 * dt
		roar_ring_alpha = maxf(0.0, roar_ring_alpha - 1.4 * dt)

	state_timer = maxf(0.0, state_timer - dt)
	var progress: float = 1.0 - (state_timer / state_duration)
	var visual_action := "IDLE"
	var sam_alive: bool = sam != null and not bool(sam.get("is_dead"))
	var sam_in_arena: bool = _is_sam_in_arena(sam)

	match state:
		State.IDLE:
			visual_action = "IDLE"
			if sam_in_arena:
				facing = signf(sam.global_position.x - global_position.x) if sam.global_position.x != global_position.x else facing
				_enter_state(State.STALK, 0.40)

		State.STALK:
			visual_action = "WALK"
			if not sam_in_arena:
				_enter_state(State.IDLE, 0.4)
			else:
				if absf(sam.global_position.x - global_position.x) > 8.0:
					facing = signf(sam.global_position.x - global_position.x)
				var walk_spd := phase2_walk_speed if current_phase == 2 else phase1_walk_speed
				_move_grounded(facing * walk_spd * dt, true)
				if state_timer <= 0.0 or absf(sam.global_position.x - global_position.x) <= 230.0:
					_choose_next_attack(sam)

		State.RECOVERY:
			visual_action = "IDLE"
			if state_timer <= 0.0:
				_enter_state(State.STALK, 0.35 if current_phase == 2 else 0.60)

		State.P1_SLAM_WINDUP:
			visual_action = "WINDUP_SLAM"
			if state_timer <= 0.0:
				_spawn_ground_shockwaves(390.0, 66.0, 36.0)
				_enter_state(State.P1_SLAM_IMPACT, 0.38)

		State.P1_SLAM_IMPACT:
			visual_action = "SLAM_IMPACT"
			if state_timer <= 0.0:
				_enter_state(State.RECOVERY, 0.70)

		State.P1_CHARGE_WINDUP:
			visual_action = "WINDUP_CHARGE"
			if sam_alive and absf(sam.global_position.x - global_position.x) > 8.0:
				facing = signf(sam.global_position.x - global_position.x)
			if state_timer <= 0.0:
				_enter_state(State.P1_CHARGE_RUN, 0.90)

		State.P1_CHARGE_RUN:
			visual_action = "CHARGE"
			var blocked := _move_grounded(facing * phase1_charge_speed * dt, true)
			if blocked or state_timer <= 0.0:
				_enter_state(State.RECOVERY, 0.75)

		State.P1_LEAP_WINDUP:
			visual_action = "WINDUP_CHARGE"
			if state_timer <= 0.0:
				var raw_target_x := sam.global_position.x if sam_alive else (global_position.x + facing * 220.0)
				if use_arena_bounds:
					raw_target_x = clampf(raw_target_x, arena_min_x, arena_max_x)
				var dx := clampf(raw_target_x - global_position.x, -380.0, 380.0)
				velocity = Vector2(dx / 0.68, -640.0)
				_enter_state(State.P1_LEAP_AIR, 1.2)

		State.P1_LEAP_AIR:
			visual_action = "LEAP_AIR"
			velocity.y += GRAVITY * dt
			var next_x := global_position.x + velocity.x * dt
			if not _is_outside_arena_step(next_x) and not _is_wall_ahead(signf(velocity.x), absf(velocity.x * dt) + 10.0):
				global_position.x = next_x
			_clamp_to_arena()
			global_position.y += velocity.y * dt
			if velocity.y > 0.0:
				var hit := _raycast_world(global_position + Vector2(0.0, -35.0), global_position + Vector2(0.0, 24.0))
				if not hit.is_empty():
					global_position.y = hit.position.y
					velocity = Vector2.ZERO
					_spawn_ground_shockwaves(350.0, 54.0, 32.0)
					_enter_state(State.P1_SLAM_IMPACT, 0.35)

		State.PHASE_TRANSITION:
			visual_action = "PHASE_ROAR"
			if state_timer <= 0.0:
				_fire_radial_ring(8, 320.0)
				_spawn_ground_shockwaves(460.0, 78.0, 38.0)
				_enter_state(State.STALK, 0.25)

		State.P2_BARRAGE_WINDUP:
			visual_action = "REACTOR_BARRAGE"
			if sam_alive and absf(sam.global_position.x - global_position.x) > 8.0:
				facing = signf(sam.global_position.x - global_position.x)
			if state_timer <= 0.0:
				_fire_aimed_fan(sam, 5, 13.0, 380.0)
				barrage_shots_left -= 1
				barrage_shot_cooldown = 0.32
				_enter_state(State.P2_BARRAGE_FIRE, 0.50)

		State.P2_BARRAGE_FIRE:
			visual_action = "REACTOR_BARRAGE"
			barrage_shot_cooldown -= dt
			if barrage_shots_left > 0 and barrage_shot_cooldown <= 0.0:
				_fire_aimed_fan(sam, 4, 10.0, 420.0)
				barrage_shots_left -= 1
			if state_timer <= 0.0:
				_enter_state(State.RECOVERY, 0.45)

		State.P2_METEOR_LEAP:
			visual_action = "LEAP_AIR"
			velocity.y += GRAVITY * 0.85 * dt
			var next_x := global_position.x + velocity.x * dt
			if not _is_outside_arena_step(next_x) and not _is_wall_ahead(signf(velocity.x), absf(velocity.x * dt) + 12.0):
				global_position.x = next_x
			_clamp_to_arena()
			global_position.y += velocity.y * dt
			if state_timer <= 0.0 or velocity.y >= 0.0:
				velocity = Vector2(0.0, 960.0)
				_enter_state(State.P2_METEOR_DROP, 1.0)

		State.P2_METEOR_DROP:
			visual_action = "WINDUP_SLAM"
			global_position.y += velocity.y * dt
			_clamp_to_arena()
			var hit := _raycast_world(global_position + Vector2(0.0, -45.0), global_position + Vector2(0.0, 32.0))
			if not hit.is_empty():
				global_position.y = hit.position.y
				velocity = Vector2.ZERO
				_spawn_ground_shockwaves(500.0, 84.0, 42.0)
				_fire_aimed_fan(sam, 3, 22.0, 360.0)
				_enter_state(State.P1_SLAM_IMPACT, 0.32)

		State.P2_STAMPEDE_1:
			visual_action = "CHARGE"
			var blocked := _move_grounded(facing * phase2_charge_speed * dt, true)
			if blocked or state_timer <= 0.0:
				facing = -facing
				if sam_alive and absf(sam.global_position.x - global_position.x) > 12.0:
					facing = signf(sam.global_position.x - global_position.x)
				_enter_state(State.P2_STAMPEDE_TURN, 0.24)

		State.P2_STAMPEDE_TURN:
			visual_action = "WINDUP_CHARGE"
			if state_timer <= 0.0:
				_enter_state(State.P2_STAMPEDE_2, 0.70)

		State.P2_STAMPEDE_2:
			visual_action = "CHARGE"
			var blocked := _move_grounded(facing * (phase2_charge_speed * 1.08) * dt, true)
			if blocked or state_timer <= 0.0:
				_enter_state(State.RECOVERY, 0.50)

		State.P2_NOVA_CHARGE:
			visual_action = "PHASE_ROAR"
			roar_ring_radius = lerpf(185.0, 45.0, progress)
			roar_ring_alpha = 0.35 + progress * 0.45
			if state_timer <= 0.0:
				roar_ring_radius = 40.0
				roar_ring_alpha = 0.95
				_fire_radial_ring(8, 360.0)
				if sam_alive and not bool(sam.get("is_invincible")) and global_position.distance_squared_to(sam.global_position) <= 195.0 * 195.0:
					if sam.has_method("take_damage"):
						sam.take_damage(contact_damage, global_position)
				_enter_state(State.P2_NOVA_BURST, 0.38)

		State.P2_NOVA_BURST:
			visual_action = "SLAM_IMPACT"
			if state_timer <= 0.0:
				_enter_state(State.RECOVERY, 0.48)

	_clamp_to_arena()
	visuals.sync_visuals(
		facing,
		current_phase,
		visual_action,
		progress,
		false,
		active_shockwaves,
		active_projectiles,
		roar_ring_radius,
		roar_ring_alpha
	)

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if flash_left > 0.0:
		flash_left = maxf(0.0, flash_left - dt)
	if flash_left <= 0.0:
		_set_visual_modulate(Color(0.35, 0.35, 0.35, 0.85) if health <= 0 else Color.WHITE)
		if health > 0:
			set_process(false)
	if health <= 0:
		death_elapsed += dt
		if death_elapsed >= 3.0:
			hide()
			set_process(false)
			set_physics_process(false)
			process_mode = Node.PROCESS_MODE_DISABLED

func get_boss_title() -> String:
	return "M8" if custom_boss_title.is_empty() else custom_boss_title

func update_label() -> void:
	if has_node("HealthLabel"):
		# Máu boss hiển thị ở thanh trên đầu màn hình (boss_bar.gd); chỉ giữ chữ khi xem trong editor.
		$HealthLabel.visible = Engine.is_editor_hint()
		var inj_str := (" [Nội thương: %.0f]" % internal_injury) if internal_injury > 0.1 and health > 0 else ""
		if health <= 0:
			$HealthLabel.text = "M8 · %d / %d" % [0, maximum_health]
		else:
			$HealthLabel.text = "M8 · %d / %d" % [health, maximum_health]

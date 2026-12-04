extends CharacterBody2D

var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref

signal health_changed(current_hp: int, max_hp: int)
signal respawned
signal jump_started(is_air_jump: bool)
signal impact_feedback(kind: StringName, origin: Vector2, source: Vector2, airborne: bool, dashing: bool, fatal: bool)

# Nine Sols scale conversion (docs/nine_sols/NineSols-PlayerCameraCombat-Study.md):
# - WORLD_U = 2.95 px/u maps Nine Sols world units (CatanaStat movement/combat/camera) to world geometry.
# - BODY_U  = 1.80 px/u maps Nine Sols PPlayer collider (10x30 u -> 18x54 px) & hurtbox (12x34 u -> 21.6x61.2 px).
const WORLD_U := 2.95
const BODY_U := 1.80
const U := WORLD_U
const ACTION_FX := preload("res://scenes/vfx/sam/sam_action_feedback.gd")
const PLATFORM_HINT := preload("res://scenes/vfx/sam/platform_hint.gd")

@export_group("Nine Sols CatanaStat (World Units u)")
@export var max_run_u := 150.0
@export var max_sprint_u := 240.0
@export var run_accel_u := 1000.0
@export var run_reduce_u := 1000.0
@export var air_accel_factor := 1.0
@export var air_reduce_factor := 0.65
@export var gravity_u := 900.0
@export var half_gravity_threshold_u := 40.0
@export var max_fall_u := 276.0
@export var fast_max_fall_u := 240.0
@export var jump_speed_u := 209.0
@export var var_jump_time := 0.15
@export var jump_h_boost_u := 40.0
@export var air_jump_speed_u := 165.0
@export var double_jump_enabled := false
@export var air_jump_var_time := 0.10
@export var jump_grace_time := 0.10
@export var jump_buffer_time := 0.13
@export var roll_speed_u := 400.0
@export var roll_duration := 0.26
@export var roll_cancel_time := 0.2166667
@export var roll_cooldown := 0.55
@export var dash_buffer_time := 0.15

# Derived pixel-space properties (kept compatible with tests/inspectors)
var run_speed: float:
	get: return max_run_u * WORLD_U
var jump_speed: float:
	get: return jump_speed_u * WORLD_U
var gravity: float:
	get: return gravity_u * WORLD_U
var max_fall_speed: float:
	get: return max_fall_u * WORLD_U
var dash_speed: float:
	get: return roll_speed_u * WORLD_U
var dash_duration: float:
	get: return roll_duration
var dash_cooldown: float:
	get: return roll_cooldown

@export_group("Health")
@export var max_hp: int = 5
@export var hp_per_heart: float = 20.0
@export var invincibility_duration: float = 0.85
@export var hurt_control_lock: float = 0.22
@export var knockback_force_x: float = 120.0 * WORLD_U
@export var knockback_force_y: float = -110.0 * WORLD_U

@export_group("Platforming VFX")
@export_range(0.0, 1.0, 0.05) var platform_hint_gain := 1.0
@export_group("")
var _action_fx: Node2D
var _platform_hint: Node2D

var hp: int = 5
var max_hp_points: float = 100.0
var hp_points: float = 100.0

var is_hurt := false
var is_invincible := false
var invincibility_timer := 0.0
var hurt_timer := 0.0

var facing := 1.0
var is_dead := false
var death_left := 0.0
var menu_input_lock := 0.0
var is_sprinting := false
var opening_slow_walk_mode := false
@export var opening_slow_walk_speed := 140.0

var pogo_left := 0.0
var pogo_velocity := 216.0 * WORLD_U
var attack_recoil_left := 0.0
var attack_recoil_velocity := 0.0
var combat_lunge_left := 0.0
var combat_lunge_velocity := Vector2.ZERO

@onready var combat: Node2D = $Combat
var var_jump_timer := 0.0
var var_jump_speed_current := 0.0
var _jump_ascent := false
var jump_buffer := 0.0
var dash_buffer := 0.0
var _drop_platforms: Array[PhysicsBody2D] = []
var _drop_query := PhysicsShapeQueryParameters2D.new()
# Presentation reads the attempted velocity before move_and_slide resolves contact.
var floor_approach_velocity := Vector2.ZERO
var ledge_time_left := 0.0
var dash_left := 0.0
var dash_elapsed := 0.0
var cooldown := 0.0
var air_dashed := false
var doubled := false
var entry_axis := 0.0
var entry_axis_left := 0.0
var _last_safe_platform_pos := Vector2.ZERO
var _has_last_safe_platform_pos := false
var _safe_check_shape := RectangleShape2D.new()
var _safe_check_query := PhysicsShapeQueryParameters2D.new()

func begin_room_entry(dir: float, duration: float = 0.2) -> void:
	entry_axis = dir
	entry_axis_left = duration
	_has_last_safe_platform_pos = false
	if dir != 0.0:
		facing = dir
	dash_left = 0.0
	dash_elapsed = 0.0
	pogo_left = 0.0
	attack_recoil_left = 0.0
	combat_lunge_left = 0.0
	if is_instance_valid(combat):
		combat.cancel_attack()
	if is_instance_valid(_action_fx):
		_action_fx.clear_visuals()
	if is_instance_valid(_platform_hint):
		_platform_hint.clear_visuals()

@export var respawn_position := Vector2(320, 400)
@export var fall_reset_y := 1100.0
@onready var visuals: Node2D = $Visuals
@onready var debug_overlay: Node2D = $DebugOverlay

func _ready() -> void:
	if has_node("/root/GameManager"):
		max_hp += int(progression.get("bonus_max_hp"))
	max_hp_points = float(max_hp) * hp_per_heart
	hp_points = max_hp_points
	_sync_hearts_from_points()
	_action_fx = ACTION_FX.new()
	_action_fx.name = "ActionFeedback"
	add_child(_action_fx)
	_platform_hint = PLATFORM_HINT.new()
	_platform_hint.name = "PlatformHint"
	add_child(_platform_hint)

# Exact 3-keyframe Cubic Hermite Spline from Nine Sols CatanaStat.RollSpeedCurve (PID=73953):
# Key 0: (t=0.0,    v=1.3804, out_slope=0.0)
# Key 1: (t=0.4534, v=1.0736, in_slope=-1.6820, out_slope=-1.6820)
# Key 2: (t=1.0,    v=0.2512, in_slope=0.0)
static func eval_roll_speed_curve(t_norm: float) -> float:
	var t := clampf(t_norm, 0.0, 1.0)
	if t <= 0.4534:
		return _hermite_segment(t, 0.0, 1.3804, 0.0, 0.4534, 1.0736, -1.6820)
	return _hermite_segment(t, 0.4534, 1.0736, -1.6820, 1.0, 0.2512, 0.0)

static func _hermite_segment(t: float, t0: float, v0: float, m0: float, t1: float, v1: float, m1: float) -> float:
	var dt := maxf(0.0001, t1 - t0)
	var u := clampf((t - t0) / dt, 0.0, 1.0)
	var u2 := u * u
	var u3 := u2 * u
	var h00 := 2.0 * u3 - 3.0 * u2 + 1.0
	var h10 := u3 - 2.0 * u2 + u
	var h01 := -2.0 * u3 + 3.0 * u2
	var h11 := u3 - u2
	return h00 * v0 + h10 * dt * m0 + h01 * v1 + h11 * dt * m1

func is_god_mode() -> bool:
	return progression != null and bool(progression.get("god_mode_enabled"))

func set_debug_enabled(enabled: bool) -> void:
	debug_overlay.visible = enabled
	combat.debug_enabled = enabled

func apply_paralysis(duration: float) -> bool:
	if is_dead or is_invincible or is_god_mode() or duration <= 0.0 or menu_input_lock > 0.0:
		return false
	menu_input_lock = duration
	var effect := Node2D.new()
	effect.set_script(preload("res://scenes/actors/sam/paralysis_vfx.gd"))
	effect.duration = duration
	add_child(effect)
	velocity.x = 0.0
	dash_left = 0.0
	dash_elapsed = 0.0
	is_sprinting = false
	pogo_left = 0.0
	attack_recoil_left = 0.0
	combat_lunge_left = 0.0
	jump_buffer = 0.0
	var_jump_timer = 0.0
	if is_instance_valid(combat):
		combat.cancel_attack()
	return true

func _sync_hearts_from_points() -> void:
	max_hp_points = float(max_hp) * hp_per_heart
	hp_points = clampf(hp_points, 0.0, max_hp_points)
	hp = clampi(int(ceil(hp_points / hp_per_heart - 0.0001)), 0, max_hp)
	if hp_points > 0.0 and hp == 0:
		hp = 1
	health_changed.emit(hp, max_hp)

func heal(amount: int) -> int:
	if is_dead or amount <= 0:
		return 0
	var before_hp := hp
	hp_points = minf(max_hp_points, hp_points + float(amount) * hp_per_heart)
	_sync_hearts_from_points()
	return maxi(1, hp - before_hp)

func take_damage(amount: int, source_position: Vector2 = global_position, parryable: bool = true, feedback_kind: StringName = &"hit") -> void:
	if is_god_mode():
		if hp_points < max_hp_points:
			hp_points = max_hp_points
			_sync_hearts_from_points()
		return
	if is_dead or amount <= 0:
		return
	# 0-frame Parry interception
	if parryable and is_instance_valid(combat) and combat.has_method("try_deflect_incoming_attack"):
		if combat.try_deflect_incoming_attack(amount, source_position):
			return
	if is_invincible:
		return
	var direct_pts := float(amount) * hp_per_heart
	hp_points = maxf(0.0, hp_points - direct_pts)
	_sync_hearts_from_points()
	if hp_points <= 0.0:
		die(feedback_kind, source_position)
		return
	impact_feedback.emit(feedback_kind, global_position, source_position, not is_on_floor(), dash_left > 0.0, false)
	is_hurt = true
	is_invincible = true
	hurt_timer = hurt_control_lock
	invincibility_timer = invincibility_duration
	dash_left = 0.0
	dash_elapsed = 0.0
	is_sprinting = false
	pogo_left = 0.0
	attack_recoil_left = 0.0
	combat_lunge_left = 0.0
	var_jump_timer = 0.0
	if is_instance_valid(combat):
		combat.cancel_attack()
	velocity.x = knockback_force_x if source_position.x < global_position.x else -knockback_force_x
	velocity.y = knockback_force_y
	if is_instance_valid(visuals):
		visuals.modulate.a = 0.6

func on_enter_hazard_zone(is_instant_kill: bool = false, feedback_kind: StringName = &"trap", source: Vector2 = Vector2.INF) -> void:
	if is_dead:
		return
	update_respawn_to_nearest_platform()
	if not is_instant_kill:
		take_hazard_damage(1, feedback_kind, source)
	else:
		die(feedback_kind, source)

func update_respawn_to_nearest_platform() -> void:
	var target_pos := _last_safe_platform_pos if _has_last_safe_platform_pos else find_nearest_platform_position(global_position)
	var parent_2d := get_parent() as Node2D
	respawn_position = parent_2d.to_local(target_pos) if parent_2d != null else target_pos

func _collect_hazard_rects(root_node: Node) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if root_node == null:
		return rects
	for area in root_node.find_children("*", "Area2D", true, false):
		var a := area as Area2D
		if a == null or not a.is_visible_in_tree():
			continue
		var nm := String(a.name).to_lower()
		var scr: Script = a.get_script() as Script
		var spath := scr.resource_path.to_lower() if scr != null else ""
		if not ("hazard" in spath or "spike" in spath or "laser" in spath or "hazard" in nm or "spike" in nm or "deadzone" in nm or "laser" in nm):
			continue
		if "size" in a:
			var sz: Vector2 = a.get("size")
			rects.append(Rect2(a.global_position - sz * 0.5, sz).grow_individual(30.0, 50.0, 30.0, 30.0))
		elif a.has_node("CollisionShape2D"):
			var cs := a.get_node("CollisionShape2D") as CollisionShape2D
			if cs != null and cs.shape != null:
				var r: Rect2 = cs.global_transform * cs.shape.get_rect()
				rects.append(r.grow_individual(30.0, 50.0, 30.0, 30.0))
	return rects

func _is_candidate_safe(world_pt: Vector2, hazard_rects: Array[Rect2]) -> bool:
	for hr in hazard_rects:
		if hr.has_point(world_pt):
			return false
	if not is_inside_tree() or get_world_2d() == null:
		return true
	_safe_check_shape.size = Vector2(16.0, 44.0)
	_safe_check_query.shape = _safe_check_shape
	_safe_check_query.transform = Transform2D(0.0, world_pt + Vector2(0.0, 26.0))
	_safe_check_query.collision_mask = 1
	_safe_check_query.exclude = [get_rid()]
	var hits := get_world_2d().direct_space_state.intersect_shape(_safe_check_query, 4)
	return hits.is_empty()

func _record_safe_ground_position() -> void:
	for i in range(get_slide_collision_count()):
		var contact := get_slide_collision(i)
		if contact.get_normal().dot(up_direction) < 0.7:
			continue
		var body := contact.get_collider() as StaticBody2D
		if body == null or body.has_method("receive_hit"):
			continue
		var nm := String(body.name).to_lower()
		if nm.contains("pit") or nm.contains("spikebase") or nm.contains("deadzone") or nm.contains("hazard"):
			continue
		if body.constant_linear_velocity.length_squared() > 1.0 or "move_offset" in body:
			# Đối với platform di chuyển: chỉ cập nhật nếu bệ di chuyển sang ngang quá xa khỏi bệ tĩnh trước đó,
			# nhưng ưu tiên giữ bệ tĩnh cuối cùng để Sam không bị rơi xuống vực khi bệ đang trượt đi chỗ khác!
			return
		var cand := global_position
		if "size" in body:
			var sz: Vector2 = body.get("size")
			if sz.x >= 44.0:
				var margin := minf(28.0, sz.x * 0.35)
				var safe_x := clampf(global_position.x, body.global_position.x - sz.x * 0.5 + margin, body.global_position.x + sz.x * 0.5 - margin)
				var top_y := contact.get_position().y
				cand = Vector2(safe_x, top_y - 57.0)
		elif body.has_node("CollisionPolygon2D"):
			var cp := body.get_node("CollisionPolygon2D") as CollisionPolygon2D
			if cp != null and cp.polygon.size() >= 3:
				var top_y := contact.get_position().y
				var safe_x := global_position.x
				for idx in range(cp.polygon.size()):
					var p1 := cp.global_transform * cp.polygon[idx]
					var p2 := cp.global_transform * cp.polygon[(idx + 1) % cp.polygon.size()]
					if absf(p1.y - p2.y) <= 8.0 and absf(p2.x - p1.x) >= 44.0:
						var lx := minf(p1.x, p2.x) + 28.0
						var rx := maxf(p1.x, p2.x) - 28.0
						if global_position.x >= minf(p1.x, p2.x) - 24.0 and global_position.x <= maxf(p1.x, p2.x) + 24.0 and absf(minf(p1.y, p2.y) - top_y) <= 24.0:
							top_y = minf(p1.y, p2.y)
							safe_x = clampf(global_position.x, lx, rx)
							break
				cand = Vector2(safe_x, top_y - 57.0)
		_last_safe_platform_pos = cand
		_has_last_safe_platform_pos = true
		var parent_2d := get_parent() as Node2D
		respawn_position = parent_2d.to_local(cand) if parent_2d != null else cand
		return

func find_nearest_platform_position(fall_pos: Vector2) -> Vector2:
	var world := get_tree().get_first_node_in_group("world_controller") if is_inside_tree() else null
	var room_root: Node = world.get("current_room") if (world != null and "current_room" in world and is_instance_valid(world.get("current_room"))) else (get_tree().current_scene if is_inside_tree() else null)
	var hazard_rects := _collect_hazard_rects(room_root)
	var best_pos := respawn_position
	var best_score := INF

	if room_root != null:
		for node in room_root.find_children("*", "StaticBody2D", true, false):
			var sb := node as StaticBody2D
			if sb == null or not sb.is_visible_in_tree() or sb.collision_layer == 0 or sb.has_method("receive_hit"):
				continue
			var nm := String(sb.name).to_lower()
			if nm.contains("ceiling") or nm.contains("tran") or nm.contains("wall") or nm.contains("tuong") or nm.contains("vobao") or nm.contains("pit") or nm.contains("spikebase") or nm.contains("gate") or nm.contains("door") or nm.contains("boundary") or nm.contains("gioihan"):
				continue
			if "size" in sb:
				var sz: Vector2 = sb.get("size")
				if sz.x < 44.0 or sz.y > 360.0:
					continue
				var top_y: float = sb.global_position.y - sz.y * 0.5
				var margin: float = minf(32.0, sz.x * 0.35)
				var lx: float = sb.global_position.x - sz.x * 0.5 + margin
				var rx: float = sb.global_position.x + sz.x * 0.5 - margin
				for cx in [clampf(fall_pos.x, lx, rx), sb.global_position.x, lx, rx]:
					var cand := Vector2(cx, top_y - 57.0)
					if not _is_candidate_safe(cand, hazard_rects):
						continue
					var dx := absf(cand.x - fall_pos.x)
					var dy := absf(cand.y - fall_pos.y)
					var score := (dx * dx + (dy * 0.4) * (dy * 0.4)) * 0.85
					if score < best_score:
						best_score = score
						best_pos = cand
			elif sb.has_node("CollisionPolygon2D"):
				var cp := sb.get_node("CollisionPolygon2D") as CollisionPolygon2D
				if cp == null or cp.disabled or cp.polygon.size() < 3:
					continue
				var poly := cp.polygon
				for idx in range(poly.size()):
					var p1_loc := poly[idx]
					var p2_loc := poly[(idx + 1) % poly.size()]
					var p1 := cp.global_transform * p1_loc
					var p2 := cp.global_transform * p2_loc
					if absf(p1.y - p2.y) > 8.0 or absf(p2.x - p1.x) < 64.0:
						continue
					var mid_above := (p1_loc + p2_loc) * 0.5 + Vector2(0.0, -12.0)
					if Geometry2D.is_point_in_polygon(mid_above, poly):
						continue
					var top_y: float = minf(p1.y, p2.y)
					var margin: float = minf(36.0, absf(p2.x - p1.x) * 0.35)
					var lx: float = minf(p1.x, p2.x) + margin
					var rx: float = maxf(p1.x, p2.x) - margin
					for cx in [clampf(fall_pos.x, lx, rx), lx, rx]:
						var cand := Vector2(cx, top_y - 57.0)
						if not _is_candidate_safe(cand, hazard_rects):
							continue
						var dx := absf(cand.x - fall_pos.x)
						var dy := absf(cand.y - fall_pos.y)
						var score := dx * dx + (dy * 0.4) * (dy * 0.4)
						if score < best_score:
							best_score = score
							best_pos = cand

	if _has_last_safe_platform_pos and _is_candidate_safe(_last_safe_platform_pos, hazard_rects):
		var dx := absf(_last_safe_platform_pos.x - fall_pos.x)
		var dy := absf(_last_safe_platform_pos.y - fall_pos.y)
		var score := (dx * dx + (dy * 0.4) * (dy * 0.4)) * 0.85
		if score < best_score:
			best_score = score
			best_pos = _last_safe_platform_pos

	return best_pos

func take_hazard_damage(amount: int = 1, feedback_kind: StringName = &"trap", source: Vector2 = Vector2.INF) -> void:
	update_respawn_to_nearest_platform()
	if is_god_mode():
		if hp_points < max_hp_points:
			hp_points = max_hp_points
			_sync_hearts_from_points()
		return
	if is_dead:
		return
	var impact_at := global_position
	var airborne := not is_on_floor()
	var dashing := dash_left > 0.0
	if progression != null and bool(progression.get("in_skill_trial")):
		respawn(true)
		impact_feedback.emit(&"retry", impact_at, source, airborne, dashing, false)
		return
	var direct_pts := float(maxi(1, amount)) * hp_per_heart
	hp_points = maxf(0.0, hp_points - direct_pts)
	_sync_hearts_from_points()
	if hp_points <= 0.0:
		die(feedback_kind, source)
		return
	respawn(false)
	is_invincible = true
	invincibility_timer = invincibility_duration
	impact_feedback.emit(feedback_kind, impact_at, source, airborne, dashing, false)
	if is_instance_valid(visuals):
		visuals.modulate.a = 0.6

func respawn(restore_hp: bool = true) -> void:
	_clear_drop_through()
	_jump_ascent = false
	is_dead = false
	death_left = 0.0
	is_hurt = false
	hurt_timer = 0.0
	is_invincible = false
	invincibility_timer = 0.0
	is_sprinting = false
	combat_lunge_left = 0.0
	if is_instance_valid(visuals):
		visuals.modulate.a = 1.0
	if restore_hp or hp_points <= 0.0:
		hp_points = max_hp_points
	_sync_hearts_from_points()
	pogo_left = 0.0
	attack_recoil_left = 0.0
	if is_instance_valid(combat):
		combat.reset_combat()
	position = respawn_position
	velocity = Vector2.ZERO
	dash_left = 0.0
	dash_elapsed = 0.0
	var_jump_timer = 0.0
	jump_buffer = 0.0
	dash_buffer = 0.0
	ledge_time_left = 0.0
	cooldown = 0.0
	air_dashed = false
	doubled = false
	reset_physics_interpolation()
	respawned.emit()

func apply_pogo(speed: float, duration: float) -> void:
	_jump_ascent = true
	pogo_velocity = speed
	pogo_left = duration
	velocity.y = -speed
	var_jump_timer = 0.0
	air_dashed = false
	doubled = false

func apply_attack_recoil(speed: float, duration: float) -> void:
	attack_recoil_velocity = speed
	attack_recoil_left = duration

func apply_combat_lunge(vel: Vector2, duration: float) -> void:
	combat_lunge_velocity = vel
	combat_lunge_left = duration

func full_jump_height() -> float:
	var step := 1.0 / Engine.physics_ticks_per_second
	var speed := -jump_speed
	var hold := var_jump_time
	var height := 0.0
	while speed < 0.0:
		if hold > 0.0:
			hold = maxf(0.0, hold - step)
		else:
			speed += _jump_gravity(speed, true) * step
		height -= minf(speed, 0.0) * step
	return height

func _jump_gravity(vertical_speed: float, jump_held: bool) -> float:
	if jump_held and absf(vertical_speed) <= half_gravity_threshold_u * WORLD_U:
		return gravity * 0.5
	return gravity

func begin_jump(is_air_jump: bool = false) -> void:
	progression.play_sfx("double_jump" if is_air_jump else "jump",0.025)
	_jump_ascent = true
	pogo_left = 0.0
	dash_left = 0.0
	dash_elapsed = 0.0
	var launch_u := air_jump_speed_u if is_air_jump else jump_speed_u
	var hold_t := air_jump_var_time if is_air_jump else var_jump_time
	var_jump_speed_current = launch_u * WORLD_U
	var_jump_timer = hold_t
	jump_buffer = 0.0
	ledge_time_left = 0.0
	velocity.y = -var_jump_speed_current
	var axis := Input.get_axis(&"left", &"right")
	if not is_air_jump and axis != 0.0 and signf(axis) == signf(velocity.x):
		velocity.x += signf(axis) * (jump_h_boost_u * WORLD_U) * 0.35
	if is_instance_valid(visuals) and visuals.has_method("trigger_jump_launch"):
		visuals.trigger_jump_launch()
	jump_started.emit(is_air_jump)

func set_opening_slow_walk_mode(enabled: bool) -> void:
	opening_slow_walk_mode = enabled
	if enabled:
		is_sprinting = false
		dash_left = 0.0
		dash_elapsed = 0.0
		jump_buffer = 0.0
		dash_buffer = 0.0
		var_jump_timer = 0.0
		_jump_ascent = false
		pogo_left = 0.0
		attack_recoil_left = 0.0
		combat_lunge_left = 0.0
		if is_instance_valid(combat):
			combat.cancel_attack()

func suspend_menu_input() -> void:
	_jump_ascent = false
	dash_left = 0.0
	dash_elapsed = 0.0
	pogo_left = 0.0
	attack_recoil_left = 0.0
	combat_lunge_left = 0.0
	jump_buffer = 0.0
	dash_buffer = 0.0
	var_jump_timer = 0.0
	menu_input_lock = 0.12
	velocity.x = 0.0
	combat.reset_combat()
	for action in [&"left", &"right", &"jump", &"dash", &"attack", &"parry", &"bow", &"look_up", &"look_down"]:
		if InputMap.has_action(action):
			Input.action_release(action)

func die(feedback_kind: StringName = &"hit", source: Vector2 = Vector2.INF) -> void:
	_clear_drop_through()
	if is_god_mode():
		respawn(true)
		return
	if is_dead:
		return
	impact_feedback.emit(feedback_kind, global_position, source, not is_on_floor(), dash_left > 0.0, true)
	is_dead = true
	is_hurt = false
	is_invincible = false
	invincibility_timer = 0.0
	hurt_timer = 0.0
	if is_instance_valid(visuals):
		visuals.modulate.a = 1.0
	hp_points = 0.0
	_sync_hearts_from_points()
	death_left = 0.65
	velocity = Vector2.ZERO
	combat.reset_combat()

func _unhandled_input(event: InputEvent) -> void:
	if is_dead or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_F or event.keycode == KEY_F):
		if has_node("/root/GameManager") and progression.has_method("activate_f_heal"):
			if progression.activate_f_heal(self):
				get_viewport().set_input_as_handled()
				return

func _physics_process(dt: float) -> void:
	_update_drop_through()
	if is_dead:
		death_left -= dt
		visuals.set_pose(facing, false)
		if death_left <= 0.0:
			respawn(true)
		return

	if hurt_timer > 0.0:
		hurt_timer = maxf(0.0, hurt_timer - dt)
		if hurt_timer <= 0.0:
			is_hurt = false
	if invincibility_timer > 0.0:
		invincibility_timer = maxf(0.0, invincibility_timer - dt)
		if invincibility_timer <= 0.0:
			is_invincible = false
			if is_instance_valid(visuals):
				visuals.modulate.a = 1.0

	if menu_input_lock > 0.0:
		menu_input_lock = maxf(0.0, menu_input_lock - dt)
		velocity.x = 0.0
		velocity.y = minf(velocity.y + gravity * dt, max_fall_speed)
		_move_with_floor_sample()
		visuals.set_pose(facing, false)
		return

	if is_hurt:
		_jump_ascent = false
		velocity.y = minf(velocity.y + gravity * dt, max_fall_speed)
		_move_with_floor_sample()
		visuals.set_pose(facing, false)
		return

	if opening_slow_walk_mode:
		var slow_axis := Input.get_axis(&"left", &"right")
		if slow_axis != 0.0:
			facing = signf(slow_axis)
		is_sprinting = false
		jump_buffer = 0.0
		dash_buffer = 0.0
		var_jump_timer = 0.0
		_jump_ascent = false
		dash_left = 0.0
		dash_elapsed = 0.0
		velocity.x = move_toward(velocity.x, slow_axis * opening_slow_walk_speed, 720.0 * dt)
		velocity.y = minf(velocity.y + gravity * dt, max_fall_speed)
		_move_with_floor_sample()
		if is_on_floor():
			ledge_time_left = jump_grace_time
			_record_safe_ground_position()
		else:
			ledge_time_left = maxf(0.0, ledge_time_left - dt)
		visuals.set_pose(facing, false)
		return

	var axis := Input.get_axis(&"left", &"right")
	if entry_axis_left > 0.0:
		# Vừa qua cửa phòng: tự bước thêm vài bước ra khỏi cửa như Hollow Knight.
		entry_axis_left = maxf(0.0, entry_axis_left - dt)
		axis = entry_axis
	cooldown = maxf(0.0, cooldown - dt)

	# Nine Sols JumpBufferTime = 0.13s & DashBufferTime = 0.15s
	if Input.is_action_just_pressed(&"jump"):
		jump_buffer = jump_buffer_time
	else:
		jump_buffer = maxf(0.0, jump_buffer - dt)

	if Input.is_action_just_pressed(&"dash"):
		dash_buffer = dash_buffer_time
	else:
		dash_buffer = maxf(0.0, dash_buffer - dt)

	# Nine Sols JumpGraceTime (coyote time) = 0.10s
	if is_on_floor():
		_jump_ascent = false
		ledge_time_left = jump_grace_time
		air_dashed = false
		doubled = false
		_record_safe_ground_position()
	else:
		ledge_time_left = maxf(0.0, ledge_time_left - dt)
		is_sprinting = false

	if Input.is_action_just_pressed(&"jump") and Input.get_action_strength(&"look_down") > 0.5 and is_on_floor() and dash_left <= 0.00001:
		if _try_drop_through():
			pass

	var combat_locks_facing := is_instance_valid(combat) and bool(combat.get("attacking")) and not bool(combat.get("can_move_cancel"))
	if axis != 0.0 and not combat_locks_facing:
		facing = signf(axis)

	# Nine Sols Dash / Roll cancel at Frame 13 (0.2167s = roll_cancel_time):
	var in_roll_cancel_window := dash_left > 0.00001 and dash_elapsed >= roll_cancel_time
	if in_roll_cancel_window and (jump_buffer > 0.0 or Input.is_action_just_pressed(&"attack") or Input.is_action_just_pressed(&"parry") or (axis != 0.0 and signf(axis) != facing)):
		dash_left = 0.0
		dash_elapsed = 0.0
		if is_on_floor() and Input.is_action_pressed(&"dash"):
			is_sprinting = true

	var can_ground_dash: bool = is_on_floor() and (bool(progression.has_skill("dash")) or is_god_mode())
	var can_air_dash: bool = not is_on_floor() and not air_dashed and (bool(progression.has_skill("air_dash")) or is_god_mode())
	var combat_allows_dash: bool = not is_instance_valid(combat) or not bool(combat.get("attacking")) or bool(combat.get("can_move_cancel"))
	if dash_buffer > 0.0 and cooldown <= 0.0 and combat_allows_dash and (can_ground_dash or can_air_dash):
		dash_buffer = 0.0
		if is_instance_valid(combat):
			combat.cancel_attack()
		pogo_left = 0.0
		attack_recoil_left = 0.0
		combat_lunge_left = 0.0
		_jump_ascent = false
		progression.play_sfx("dash",0.025)
		dash_left = roll_duration
		dash_elapsed = 0.0
		cooldown = roll_cooldown
		air_dashed = not is_on_floor()
		var_jump_timer = 0.0

	if is_god_mode() and hp_points < max_hp_points:
		hp_points = max_hp_points
		_sync_hearts_from_points()

	# 1. Combat lunge (Charged Strike forward lunge +50.03 u)
	if combat_lunge_left > 0.00001:
		combat_lunge_left = maxf(0.0, combat_lunge_left - dt)
		velocity = combat_lunge_velocity
	# 2. Nine Sols Roll / Dash with 3-keyframe Hermite RollSpeedCurve
	elif dash_left > 0.00001:
		dash_elapsed += dt
		dash_left = maxf(0.0, dash_left - dt)
		var t_norm := clampf(dash_elapsed / maxf(0.001, roll_duration), 0.0, 1.0)
		var curve_mult := eval_roll_speed_curve(t_norm)
		velocity = Vector2(facing * (roll_speed_u * WORLD_U) * curve_mult, 0.0)
		if dash_left <= 0.00001:
			dash_left = 0.0
			dash_elapsed = 0.0
	else:
		# 3. Single constant run speed (no acceleration/deceleration or sprint outside opening intro)
		is_sprinting = false
		velocity.x = axis * run_speed

		# 4. Jump / Double Jump
		if jump_buffer > 0.0:
			if is_on_floor() or ledge_time_left > 0.0:
				begin_jump(false)
			elif Input.is_action_just_pressed(&"jump") and not doubled and (double_jump_enabled or bool(progression.has_skill("double_jump")) or is_god_mode()):
				doubled = true
				begin_jump(true)

		# 5. Celeste-style Variable Jump Hold (VarJumpTime = 0.14s / AirJumpVarTime = 0.10s)
		# + HalfGravityThreshold = 40.0 u/s (0.5x Gravity near apex while holding Jump)
		if var_jump_timer > 0.0:
			if Input.is_action_pressed(&"jump"):
				velocity.y = minf(velocity.y, -var_jump_speed_current)
				var_jump_timer = maxf(0.0, var_jump_timer - dt)
			else:
				var_jump_timer = 0.0
		else:
			if velocity.y >= 0.0:
				_jump_ascent = false
			var active_grav := _jump_gravity(velocity.y, Input.is_action_pressed(&"jump"))
			velocity.y = minf(velocity.y + active_grav * dt, max_fall_u * WORLD_U)

	if dash_left <= 0.00001 and combat_lunge_left <= 0.00001:
		if pogo_left > 0.00001:
			pogo_left = maxf(0.0, pogo_left - dt)
			velocity.y = -pogo_velocity
		if attack_recoil_left > 0.00001:
			attack_recoil_left = maxf(0.0, attack_recoil_left - dt)
			velocity.x = attack_recoil_velocity

	_move_with_floor_sample()
	if is_on_ceiling():
		pogo_left = 0.0
		var_jump_timer = 0.0
	if position.y > fall_reset_y:
		update_respawn_to_nearest_platform()
		die(&"fall")
	visuals.set_pose(facing, dash_left > 0.00001)

func _move_with_floor_sample() -> void:
	floor_approach_velocity = velocity
	move_and_slide()


func _try_drop_through() -> bool:
	var supports: Array[PhysicsBody2D] = []
	for i in range(get_slide_collision_count()):
		var contact := get_slide_collision(i)
		if contact.get_normal().dot(up_direction) < 0.7:
			continue
		var body := contact.get_collider() as PhysicsBody2D
		if body == null or not body.has_method("can_drop_through") or not body.can_drop_through():
			return false
		if not supports.has(body):
			supports.append(body)
	if supports.is_empty():
		return false
	var shape_node: CollisionShape2D = $CollisionShape2D
	var player_bounds: Rect2 = shape_node.global_transform * shape_node.shape.get_rect()
	_drop_query.shape = shape_node.shape
	_drop_query.transform = shape_node.global_transform
	_drop_query.transform.origin.y += 2.0
	_drop_query.collision_mask = collision_mask
	for hit in get_world_2d().direct_space_state.intersect_shape(_drop_query, 32):
		var body := hit.collider as PhysicsBody2D
		if body != null and body.has_method("can_drop_through") and body.can_drop_through():
			var bounds: Rect2 = body.get_drop_through_bounds()
			if absf(bounds.position.y - player_bounds.end.y) <= floor_snap_length + 2.0 and not supports.has(body):
				supports.append(body)
	for body in supports:
		if not _drop_platforms.has(body):
			_drop_platforms.append(body)
			add_collision_exception_with(body)
			body.tree_exiting.connect(_release_drop_platform.bind(body), CONNECT_ONE_SHOT)
	jump_buffer = 0.0
	ledge_time_left = 0.0
	var_jump_timer = 0.0
	_jump_ascent = false
	pogo_left = 0.0
	velocity.y = maxf(velocity.y, 80.0)
	position.y += 2.0
	return true

func _update_drop_through() -> void:
	if _drop_platforms.is_empty():
		return
	var shape_node: CollisionShape2D = $CollisionShape2D
	var player_bounds: Rect2 = (shape_node.global_transform * shape_node.shape.get_rect()).grow(0.5)
	for i in range(_drop_platforms.size() - 1, -1, -1):
		var body := _drop_platforms[i]
		if not is_instance_valid(body):
			_drop_platforms.remove_at(i)
		elif not body.is_inside_tree() or not player_bounds.intersects(body.get_drop_through_bounds()):
			_release_drop_platform(body)

func _release_drop_platform(body: PhysicsBody2D) -> void:
	if is_instance_valid(body):
		remove_collision_exception_with(body)
		var callback := _release_drop_platform.bind(body)
		if body.tree_exiting.is_connected(callback):
			body.tree_exiting.disconnect(callback)
	_drop_platforms.erase(body)

func _clear_drop_through() -> void:
	while not _drop_platforms.is_empty():
		var body: PhysicsBody2D = _drop_platforms.back()
		if is_instance_valid(body):
			_release_drop_platform(body)
		else:
			_drop_platforms.pop_back()

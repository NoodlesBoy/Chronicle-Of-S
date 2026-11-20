extends Node2D

const VFX_STYLE := preload("res://assets/vfx/sam/hollow_knight_style.tres")
const SPRITE_SHADER := preload("res://scenes/actors/sam/sam_sprite.gdshader")
const SLASH_STATES := ["ATTACK1", "ATTACK2", "ATTACK3", "AIR_ATTACK", "CHARGED_ATTACK", "UNBOUNDED_COUNTER"]

@export var actor: CharacterBody2D
# Scale 0.9616 brings Sam's 42x73 px Idle pose to 40.39x70.20 px (39.0 u tall at BODY_U = 1.80 px/u),
# matching Nine Sols's exact character-to-collider proportion:
# HoHoYee_Standingidle0 = 39.0 u tall = 1.30x myNormalCollider (10 x 30 u = 18.0 x 54.0 px).
@export var base_scale := Vector2(0.9616, 0.9616)
# Collider bottom is at y = 28.625 + 54.0 * 0.5 = +55.625 px.
# In the 128x128 sprite cell (center 64, 64), Sam's boots rest at y_cell = 126.5 (+62.5 px from center).
@export var foot_anchor_y := 55.625
@export var foot_cell_offset_y := 62.5
@export var idle_breathing_scale := Vector2(0.1955, 0.1955)
@export var squash_recovery_speed := 18.0
@export var run_tilt_degrees := 2.4
@export var dash_tilt_degrees := 5.0
@export var hurt_tilt_degrees := -6.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var idle_breathing: Node2D = get_node_or_null("IdleBreathing")

var _was_grounded: bool = true
var _was_dashing: bool = false
var _was_jumping: bool = false
var _air_time: float = 0.0
var _max_air_fall_speed: float = 0.0
var _land_timer: float = 0.0
var _squash_scale := Vector2.ONE
var _current_tilt_deg: float = 0.0
var _parry_flash_timer: float = 0.0
var _parry_accurate: bool = true
var _had_overlay_draw: bool = false
var _attack_scale := Vector2.ONE
var _attack_offset := Vector2.ZERO
var _sprite_material: ShaderMaterial
var _combat_node: Node
var _last_slash_pose := false

func _ready() -> void:
	if actor == null:
		actor = get_parent() as CharacterBody2D
	if actor != null:
		_combat_node = actor.get_node_or_null("Combat")
	_sprite_material = ShaderMaterial.new()
	_sprite_material.shader = SPRITE_SHADER
	sprite.material = _sprite_material
	_apply_foot_anchored_transform()

func trigger_jump_launch() -> void:
	_land_timer = 0.0
	_air_time = 0.0
	_squash_scale = Vector2(0.89, 1.13)
	if is_instance_valid(idle_breathing):
		idle_breathing.visible = false
	if is_instance_valid(sprite):
		sprite.visible = true
		sprite.play(&"Jump")
		sprite.frame = 0

func trigger_parry_flash(accurate: bool) -> void:
	_parry_flash_timer = 0.24
	_parry_accurate = accurate
	_squash_scale = Vector2(1.08, 0.94)
	queue_redraw()

func set_pose(facing: float, dashing: bool) -> void:
	if not is_instance_valid(sprite):
		return
	sprite.flip_h = facing < 0.0
	if actor == null:
		return

	var dt: float = get_physics_process_delta_time()
	if _parry_flash_timer > 0.0:
		_parry_flash_timer = maxf(0.0, _parry_flash_timer - dt)
	var vel: Vector2 = actor.velocity
	var ledge_left: float = float(actor.get("ledge_time_left"))
	var grounded: bool = actor.is_on_floor() or (ledge_left > 0.0 and vel.y >= 0.0)
	var is_dead: bool = bool(actor.get("is_dead"))
	var is_hurt: bool = bool(actor.get("is_hurt"))
	var is_invincible: bool = bool(actor.get("is_invincible"))
	var inv_timer: float = float(actor.get("invincibility_timer"))
	if not is_instance_valid(_combat_node):
		_combat_node = actor.get_node_or_null("Combat")
	var combat_node: Node = _combat_node
	var is_attacking: bool = combat_node != null and bool(combat_node.get("attacking"))
	var combat_state_name: String = str(combat_node.get("current_state_name")) if combat_node != null else "NONE"
	var slash_pose := is_attacking and combat_state_name in SLASH_STATES
	if slash_pose != _last_slash_pose:
		_last_slash_pose = slash_pose
		_sprite_material.set_shader_parameter("clean_blade_trail", slash_pose)
	if not slash_pose:
		_attack_scale = _attack_scale.lerp(Vector2.ONE, minf(1.0, dt * 22.0))
		_attack_offset = _attack_offset.lerp(Vector2.ZERO, minf(1.0, dt * 22.0))

	# Detect takeoff and touchdown transitions.
	var jumping_now: bool = not grounded and vel.y < 0.0
	if jumping_now and (_was_grounded or not _was_jumping):
		_squash_scale = Vector2(0.90, 1.12)
		_land_timer = 0.0
		_air_time = 0.0

	if not grounded:
		_air_time += dt
		if vel.y > _max_air_fall_speed:
			_max_air_fall_speed = vel.y
		_land_timer = 0.0
	else:
		if not _was_grounded and _max_air_fall_speed > 90.0:
			var impact: float = clampf(_max_air_fall_speed / 800.0, 0.25, 1.0)
			_squash_scale = Vector2(1.0 + 0.14 * impact, 1.0 - 0.14 * impact)
			_land_timer = lerpf(0.06, 0.10, impact)
			if absf(vel.x) <= 5.0 and not is_dead and not is_hurt and not dashing:
				sprite.play(&"Fall")
				sprite.frame = 2
				sprite.pause()
		_air_time = 0.0
		_max_air_fall_speed = 0.0

	if dashing and not _was_dashing:
		_squash_scale = Vector2(1.12, 0.89)
		_land_timer = 0.0

	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - dt)

	_was_grounded = grounded
	_was_dashing = dashing
	_was_jumping = jumping_now

	# Determine target animation and frame synchronization.
	var target_anim: StringName = &"Idle"
	var target_tilt: float = 0.0

	if is_dead:
		target_anim = &"Death"
		if sprite.animation != target_anim or not sprite.is_playing():
			sprite.play(target_anim)
	elif is_hurt:
		target_anim = &"Death"
		target_tilt = hurt_tilt_degrees * facing
		if sprite.animation != target_anim:
			sprite.play(target_anim)
			sprite.frame = 0
		elif sprite.frame > 1:
			sprite.frame = 1
			sprite.pause()
	elif dashing:
		target_anim = &"Dash"
		target_tilt = dash_tilt_degrees * facing
		if sprite.animation != target_anim:
			sprite.play(target_anim)
	elif not grounded:
		if is_attacking:
			target_anim = &"Jump_Attack"
			if slash_pose:
				target_tilt = _sync_slash_pose(combat_node, target_anim, facing, dt)
			elif sprite.animation != target_anim:
				sprite.play(target_anim)
		elif vel.y < 0.0:
			target_anim = &"Jump"
			if sprite.animation != target_anim:
				sprite.play(target_anim)
			# Jump sheet: 0 = takeoff, 1 = rising, 2 = apex.
			if vel.y < -220.0:
				if sprite.frame > 1:
					sprite.frame = 1
			else:
				if sprite.frame < 2:
					sprite.frame = 2
		else:
			target_anim = &"Fall"
			if sprite.animation != target_anim or _air_time <= dt * 1.5:
				sprite.play(target_anim)
				sprite.frame = 0
			else:
				# Fall sheet has 3 frames: loop the last two while falling.
				if sprite.frame >= 2:
					sprite.frame = 1
					sprite.play()
			var fall_ratio: float = clampf(vel.y / 800.0, 0.0, 1.0)
			var fall_stretch := Vector2(1.0 - 0.05 * fall_ratio, 1.0 + 0.06 * fall_ratio)
			_squash_scale = _squash_scale.lerp(fall_stretch, minf(1.0, dt * 10.0))
	else:
		var moving: bool = absf(vel.x) > 5.0
		if is_attacking:
			if slash_pose:
				target_anim = &"Run_Attack" if moving else &"Attack"
				target_tilt = _sync_slash_pose(combat_node, target_anim, facing, dt)
			elif moving:
				target_anim = &"Run_Attack"
				target_tilt = run_tilt_degrees * facing
				var prev_frame: int = sprite.frame
				var was_running: bool = sprite.animation == &"Run"
				if sprite.animation != target_anim:
					sprite.play(target_anim)
					if was_running:
						sprite.frame = prev_frame % 3
			else:
				target_anim = &"Attack"
				if sprite.animation != target_anim:
					sprite.play(target_anim)
		elif moving:
			target_anim = &"Run"
			target_tilt = run_tilt_degrees * facing
			var prev_frame: int = sprite.frame
			var was_run_attack: bool = sprite.animation == &"Run_Attack"
			if sprite.animation != target_anim:
				sprite.play(target_anim)
				if was_run_attack:
					sprite.frame = prev_frame % 4
		elif _land_timer > 0.0:
			target_anim = &"Fall"
			# Landing pose: hold the last Fall frame until the landing timer ends.
			if sprite.animation != target_anim or sprite.frame != 2:
				sprite.play(target_anim)
				sprite.frame = 2
				sprite.pause()
		else:
			target_anim = &"Idle"
			if sprite.animation != target_anim:
				sprite.play(target_anim)

	_squash_scale = _squash_scale.lerp(Vector2.ONE, minf(1.0, dt * squash_recovery_speed))
	_current_tilt_deg = lerpf(_current_tilt_deg, target_tilt, minf(1.0, dt * 16.0))

	var tint := Color.WHITE
	if is_hurt:
		tint = Color(1.0, 0.55, 0.55, 1.0)
	elif _parry_flash_timer > 0.0:
		tint = Color(0.55, 1.0, 0.78, 1.0) if _parry_accurate else Color(1.0, 0.85, 0.45, 1.0)
	elif combat_node != null and bool(combat_node.get("charge_ready")):
		var p: float = 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.025)
		tint = Color(0.75, 1.0, p, 1.0)
	elif is_invincible:
		var pulse: float = 0.75 + 0.25 * sin(inv_timer * 36.0)
		tint = Color(1.0, pulse, pulse, 1.0)
	sprite.self_modulate = tint

	var use_idle_breathing := (target_anim == &"Idle" or (slash_pose and sprite.animation == &"Idle")) and is_instance_valid(idle_breathing)
	sprite.visible = not use_idle_breathing
	if is_instance_valid(idle_breathing):
		if use_idle_breathing and not idle_breathing.visible and idle_breathing.has_method("reset_cycle"):
			idle_breathing.call("reset_cycle")
		idle_breathing.visible = use_idle_breathing
		idle_breathing.modulate = tint

	_apply_foot_anchored_transform(facing)

	var needs_overlay_draw: bool = (
		_parry_flash_timer > 0.0
		or combat_state_name in ["PARRY", "TAICHI_KICK", "UNBOUNDED_HOLD", "UNBOUNDED_DEFENSE"]
		or (combat_node != null and float(combat_node.get("charge_hold_time")) >= 0.18)
	)
	if needs_overlay_draw or _had_overlay_draw:
		_had_overlay_draw = needs_overlay_draw
		queue_redraw()

func _sync_slash_pose(combat_node: Node, animation_name: StringName, facing: float, dt: float) -> float:
	# Drive the body from the same clock as damage/VFX, including same-name combos.
	var age := float(combat_node.get("attack_age"))
	var startup := maxf(float(combat_node.get("startup_time")), 0.0167)
	var active_end := float(combat_node.get("active_end_time"))
	var state_name := str(combat_node.get("current_state_name"))
	var alternate := bool(combat_node.get("alternate")) and state_name == "ATTACK2"
	var weight := (1.35 if state_name in ["ATTACK3", "CHARGED_ATTACK", "UNBOUNDED_COUNTER"] else 1.0) * VFX_STYLE.pose_gain
	var anticipation := clampf(age / startup, 0.0, 1.0)
	var swing := clampf((age - startup) / maxf(active_end - startup, 0.05), 0.0, 1.0)
	var recovery := clampf((age - active_end) / 0.16, 0.0, 1.0)
	var punch := sin(swing * PI) if age >= startup and age < active_end else 0.0
	var lean := -4.0 * anticipation if age < startup else 7.0 * (1.0 - recovery)
	var offset_x := -1.7 * anticipation if age < startup else (3.8 * punch + 1.3 * (1.0 - recovery))
	_attack_scale = Vector2(1.0 + punch * 0.075 * weight, 1.0 - punch * 0.035 * weight)
	_attack_offset = _attack_offset.lerp(Vector2(offset_x * facing * weight, 0.0), minf(1.0, dt * 32.0))
	if recovery >= 1.0 and animation_name != &"Jump_Attack":
		var rest: StringName = &"Run" if animation_name == &"Run_Attack" else &"Idle"
		if sprite.animation != rest:
			sprite.play(rest)
		return 0.0
	if sprite.animation != animation_name:
		sprite.play(animation_name)
	sprite.pause()
	var stage := 0
	if age >= active_end + 0.09:
		stage = 4
	elif age >= active_end:
		stage = 3
	elif age >= startup + 0.02:
		stage = 2
	elif age >= startup * 0.55:
		stage = 1
	var count := sprite.sprite_frames.get_frame_count(animation_name)
	var pose := 0
	if count >= 4:
		pose = [3, 2, 1, 0, 0][stage] if alternate else [0, 1, 2, 3, 0][stage]
	else:
		pose = [0, 0, 1, 2, 2][stage]
	sprite.set_frame_and_progress(mini(pose, count - 1), 0.0)
	return lean * facing * weight

func _apply_foot_anchored_transform(facing: float = 1.0) -> void:
	if not is_instance_valid(sprite):
		return
	var final_scale := base_scale * _squash_scale * _attack_scale
	sprite.scale = final_scale
	sprite.rotation_degrees = _current_tilt_deg
	var foot := Vector2(0.0, foot_cell_offset_y * final_scale.y).rotated(sprite.rotation)
	sprite.position = Vector2(0.0, foot_anchor_y) + _attack_offset - foot
	if is_instance_valid(idle_breathing):
		var breath_scale := idle_breathing_scale * _squash_scale * _attack_scale
		var dir_sign := -1.0 if facing < 0.0 else 1.0
		idle_breathing.scale = Vector2(breath_scale.x * dir_sign, breath_scale.y)
		idle_breathing.rotation_degrees = _current_tilt_deg
		idle_breathing.position = Vector2(0.0, foot_anchor_y) + _attack_offset

func _draw() -> void:
	if actor == null:
		return
	var center := Vector2(0.0, 26.825)
	if not is_instance_valid(_combat_node):
		_combat_node = actor.get_node_or_null("Combat")
	var combat_node: Node = _combat_node
	if _parry_flash_timer > 0.0:
		var ratio := _parry_flash_timer / 0.24
		var r := lerpf(44.0, 18.0, ratio)
		var col := Color(0.25, 1.0, 0.68, ratio * 0.85) if _parry_accurate else Color(1.0, 0.72, 0.25, ratio * 0.85)
		draw_arc(center, r, 0.0, TAU, 32, col, 3.0, true)
		draw_circle(center, r * 0.55, Color(col.r, col.g, col.b, ratio * 0.22))
	if combat_node == null:
		return
	var c_state := str(combat_node.get("current_state_name"))
	if c_state == "PARRY":
		var accurate_window := bool(combat_node.get("parry_is_accurate_window"))
		var ring_col := Color(0.2, 0.98, 0.65, 0.65) if accurate_window else Color(0.95, 0.78, 0.25, 0.45)
		draw_arc(center, 34.0, 0.0, TAU, 28, ring_col, 2.4, true)
	elif c_state == "TAICHI_KICK":
		draw_arc(center, 42.0, 0.0, TAU, 28, Color(0.2, 1.0, 0.55, 0.78), 3.2, true)
	elif c_state == "UNBOUNDED_HOLD" or c_state == "UNBOUNDED_DEFENSE":
		var u_ready := bool(combat_node.get("unbounded_ready"))
		var col := Color(1.0, 0.28, 0.32, 0.82) if u_ready else Color(1.0, 0.65, 0.25, 0.55)
		var rad := 38.0 + 4.0 * sin(Time.get_ticks_msec() * 0.02) if u_ready else 26.0
		draw_arc(center, rad, 0.0, TAU, 32, col, 2.8, true)
		if u_ready:
			draw_circle(center, rad * 0.4, Color(1.0, 0.22, 0.28, 0.18))
	if float(combat_node.get("charge_hold_time")) >= 0.18:
		var is_charge_ready := bool(combat_node.get("charge_ready"))
		var c_col := Color(0.3, 0.95, 1.0, 0.85) if is_charge_ready else Color(0.3, 0.8, 1.0, 0.4)
		var c_rad := 30.0 if is_charge_ready else 20.0
		var facing_f := float(actor.get("facing"))
		draw_arc(center + Vector2(facing_f * 10.0, 0.0), c_rad, -PI * 0.6, PI * 0.6, 20, c_col, 2.2, true)

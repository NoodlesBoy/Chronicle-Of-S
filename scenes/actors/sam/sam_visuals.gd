extends Node2D

const VFX_STYLE := preload("res://assets/vfx/sam/hollow_knight_style.tres")
const SLASH_STATES := ["ATTACK1", "ATTACK2", "ATTACK3", "AIR_ATTACK", "CHARGED_ATTACK"]
const PIERCE_STATES := ["ATTACK3", "CHARGED_ATTACK"]
const GUARD_STATES := ["PARRY"]
const ONE_SHOT_RIG_STATES := [&"Attack", &"Pierce", &"Crowbar", &"Dash", &"Jump"]
# Single-strike time windows [start, end] inside the multi-hit Sam_Attack2 / Sam_Pierce animation reels.
const SLASH_SEGMENTS := {
	"ATTACK1": Vector2(0.08, 0.52),
	"AIR_ATTACK": Vector2(0.08, 0.52),
	"ATTACK2": Vector2(0.55, 0.89),
	"ATTACK3": Vector2(0.18, 0.61),
	"CHARGED_ATTACK": Vector2(0.18, 0.61),
}
const INTRO_WAKEUP_TEXTURES := [
	preload("res://assets/characters/sam/intro/wakeup_0.png"),
	preload("res://assets/characters/sam/intro/wakeup_1.png"),
	preload("res://assets/characters/sam/intro/wakeup_2.png"),
	preload("res://assets/characters/sam/intro/wakeup_3.png"),
]
const INTRO_LIMP_TEXTURES := [
	preload("res://assets/characters/sam/intro/limp_0.png"),
	preload("res://assets/characters/sam/intro/limp_1.png"),
	preload("res://assets/characters/sam/intro/limp_2.png"),
	preload("res://assets/characters/sam/intro/limp_3.png"),
	preload("res://assets/characters/sam/intro/limp_4.png"),
	preload("res://assets/characters/sam/intro/limp_5.png"),
]
const WAKEUP_ANCHOR_OFFSET := Vector2(-39.0, -99.0)
const LIMP_ANCHOR_OFFSET := Vector2(-36.0, -100.0)

# 1.4x original Sam scale (~98.3 px tall, anchored at foot_anchor_y = 55.625).
const RIG_SCALES := {
	&"Idle": 0.0902,
	&"Run": 0.1551,
	&"Dash": 0.1551,
	&"Jump": 0.1551,
	&"Attack": 0.1480,
	&"Crowbar": 0.1480,
	&"CrowbarIdle": 0.1480,
	&"Pierce": 0.1480,
	&"Guard": 0.0836,
}
const RIG_FOOT_OFFSETS := {
	&"Idle": 0.0,
	&"Run": 0.0,
	&"Dash": 0.0,
	&"Jump": 0.0,
	&"Attack": 0.0,
	&"Crowbar": 0.0,
	&"CrowbarIdle": 0.0,
	&"Pierce": 0.0,
	&"Guard": 0.0,
}
const RIG_ANIMS := {
	&"Idle": &"idle_breath",
	&"Run": &"run_v4",
	&"Dash": &"dash",
	&"Jump": &"jump_air",
	&"Attack": &"Attack2",
	&"Crowbar": &"Attack4",
	&"CrowbarIdle": &"CrowbarIdle",
	&"Pierce": &"Pierce",
	&"Guard": &"guard_idle",
}

@export var actor: CharacterBody2D
@export var base_scale := Vector2.ONE
# Collider bottom is at y = 1.625 + 108.0 * 0.5 = +55.625 px.
@export var foot_anchor_y := 55.625
@export var squash_recovery_speed := 18.0
@export var run_tilt_degrees := 2.4
@export var dash_tilt_degrees := 5.0
@export var hurt_tilt_degrees := -6.0

@onready var rig_idle: Node2D = $SamIdle
@onready var rig_run: Node2D = $SamRun
@onready var rig_dash: Node2D = get_node_or_null("SamDash")
@onready var rig_jump: Node2D = $SamJump
@onready var rig_attack: Node2D = get_node_or_null("SamAttack")
@onready var rig_crowbar: Node2D = get_node_or_null("SamCrowbar")
@onready var rig_pierce: Node2D = get_node_or_null("SamPierce")
@onready var rig_guard: Node2D = get_node_or_null("SamGuard")

var _rigs: Dictionary = {}
var _anim_players: Dictionary = {}
var _anim_sprites: Dictionary = {}
var _active_state: StringName = &"Idle"
var _jump_anim_time: float = 0.0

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
var _combat_node: Node
var _cripple_applied := false
var _cripple_time := 0.0
var _intro_sprite: AnimatedSprite2D
var _chamber_pose_frame: int = -1
var _last_combat_state: String = "NONE"
var _last_attack_age: float = -1.0


func _ready() -> void:
	if actor == null:
		actor = get_parent() as CharacterBody2D
	if actor != null:
		_combat_node = actor.get_node_or_null("Combat")
	_rigs = {
		&"Idle": rig_idle,
		&"Run": rig_run,
		&"Dash": rig_dash if is_instance_valid(rig_dash) else rig_run,
		&"Jump": rig_jump,
		&"Attack": rig_attack,
		&"Crowbar": rig_crowbar,
		&"CrowbarIdle": rig_crowbar,
		&"Pierce": rig_pierce,
		&"Guard": rig_guard,
	}
	for k: StringName in _rigs:
		var r: Node2D = _rigs[k]
		if is_instance_valid(r):
			_anim_players[k] = r.get_node_or_null("AnimationPlayer")
			_anim_sprites[k] = r.get_node_or_null("AnimatedSprite2D")
			# Strip any preview Camera2D bundled in standalone rig exports
			for cam in r.find_children("*", "Camera2D", true, false):
				cam.queue_free()
	var run_ap: AnimationPlayer = _anim_players.get(&"Run")
	if is_instance_valid(run_ap) and not run_ap.mixer_applied.is_connected(_on_run_mixer_applied):
		run_ap.mixer_applied.connect(_on_run_mixer_applied)
	_build_intro_sprite()
	_switch_rig(&"Idle", false)
	_apply_foot_anchored_transform(1.0)


func _build_intro_sprite() -> void:
	_intro_sprite = AnimatedSprite2D.new()
	_intro_sprite.name = "SamIntroSprite"
	_intro_sprite.centered = false
	_intro_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_intro_sprite.visible = false
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	sf.add_animation(&"chamber_wakeup")
	sf.set_animation_loop(&"chamber_wakeup", false)
	sf.set_animation_speed(&"chamber_wakeup", 4.0)
	for tex: Texture2D in INTRO_WAKEUP_TEXTURES:
		sf.add_frame(&"chamber_wakeup", tex)
	sf.add_animation(&"limp_idle")
	sf.set_animation_loop(&"limp_idle", true)
	sf.set_animation_speed(&"limp_idle", 2.0)
	sf.add_frame(&"limp_idle", INTRO_WAKEUP_TEXTURES[3])
	sf.add_animation(&"limp_walk")
	sf.set_animation_loop(&"limp_walk", true)
	sf.set_animation_speed(&"limp_walk", 7.2)
	for tex: Texture2D in INTRO_LIMP_TEXTURES:
		sf.add_frame(&"limp_walk", tex)
	_intro_sprite.sprite_frames = sf
	add_child(_intro_sprite)


func set_chamber_pose(frame_idx: int, facing_dir: float = 1.0) -> void:
	_chamber_pose_frame = clampi(frame_idx, -1, INTRO_WAKEUP_TEXTURES.size() - 1)
	if not is_instance_valid(_intro_sprite):
		return
	if _chamber_pose_frame >= 0:
		for k: StringName in _rigs:
			var r: Node2D = _rigs[k]
			if is_instance_valid(r):
				r.visible = false
		_intro_sprite.visible = true
		_intro_sprite.animation = &"chamber_wakeup"
		_intro_sprite.pause()
		_intro_sprite.frame = _chamber_pose_frame
		_intro_sprite.offset = WAKEUP_ANCHOR_OFFSET
		var dir_sign := -1.0 if facing_dir < 0.0 else 1.0
		_intro_sprite.scale = Vector2(base_scale.x * dir_sign, base_scale.y)
		_intro_sprite.rotation_degrees = 0.0
		_intro_sprite.position = Vector2(0.0, foot_anchor_y)
	else:
		if actor != null and bool(actor.get("opening_slow_walk_mode")):
			for k: StringName in _rigs:
				var r: Node2D = _rigs[k]
				if is_instance_valid(r):
					r.visible = false
			_intro_sprite.visible = true
			_intro_sprite.animation = &"limp_idle"
			_intro_sprite.play(&"limp_idle")
			_intro_sprite.offset = WAKEUP_ANCHOR_OFFSET
			var dir_sign := -1.0 if facing_dir < 0.0 else 1.0
			_intro_sprite.scale = Vector2(base_scale.x * dir_sign, base_scale.y)
			_intro_sprite.rotation_degrees = 0.0
			_intro_sprite.position = Vector2(0.0, foot_anchor_y)
		else:
			_intro_sprite.visible = false
			_switch_rig(_active_state, false)


func trigger_jump_launch() -> void:
	_land_timer = 0.0
	_air_time = 0.0
	_squash_scale = Vector2(0.89, 1.13)
	_switch_rig(&"Jump", true)


func trigger_parry_flash(accurate: bool) -> void:
	_parry_flash_timer = 0.24
	_parry_accurate = accurate
	_squash_scale = Vector2(1.08, 0.94)
	if is_instance_valid(rig_guard):
		_switch_rig(&"Guard", false)
		if rig_guard.has_method("guard_hit"):
			rig_guard.call("guard_hit", null, 1.15 if accurate else 0.75)
	queue_redraw()


func _switch_rig(state: StringName, restart: bool = false, attack_animation: StringName = &"") -> void:
	var changed := state != _active_state
	_active_state = state
	var active_node: Node2D = _rigs.get(state)
	var seen: Dictionary = {}
	for k: StringName in _rigs:
		var r: Node2D = _rigs[k]
		if not is_instance_valid(r) or seen.has(r):
			continue
		seen[r] = true
		var ap: AnimationPlayer = _anim_players.get(k)
		var asp: AnimatedSprite2D = _anim_sprites.get(k)
		var is_active := r == active_node
		r.visible = is_active
		if is_instance_valid(ap) and not is_active:
			ap.pause()
		if is_instance_valid(asp) and not is_active:
			asp.pause()
	var active_ap: AnimationPlayer = _anim_players.get(state)
	var active_asp: AnimatedSprite2D = _anim_sprites.get(state)
	var anim_name: StringName = attack_animation if not attack_animation.is_empty() else RIG_ANIMS[state]
	if is_instance_valid(active_ap):
		var keep_guard_impact := state == &"Guard" and not changed and not restart and active_ap.is_playing() and active_ap.current_animation == &"guard_impact"
		var is_one_shot := state in ONE_SHOT_RIG_STATES
		var should_play := (not keep_guard_impact) and (changed or restart or active_ap.current_animation != anim_name or (not is_one_shot and not active_ap.is_playing()))
		if should_play and active_ap.has_animation(anim_name):
			active_ap.play(anim_name)
			if restart or changed:
				active_ap.seek(0.0, true)
	elif is_instance_valid(active_asp):
		if changed or restart or not active_asp.is_playing() or active_asp.animation != anim_name:
			active_asp.play(anim_name)
			if restart or changed:
				active_asp.frame = 0


func set_pose(facing: float, dashing: bool) -> void:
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
	var crowbar_equipped := is_instance_valid(rig_crowbar) and combat_node != null and combat_node.has_method("slash_weapon") and int(combat_node.call("slash_weapon")) == 1
	var slash_pose := is_attacking and combat_state_name in SLASH_STATES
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
		_air_time = 0.0
		_max_air_fall_speed = 0.0

	var dash_started: bool = dashing and not _was_dashing
	if dash_started:
		_squash_scale = Vector2(1.12, 0.89)
		_land_timer = 0.0

	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - dt)

	_was_grounded = grounded
	_was_dashing = dashing
	_was_jumping = jumping_now

	var target_state: StringName = &"Idle"
	var target_tilt: float = 0.0
	var target_speed := 1.0
	var pause_anim := false
	var restart_anim := false
	var slash_seek_time := -1.0
	var crowbar_animation: StringName = &""
	var jump_seek_time := -1.0

	if is_dead or is_hurt:
		target_state = &"Idle"
		target_tilt = hurt_tilt_degrees * facing if is_hurt else 0.0
		pause_anim = true
	elif slash_pose:
		var attack_age: float = float(combat_node.get("attack_age"))
		var state_dur: float = maxf(float(combat_node.get("state_duration")), 0.05)
		if combat_state_name != _last_combat_state or attack_age < _last_attack_age:
			restart_anim = true
		_last_attack_age = attack_age
		var attack_direction: Vector2 = combat_node.get("direction")
		var use_crowbar := crowbar_equipped and is_zero_approx(attack_direction.y)
		if use_crowbar:
			target_state = &"Crowbar"
			match combat_state_name:
				"ATTACK2": crowbar_animation = &"CrowbarBackhand"
				"ATTACK3": crowbar_animation = &"CrowbarOverhead"
			_attack_scale = Vector2.ONE
			_attack_offset = Vector2.ZERO
			# Sam updates its pose before Combat advances the clock this tick.
			slash_seek_time = _crowbar_animation_time(attack_age + dt, float(combat_node.get("startup_time")),
				float(combat_node.get("active_end_time")), state_dur)
		else:
			var use_pierce: bool = combat_state_name in PIERCE_STATES and is_instance_valid(rig_pierce)
			target_state = &"Pierce" if use_pierce else (&"Attack" if is_instance_valid(rig_attack) else &"Idle")
			target_tilt = _sync_slash_pose(combat_node, facing, dt)
			var seg: Vector2 = SLASH_SEGMENTS.get(combat_state_name, Vector2(0.08, 0.52))
			var t_norm: float = clampf(attack_age / state_dur, 0.0, 1.0)
			slash_seek_time = lerpf(seg.x, seg.y, t_norm)
	elif (combat_state_name in GUARD_STATES or (_parry_flash_timer > 0.0 and not dashing)) and is_instance_valid(rig_guard):
		target_state = &"Guard"
	elif dashing:
		target_state = &"Dash"
		target_tilt = dash_tilt_degrees * facing * 0.35
		target_speed = 1.25
		if dash_started:
			restart_anim = true
	elif not grounded:
		target_state = &"Jump"
		var target_jump_t := clampf(remap(vel.y, -550.0, 550.0, 0.0, 0.625), 0.0, 0.625)
		if _active_state != &"Jump":
			_jump_anim_time = target_jump_t
		else:
			_jump_anim_time = lerpf(_jump_anim_time, target_jump_t, minf(1.0, dt * 16.0))
		jump_seek_time = _jump_anim_time
		if vel.y > 0.0:
			var fall_ratio: float = clampf(vel.y / 800.0, 0.0, 1.0)
			var fall_stretch := Vector2(1.0 - 0.05 * fall_ratio, 1.0 + 0.06 * fall_ratio)
			_squash_scale = _squash_scale.lerp(fall_stretch, minf(1.0, dt * 10.0))
	else:
		var speed_x := absf(vel.x)
		var is_slow_walk: bool = bool(actor.get("opening_slow_walk_mode"))
		if is_slow_walk and speed_x > 3.0:
			target_state = &"Run"
			var run_ap: AnimationPlayer = _anim_players.get(&"Run")
			var phase := 0.0
			if is_instance_valid(run_ap) and run_ap.current_animation_length > 0.0:
				phase = fmod(run_ap.current_animation_position / run_ap.current_animation_length, 1.0)
			# Asymmetric limp cadence: quick hop on good leg (0.0..0.45), heavy drag on injured leg (0.45..1.0)
			var limp_cadence := 0.68 if phase < 0.45 else 0.25
			target_tilt = (6.5 + 3.5 * sin(phase * TAU)) * facing
			target_speed = clampf(speed_x / 240.0, 0.35, 0.60) * (limp_cadence / 0.42)
		elif is_slow_walk:
			target_state = &"Idle"
			target_tilt = 5.5 * facing
		elif speed_x > 5.0:
			target_state = &"Run"
			target_tilt = run_tilt_degrees * facing
			target_speed = clampf(speed_x / 460.0, 0.85, 1.45)
		else:
			target_state = &"Idle"

	if target_state == &"Idle" and crowbar_equipped and not is_dead:
		target_state = &"CrowbarIdle"

	if not slash_pose:
		_last_attack_age = -1.0
	_last_combat_state = combat_state_name

	_switch_rig(target_state, restart_anim, crowbar_animation)
	var ap: AnimationPlayer = _anim_players.get(target_state)
	var asp: AnimatedSprite2D = _anim_sprites.get(target_state)
	if is_instance_valid(ap):
		if slash_seek_time >= 0.0:
			var atk_anim: StringName = crowbar_animation if not crowbar_animation.is_empty() else RIG_ANIMS[target_state]
			if ap.has_animation(atk_anim):
				if ap.assigned_animation != atk_anim:
					ap.assigned_animation = atk_anim
				ap.seek(slash_seek_time, true)
				ap.pause()
		elif jump_seek_time >= 0.0:
			var jmp_anim: StringName = RIG_ANIMS[target_state]
			if ap.has_animation(jmp_anim):
				if ap.assigned_animation != jmp_anim:
					ap.assigned_animation = jmp_anim
				ap.seek(jump_seek_time, true)
				ap.pause()
		elif pause_anim:
			ap.pause()
		else:
			ap.speed_scale = target_speed
	elif is_instance_valid(asp):
		if pause_anim:
			asp.pause()
		else:
			asp.speed_scale = target_speed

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

	var active_rig: Node2D = _rigs.get(_active_state)
	if is_instance_valid(active_rig):
		active_rig.modulate = tint

	var is_slow_walk: bool = bool(actor.get("opening_slow_walk_mode"))
	var use_intro_sprite := _chamber_pose_frame >= 0 or (is_slow_walk and grounded and not is_dead)
	if use_intro_sprite and is_instance_valid(_intro_sprite):
		for k: StringName in _rigs:
			var r: Node2D = _rigs[k]
			if is_instance_valid(r):
				r.visible = false
		_intro_sprite.visible = true
		_intro_sprite.modulate = tint
		_cripple_time += dt
		var dir_sign := -1.0 if facing < 0.0 else 1.0
		if _chamber_pose_frame >= 0:
			_intro_sprite.animation = &"chamber_wakeup"
			_intro_sprite.pause()
			_intro_sprite.frame = _chamber_pose_frame
			_intro_sprite.offset = WAKEUP_ANCHOR_OFFSET
			_intro_sprite.scale = Vector2(base_scale.x * dir_sign, base_scale.y)
			_intro_sprite.rotation_degrees = 0.0
			_intro_sprite.position = Vector2(0.0, foot_anchor_y)
		elif absf(vel.x) > 3.0:
			if _intro_sprite.animation != &"limp_walk":
				_intro_sprite.play(&"limp_walk")
			elif not _intro_sprite.is_playing():
				_intro_sprite.play(&"limp_walk")
			_intro_sprite.speed_scale = clampf(absf(vel.x) / 130.0, 0.72, 1.25)
			_intro_sprite.offset = LIMP_ANCHOR_OFFSET
			var sway := sin(_cripple_time * 5.2) * 1.4
			_intro_sprite.scale = Vector2(base_scale.x * dir_sign, base_scale.y)
			_intro_sprite.rotation_degrees = sway * dir_sign
			_intro_sprite.position = Vector2(0.0, foot_anchor_y)
		else:
			if _intro_sprite.animation != &"limp_idle":
				_intro_sprite.play(&"limp_idle")
			_intro_sprite.offset = WAKEUP_ANCHOR_OFFSET
			var breath := sin(_cripple_time * 2.8)
			_intro_sprite.scale = Vector2(base_scale.x * (1.0 + 0.012 * breath) * dir_sign, base_scale.y * (1.0 - 0.015 * breath))
			_intro_sprite.rotation_degrees = 0.0
			_intro_sprite.position = Vector2(0.0, foot_anchor_y)
	else:
		if is_instance_valid(_intro_sprite):
			_intro_sprite.visible = false
		_apply_cripple_pose(dt, false, false)
		_apply_foot_anchored_transform(facing)

	var needs_overlay_draw: bool = (
		_parry_flash_timer > 0.0
		or combat_state_name == "PARRY"
		or (combat_node != null and float(combat_node.get("charge_hold_time")) >= 0.18)
	)
	if needs_overlay_draw or _had_overlay_draw:
		_had_overlay_draw = needs_overlay_draw
		queue_redraw()


# Authored contact is frame 8. Match it to the combat startup, then keep the
# recorded follow-through and recovery inside the game's existing attack window.
func _crowbar_animation_time(age: float, startup: float, active_end: float, duration: float) -> float:
	if age < startup:
		return lerpf(0.0, 0.20513, clampf(age / maxf(startup, 0.001), 0.0, 1.0))
	if age < active_end:
		return lerpf(0.20513, 0.46154, clampf((age - startup) / maxf(active_end - startup, 0.001), 0.0, 1.0))
	var settle := clampf((age - active_end) / maxf(duration - active_end, 0.001), 0.0, 1.0)
	return lerpf(0.46154, 1.28205, 1.0 - pow(1.0 - settle, 1.6))


func _sync_slash_pose(combat_node: Node, facing: float, dt: float) -> float:
	var age := float(combat_node.get("attack_age"))
	var startup := maxf(float(combat_node.get("startup_time")), 0.0167)
	var active_end := float(combat_node.get("active_end_time"))
	var state_name := str(combat_node.get("current_state_name"))
	var weight := (1.35 if state_name in ["ATTACK3", "CHARGED_ATTACK"] else 1.0) * VFX_STYLE.pose_gain
	var anticipation := clampf(age / startup, 0.0, 1.0)
	var swing := clampf((age - startup) / maxf(active_end - startup, 0.05), 0.0, 1.0)
	var recovery := clampf((age - active_end) / 0.16, 0.0, 1.0)
	var punch := sin(swing * PI) if age >= startup and age < active_end else 0.0
	var lean := -4.0 * anticipation if age < startup else 7.0 * (1.0 - recovery)
	var offset_x := -1.7 * anticipation if age < startup else (3.8 * punch + 1.3 * (1.0 - recovery))
	_attack_scale = Vector2(1.0 + punch * 0.075 * weight, 1.0 - punch * 0.035 * weight)
	_attack_offset = _attack_offset.lerp(Vector2(offset_x * facing * weight, 0.0), minf(1.0, dt * 32.0))
	if recovery >= 1.0:
		return 0.0
	return lean * facing * weight


func _apply_cripple_pose(dt: float, enabled: bool, moving: bool) -> void:
	if not enabled:
		if _cripple_applied:
			_cripple_applied = false
			_cripple_time = 0.0
			if is_instance_valid(rig_run):
				var skel := rig_run.get_node_or_null("Skeleton2D")
				if skel != null:
					for bpath in [
						"root/hips/torso",
						"root/hips/torso/head",
						"root/hips/torso/arm_F_upper",
						"root/hips/torso/arm_F_upper/arm_F_lower",
						"root/hips/torso/arm_F_upper/arm_F_lower/hand_sword",
						"root/hips/torso/arm_B_upper",
						"root/hips/torso/arm_B_upper/arm_B_lower",
						"root/hips/thigh_B",
						"root/hips/thigh_B/shin_B",
						"root/hips/thigh_B/shin_B/foot_B",
					]:
						var b := skel.get_node_or_null(bpath) as Bone2D
						if b != null:
							b.rotation = 0.0
		return

	_cripple_applied = true
	_cripple_time += dt
	if not moving:
		# Exhausted crouched breathing posture while standing still
		var breath := sin(_cripple_time * 3.1)
		_squash_scale = _squash_scale.lerp(Vector2(1.03, 0.94 + 0.015 * breath), minf(1.0, dt * 10.0))


func _on_run_mixer_applied() -> void:
	if actor == null or not bool(actor.get("opening_slow_walk_mode")):
		return
	if absf(actor.velocity.x) <= 3.0 or not is_instance_valid(rig_run):
		return
	var ap: AnimationPlayer = _anim_players.get(&"Run")
	var skel := rig_run.get_node_or_null("Skeleton2D")
	if skel == null:
		return
	var phase := 0.0
	if is_instance_valid(ap) and ap.current_animation_length > 0.0:
		phase = fmod(ap.current_animation_position / ap.current_animation_length, 1.0)

	var drag_weight := maxf(0.0, sin(phase * TAU))
	var sway := sin(phase * TAU)
	var hips := skel.get_node_or_null("root/hips") as Bone2D
	if hips != null:
		hips.position.y += 18.0 + 20.0 * drag_weight
	var torso := skel.get_node_or_null("root/hips/torso") as Bone2D
	if torso != null:
		torso.rotation += 0.28 + 0.08 * drag_weight
	var head := skel.get_node_or_null("root/hips/torso/head") as Bone2D
	if head != null:
		head.rotation += 0.14 - 0.06 * drag_weight

	# Arms clutching / held against the chest
	var arm_f := skel.get_node_or_null("root/hips/torso/arm_F_upper") as Bone2D
	if arm_f != null:
		arm_f.rotation = -0.85 + 0.03 * sway
	var arm_f_low := skel.get_node_or_null("root/hips/torso/arm_F_upper/arm_F_lower") as Bone2D
	if arm_f_low != null:
		arm_f_low.rotation = -1.45 + 0.04 * drag_weight
	var hand_sword := skel.get_node_or_null("root/hips/torso/arm_F_upper/arm_F_lower/hand_sword") as Bone2D
	if hand_sword != null:
		hand_sword.rotation = -0.45
	var arm_b := skel.get_node_or_null("root/hips/torso/arm_B_upper") as Bone2D
	if arm_b != null:
		arm_b.rotation = -0.35 + 0.03 * sway
	var arm_b_low := skel.get_node_or_null("root/hips/torso/arm_B_upper/arm_B_lower") as Bone2D
	if arm_b_low != null:
		arm_b_low.rotation = -1.15 + 0.04 * drag_weight

	# One leg dragging / scraping behind along the floor ("1 chân lê lết")
	var drag_pull := 0.5 - 0.5 * cos(phase * TAU)
	var thigh_b := skel.get_node_or_null("root/hips/thigh_B") as Bone2D
	if thigh_b != null:
		thigh_b.rotation = -0.22 - 0.18 * drag_pull
	var shin_b := skel.get_node_or_null("root/hips/thigh_B/shin_B") as Bone2D
	if shin_b != null:
		shin_b.rotation = 0.18 + 0.10 * drag_pull
	var foot_b := skel.get_node_or_null("root/hips/thigh_B/shin_B/foot_B") as Bone2D
	if foot_b != null:
		foot_b.rotation = 0.35 - 0.10 * drag_pull


func _apply_foot_anchored_transform(facing: float = 1.0) -> void:
	var active_rig: Node2D = _rigs.get(_active_state)
	if not is_instance_valid(active_rig):
		return
	var s_base: float = float(RIG_SCALES.get(_active_state, 0.2))
	var foot_offset: float = float(RIG_FOOT_OFFSETS.get(_active_state, 0.0))
	var dir_sign := -1.0 if facing < 0.0 else 1.0
	var sx := s_base * base_scale.x * _squash_scale.x * _attack_scale.x * dir_sign
	var sy := s_base * base_scale.y * _squash_scale.y * _attack_scale.y
	active_rig.scale = Vector2(sx, sy)
	active_rig.rotation_degrees = _current_tilt_deg
	active_rig.position = Vector2(0.0, foot_anchor_y - foot_offset) + _attack_offset


func _draw() -> void:
	if actor == null:
		return
	var center := Vector2(0.0, 17.825)
	if not is_instance_valid(_combat_node):
		_combat_node = actor.get_node_or_null("Combat")
	var combat_node: Node = _combat_node
	if _parry_flash_timer > 0.0:
		var ratio := _parry_flash_timer / 0.24
		var r := lerpf(50.0, 21.0, ratio)
		var col := Color(0.25, 1.0, 0.68, ratio * 0.85) if _parry_accurate else Color(1.0, 0.72, 0.25, ratio * 0.85)
		draw_arc(center, r, 0.0, TAU, 32, col, 3.0, true)
		draw_circle(center, r * 0.55, Color(col.r, col.g, col.b, ratio * 0.22))
	if combat_node == null:
		return
	var c_state := str(combat_node.get("current_state_name"))
	if c_state == "PARRY":
		var accurate_window := bool(combat_node.get("parry_is_accurate_window"))
		var ring_col := Color(0.2, 0.98, 0.65, 0.65) if accurate_window else Color(0.95, 0.78, 0.25, 0.45)
		draw_arc(center, 38.0, 0.0, TAU, 28, ring_col, 2.4, true)
	if float(combat_node.get("charge_hold_time")) >= 0.18:
		var is_charge_ready := bool(combat_node.get("charge_ready"))
		var c_col := Color(0.3, 0.95, 1.0, 0.85) if is_charge_ready else Color(0.3, 0.8, 1.0, 0.4)
		var c_rad := 34.0 if is_charge_ready else 22.0
		var facing_f := float(actor.get("facing"))
		draw_arc(center + Vector2(facing_f * 12.0, 0.0), c_rad, -PI * 0.6, PI * 0.6, 20, c_col, 2.2, true)

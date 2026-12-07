extends Node2D

const VFX_STYLE := preload("res://assets/vfx/sam/hollow_knight_style.tres")
const SLASH_STATES := ["ATTACK1", "ATTACK2", "ATTACK3", "AIR_ATTACK", "CHARGED_ATTACK"]
const PIERCE_STATES := ["ATTACK3", "CHARGED_ATTACK"]
const GUARD_STATES := ["PARRY"]

# Exact 1:1 uniform scale for all 10 V1_2026120 animations (865 px * 0.1136 = 98.3 px).
const MASTER_RIG_SCALE := 0.1136
# Exact raw sole Y below SamMasterRig origin (in game px at scale=1.0), measured in Godot 4.7.2,
# and desired sole Y relative to collider bottom (foot_anchor_y = 55.625): +1.0 sits squarely
# on both the main floor walkway tread and raised white platforms (0 floating, 0 sinking).
const STATE_RAW_SOLE_Y := {
	&"Idle_Unarmed": -0.5,
	&"Idle_Sword": 1.0,
	&"Guard": -0.5,
	&"Jump": -0.5,
	&"Run_Sword": 5.5,
	&"Run_Unarmed": 5.5,
	&"Attack_Crowbar": 5.5,
	&"Attack": 5.5,
	&"Pierce": 5.5,
	&"Dash": -13.5,
}
const GROUNDED_TARGET_SOLE_Y := 1.0
const DASH_TARGET_SOLE_Y := -1.0
const STATE_SCALE_MULTS := {
	&"Idle_Unarmed": 1.12,
	&"Idle_Sword": 1.12,
}

# Phase-locked attack timing profiles [windup_start, windup_apex, impact_end, follow_end]
# Mapped onto nail_combat.gd's exact (0 -> startup -> active_end -> state_duration) timeline
# so the weapon whips through its full strike arc 1:1 with the slash VFX & active hitbox!
const SWORD_PROFILES := {
	"ATTACK1": [0.095, 0.155, 0.265, 0.440],
	"AIR_ATTACK": [0.095, 0.155, 0.265, 0.440],
	"ATTACK2": [0.470, 0.505, 0.605, 0.760],
	"ATTACK3": [0.840, 0.950, 1.070, 1.380],
	"CHARGED_ATTACK": [0.840, 0.950, 1.070, 1.380],
}
const PIERCE_PROFILE := [0.720, 0.880, 1.180, 1.950]
const CROWBAR_PROFILES := {
	"ATTACK1": [0.105, 0.165, 0.240, 0.340],
	"AIR_ATTACK": [0.105, 0.165, 0.240, 0.340],
	"ATTACK2": [0.425, 0.480, 0.560, 0.720],
	"ATTACK3": [0.075, 0.165, 0.255, 0.350],
	"CHARGED_ATTACK": [0.420, 0.485, 0.580, 0.760],
}

# Lower-body tracks overlaid from Run_Sword (running attack) or Jump (mid-air attack)
# while the upper body (Spine/Chest/Head/Arms/Weapon) executes the active attack swing.
const LOWER_BODY_TRACK_SPECS := [
	{"path": "Skeleton2D/Pelvis:position", "is_angle": false},
	{"path": "Skeleton2D/Pelvis:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_L:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_L/Shin_L:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_L/Shin_L/Sprite:position", "is_angle": false},
	{"path": "Skeleton2D/Pelvis/Thigh_L/Shin_L/Sprite:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_L/Shin_L/Foot_L:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_L/Shin_L/Foot_L/Sprite:position", "is_angle": false},
	{"path": "Skeleton2D/Pelvis/Thigh_L/Shin_L/Foot_L/Sprite:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_R:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_R/Shin_R:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_R/Shin_R/Sprite:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_R/Shin_R/Foot_R:rotation", "is_angle": true},
	{"path": "Skeleton2D/Pelvis/Thigh_R/Shin_R/Foot_R/Sprite:position", "is_angle": false},
	{"path": "Skeleton2D/Pelvis/Thigh_R/Shin_R/Foot_R/Sprite:rotation", "is_angle": true},
]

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

@export var actor: CharacterBody2D
@export var base_scale := Vector2.ONE
# Collider bottom is at y = 1.625 + 108.0 * 0.5 = +55.625 px.
@export var foot_anchor_y := 55.625
@export var squash_recovery_speed := 18.0
@export var run_tilt_degrees := 2.4
@export var dash_tilt_degrees := 4.0
@export var hurt_tilt_degrees := -6.0

@onready var master_rig: Node2D = $SamMasterRig

var _master_ap: AnimationPlayer
var _skel_node: Node2D
var _meshes_node: Node2D
var _idle_rig: Node2D
var _team_dash_rig: Node2D
var _team_jump_rig: Node2D
var _team_guard_rig: Node2D
var _jump_ap: AnimationPlayer
var _guard_ap: AnimationPlayer

# Weapon mesh nodes on SamMasterRig (for Run / Dash weapon matching)
var _mesh_sword: CanvasItem
var _mesh_crowbar: CanvasItem
var _mesh_hand_empty: CanvasItem

# Weapon hand sprites on TeamJumpRig (Unarmed Jump / Crowbar Jump / Sword Jump)
var _jump_hand_sword: CanvasItem
var _jump_hand_unarmed: CanvasItem
var _jump_hand_crowbar: CanvasItem
var _jump_hips: Node2D
const JUMP_HIPS_BASE_Y := -313.0

var _active_state: StringName = &"Idle_Sword"
var _weapon_mode: StringName = &"sword"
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
var _cripple_time := 0.0
var _intro_sprite: AnimatedSprite2D
var _chamber_pose_frame: int = -1
var _last_combat_state: String = "NONE"
var _last_attack_age: float = -1.0
var _last_facing_sign: float = 1.0

# Upper/lower body split state for smooth Run+Attack ("chân chạy tay đánh") and Air+Attack ("nhảy đánh")
var _run_lower_anim: Animation
var _jump_lower_anim: Animation
var _lower_body_bindings: Array[Dictionary] = []
var _bone_pelvis: Node2D
var _bone_spine: Node2D
var _bone_chest: Node2D
var _bone_head: Node2D
var _bone_upper_arm_r: Node2D
var _run_cycle_time: float = 0.0
var _lower_run_blend: float = 0.0
var _air_lower_time: float = 0.25
var _was_run_attacking: bool = false
var _post_attack_arm_blend: float = 0.0

# 120Hz+ display-rate visual interpolation state (fed by 60Hz set_pose, rendered smoothly in _process)
var _cached_facing: float = 1.0
var _cached_grounded: bool = true
var _cached_vel := Vector2.ZERO
var _cached_target_tilt: float = 0.0
var _cached_target_jump_t: float = 0.0
var _cached_slash_pose: bool = false
var _cached_combat_state: String = "NONE"
var _cached_attack_age: float = 0.0
var _cached_startup_t: float = 0.05
var _cached_active_end_t: float = 0.14
var _cached_state_dur: float = 0.28
var _cached_attack_dir := Vector2.RIGHT
var _cached_use_crowbar: bool = false
var _cached_use_intro_sprite: bool = false
var _is_headless: bool = false


func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"
	if actor == null:
		actor = get_parent() as CharacterBody2D
	if actor != null:
		_combat_node = actor.get_node_or_null("Combat")
	if is_instance_valid(master_rig):
		# Local squash/tilt/attack-offset and bones animate at full display refresh rate (120Hz+)
		# in _process while parent Sam (CharacterBody2D) remains physics-interpolated.
		master_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_master_ap = master_rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
		_skel_node = master_rig.get_node_or_null("Skeleton2D") as Node2D
		_meshes_node = master_rig.get_node_or_null("Meshes") as Node2D
		_idle_rig = master_rig.get_node_or_null("IdleRig") as Node2D
		_team_dash_rig = master_rig.get_node_or_null("TeamDashRig") as Node2D
		_team_jump_rig = master_rig.get_node_or_null("TeamJumpRig") as Node2D
		_team_guard_rig = master_rig.get_node_or_null("TeamGuardRig") as Node2D
		if is_instance_valid(_meshes_node):
			_mesh_sword = _meshes_node.get_node_or_null("SwordMesh") as CanvasItem
			_mesh_crowbar = _meshes_node.get_node_or_null("CrowbarMesh") as CanvasItem
			_mesh_hand_empty = _meshes_node.get_node_or_null("HandEmptyMesh") as CanvasItem
		if is_instance_valid(_team_jump_rig):
			_jump_ap = _team_jump_rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
			_jump_hips = _team_jump_rig.get_node_or_null("Skeleton2D/root/hips") as Node2D
			var jhand := _team_jump_rig.get_node_or_null("Skeleton2D/root/hips/torso/arm_F_upper/arm_F_lower/hand_sword")
			if jhand != null:
				_jump_hand_sword = jhand.get_node_or_null("spr_hand_sword") as CanvasItem
				_jump_hand_unarmed = jhand.get_node_or_null("spr_hand_unarmed") as CanvasItem
				_jump_hand_crowbar = jhand.get_node_or_null("spr_hand_crowbar") as CanvasItem
		if is_instance_valid(_team_guard_rig):
			_guard_ap = _team_guard_rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if is_instance_valid(_master_ap):
			_master_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			if not _master_ap.mixer_applied.is_connected(_on_master_mixer_applied):
				_master_ap.mixer_applied.connect(_on_master_mixer_applied)
			_setup_lower_body_bindings()
		if is_instance_valid(_jump_ap):
			_jump_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		if is_instance_valid(_guard_ap):
			_guard_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		# Keep Skeleton2D bone-buffer sync active even if the scene tree pauses on the exact
		# frame a sub-rig becomes visible (e.g., intro -> KCC encounter dialogue). AnimationPlayers
		# remain PROCESS_MODE_INHERIT so animation playback still freezes cleanly while paused.
		for skel in master_rig.find_children("*", "Skeleton2D", true, false):
			(skel as Node).process_mode = Node.PROCESS_MODE_ALWAYS
		# The gameplay shadow is projected onto the supporting floor by HanoiFloorContact.
		for rig_shadow in master_rig.find_children("Shadow", "CanvasItem", true, false):
			(rig_shadow as CanvasItem).hide()
		for cam in master_rig.find_children("*", "Camera2D", true, false):
			cam.queue_free()
	_build_intro_sprite()
	_play_master_state(&"Idle_Sword", true)
	_apply_foot_anchored_transform(1.0)


func _setup_lower_body_bindings() -> void:
	_lower_body_bindings.clear()
	if not is_instance_valid(master_rig) or not is_instance_valid(_master_ap):
		return
	_bone_pelvis = master_rig.get_node_or_null("Skeleton2D/Pelvis") as Node2D
	_bone_spine = master_rig.get_node_or_null("Skeleton2D/Pelvis/Spine") as Node2D
	_bone_chest = master_rig.get_node_or_null("Skeleton2D/Pelvis/Spine/Chest") as Node2D
	_bone_head = master_rig.get_node_or_null("Skeleton2D/Pelvis/Spine/Chest/Head") as Node2D
	_bone_upper_arm_r = master_rig.get_node_or_null("Skeleton2D/Pelvis/Spine/Chest/UpperArm_R") as Node2D
	if _master_ap.has_animation(&"Run_Sword"):
		_run_lower_anim = _master_ap.get_animation(&"Run_Sword")
	if _master_ap.has_animation(&"Jump"):
		_jump_lower_anim = _master_ap.get_animation(&"Jump")
	for spec in LOWER_BODY_TRACK_SPECS:
		var raw_path: String = spec["path"]
		var parts := raw_path.split(":")
		if parts.size() != 2:
			continue
		var node := master_rig.get_node_or_null(parts[0])
		if node == null:
			continue
		var np := NodePath(raw_path)
		var r_idx := _run_lower_anim.find_track(np, Animation.TYPE_VALUE) if _run_lower_anim != null else -1
		var j_idx := _jump_lower_anim.find_track(np, Animation.TYPE_VALUE) if _jump_lower_anim != null else -1
		_lower_body_bindings.append({
			"node": node,
			"prop": StringName(parts[1]),
			"run_track": r_idx,
			"jump_track": j_idx,
			"is_angle": bool(spec["is_angle"]),
			"is_pelvis_pos": raw_path == "Skeleton2D/Pelvis:position",
		})


func _build_intro_sprite() -> void:
	_intro_sprite = AnimatedSprite2D.new()
	_intro_sprite.name = "SamIntroSprite"
	_intro_sprite.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
		if is_instance_valid(master_rig):
			master_rig.visible = false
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
			if is_instance_valid(master_rig):
				master_rig.visible = false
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
			if is_instance_valid(master_rig):
				master_rig.visible = true
			_play_master_state(_active_state, false)


func trigger_jump_launch() -> void:
	_land_timer = 0.0
	_air_time = 0.0
	_squash_scale = Vector2(0.95, 1.06)
	_play_master_state(&"Jump", true)


func trigger_parry_flash(accurate: bool) -> void:
	_parry_flash_timer = 0.24
	_parry_accurate = accurate
	_squash_scale = Vector2(1.08, 0.94)
	_play_master_state(&"Guard", false)
	if is_instance_valid(_guard_ap) and _guard_ap.has_animation(&"guard_impact"):
		_guard_ap.play(&"guard_impact")
		_guard_ap.seek(0.0, true)
	queue_redraw()


func _get_weapon_visual_mode(combat_node: Node) -> StringName:
	if combat_node == null:
		return &"sword"
	if combat_node.has_method("_is_weapon_locked") and bool(combat_node.call("_is_weapon_locked")):
		return &"unarmed"
	if combat_node.has_method("slash_weapon"):
		var w := int(combat_node.call("slash_weapon"))
		if w == 1:
			return &"crowbar"
	return &"sword"


func _apply_jump_weapon_visual() -> void:
	if is_instance_valid(_jump_hand_sword):
		_jump_hand_sword.visible = _weapon_mode == &"sword"
	if is_instance_valid(_jump_hand_crowbar):
		_jump_hand_crowbar.visible = _weapon_mode == &"crowbar"
	if is_instance_valid(_jump_hand_unarmed):
		_jump_hand_unarmed.visible = _weapon_mode == &"unarmed"


func _on_master_mixer_applied() -> void:
	# Match right-hand weapon mesh across Run_Sword (sword & arm-back crowbar), Run_Unarmed, and Dash!
	if _active_state in [&"Run_Sword", &"Run_Unarmed", &"Dash"]:
		if is_instance_valid(_mesh_sword):
			_mesh_sword.visible = _weapon_mode == &"sword"
		if is_instance_valid(_mesh_crowbar):
			_mesh_crowbar.visible = _weapon_mode == &"crowbar"
		if is_instance_valid(_mesh_hand_empty):
			_mesh_hand_empty.visible = _weapon_mode == &"unarmed"
		# Smoothly ease right arm back behind body right after finishing a running slash
		if _post_attack_arm_blend > 0.001 and _active_state == &"Run_Sword" and is_instance_valid(_bone_upper_arm_r):
			_bone_upper_arm_r.rotation = lerp_angle(_bone_upper_arm_r.rotation, _bone_upper_arm_r.rotation + 0.65, _post_attack_arm_blend)


func _set_sub_rig_visibility(mode: StringName) -> void:
	var show_jump := mode == &"Jump"
	var show_guard := mode == &"Guard"
	var show_idle := mode == &"Idle_Sword" or mode == &"Idle_Unarmed"
	var show_main := not show_jump and not show_guard and not show_idle
	if is_instance_valid(_skel_node):
		_skel_node.visible = show_main
	if is_instance_valid(_meshes_node):
		_meshes_node.visible = show_main
	if is_instance_valid(_idle_rig):
		_idle_rig.visible = show_idle
	if is_instance_valid(_team_dash_rig):
		_team_dash_rig.visible = false
	if is_instance_valid(_team_jump_rig):
		_team_jump_rig.visible = show_jump
	if is_instance_valid(_team_guard_rig):
		_team_guard_rig.visible = show_guard


func _play_master_state(state: StringName, restart: bool = false) -> void:
	var changed := state != _active_state
	_active_state = state
	_set_sub_rig_visibility(state)

	if state == &"Jump":
		_apply_jump_weapon_visual()
		if is_instance_valid(_master_ap):
			_master_ap.pause()
		if is_instance_valid(_guard_ap):
			_guard_ap.pause()
		if is_instance_valid(_jump_ap) and _jump_ap.has_animation(&"jump_air"):
			if changed or restart or _jump_ap.assigned_animation != &"jump_air":
				_jump_ap.assigned_animation = &"jump_air"
		return

	if state == &"Guard":
		if is_instance_valid(_master_ap):
			_master_ap.pause()
		if is_instance_valid(_jump_ap):
			_jump_ap.pause()
		if is_instance_valid(_guard_ap):
			var keep_impact := not changed and not restart and _guard_ap.is_playing() and _guard_ap.current_animation == &"guard_impact"
			if not keep_impact and _guard_ap.has_animation(&"guard_idle"):
				if changed or restart or not _guard_ap.is_playing() or _guard_ap.current_animation != &"guard_idle":
					_guard_ap.play(&"guard_idle")
					if restart or changed:
						_guard_ap.seek(0.0, true)
		return

	if is_instance_valid(_jump_ap):
		_jump_ap.pause()
	if is_instance_valid(_guard_ap):
		_guard_ap.pause()
	if is_instance_valid(_master_ap) and _master_ap.has_animation(state):
		var is_combat_seek := state in [&"Attack", &"Attack_Crowbar", &"Pierce"]
		var is_run_state := state in [&"Run_Sword", &"Run_Unarmed"]
		if changed or restart or _master_ap.current_animation != state or (not is_combat_seek and not _master_ap.is_playing()):
			_master_ap.play(state)
			if restart or changed:
				if is_run_state and _was_run_attacking:
					_master_ap.seek(_run_cycle_time, true)
					_post_attack_arm_blend = 1.0
				else:
					_master_ap.seek(0.0, true)
		_on_master_mixer_applied()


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
	_weapon_mode = _get_weapon_visual_mode(combat_node)
	var crowbar_equipped := _weapon_mode == &"crowbar"
	var sword_equipped := _weapon_mode == &"sword"
	var slash_pose := is_attacking and combat_state_name in SLASH_STATES
	if not slash_pose and _is_headless:
		_attack_scale = _attack_scale.lerp(Vector2.ONE, minf(1.0, dt * 22.0))
		_attack_offset = _attack_offset.lerp(Vector2.ZERO, minf(1.0, dt * 22.0))

	# Detect takeoff and touchdown transitions.
	var jumping_now: bool = not grounded and vel.y < 0.0
	if jumping_now and (_was_grounded or not _was_jumping):
		_squash_scale = Vector2(0.95, 1.06)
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

	var idle_state: StringName = &"Idle_Sword" if sword_equipped else &"Idle_Unarmed"
	# Crowbar runs with the sleek sword arm-back posture (Run_Sword + CrowbarMesh), unarmed swings empty fist.
	var run_state: StringName = &"Run_Unarmed" if _weapon_mode == &"unarmed" else &"Run_Sword"
	var target_state: StringName = idle_state
	var target_tilt: float = 0.0
	var target_speed := 1.0
	var pause_anim := false
	var restart_anim := false
	var slash_seek_time := -1.0
	var jump_seek_time := -1.0
	var attack_direction := Vector2(facing, 0.0)

	# Keep run cycle phase synchronized whenever running normally so Run <-> Run+Attack has 0 phase jump.
	if _active_state in [&"Run_Sword", &"Run_Unarmed"] and is_instance_valid(_master_ap):
		_run_cycle_time = _master_ap.current_animation_position
	if _post_attack_arm_blend > 0.0 and _is_headless:
		_post_attack_arm_blend = maxf(0.0, _post_attack_arm_blend - dt * 11.0)

	_cached_facing = facing
	_cached_grounded = grounded
	_cached_vel = vel
	_cached_slash_pose = slash_pose
	_cached_combat_state = combat_state_name
	_cached_use_crowbar = crowbar_equipped

	if is_dead or is_hurt:
		target_state = idle_state
		target_tilt = hurt_tilt_degrees * facing if is_hurt else 0.0
		pause_anim = true
	elif slash_pose:
		var attack_age: float = float(combat_node.get("attack_age"))
		var state_dur: float = maxf(float(combat_node.get("state_duration")), 0.05)
		var startup_t: float = clampf(float(combat_node.get("startup_time")), 0.015, state_dur * 0.6)
		var active_end_t: float = clampf(float(combat_node.get("active_end_time")), startup_t + 0.02, state_dur * 0.9)
		if combat_state_name != _last_combat_state or attack_age < _last_attack_age:
			restart_anim = true
		_last_attack_age = attack_age
		attack_direction = combat_node.get("direction")
		_cached_attack_age = attack_age
		_cached_startup_t = startup_t
		_cached_active_end_t = active_end_t
		_cached_state_dur = state_dur
		_cached_attack_dir = attack_direction
		var use_crowbar := crowbar_equipped
		if use_crowbar:
			target_state = &"Attack_Crowbar"
			_attack_scale = Vector2.ONE
			_attack_offset = Vector2.ZERO
			var cprof: Array = CROWBAR_PROFILES.get(combat_state_name, CROWBAR_PROFILES["ATTACK1"])
			slash_seek_time = _eval_attack_seek_time(cprof, attack_age, startup_t, active_end_t, state_dur)
			if grounded and absf(vel.x) > 22.0:
				target_tilt = run_tilt_degrees * facing
		elif combat_state_name == "CHARGED_ATTACK":
			target_state = &"Pierce"
			target_tilt = _sync_slash_pose(combat_node, facing, dt)
			slash_seek_time = _eval_attack_seek_time(PIERCE_PROFILE, attack_age, startup_t, active_end_t, state_dur)
		else:
			target_state = &"Attack"
			target_tilt = _sync_slash_pose(combat_node, facing, dt)
			var sword_key := "ATTACK2" if attack_direction.y > 0.1 else combat_state_name
			var sprof: Array = SWORD_PROFILES.get(sword_key, SWORD_PROFILES["ATTACK1"])
			slash_seek_time = _eval_attack_seek_time(sprof, attack_age, startup_t, active_end_t, state_dur)
		# Preserve instant running legs on frame 1 when entering Run+Attack directly from Run.
		if grounded and absf(vel.x) > 22.0 and _active_state in [&"Run_Sword", &"Run_Unarmed"]:
			_lower_run_blend = 1.0
	elif combat_state_name in GUARD_STATES or (_parry_flash_timer > 0.0 and not dashing):
		target_state = &"Guard"
	elif dashing:
		target_state = &"Dash"
		target_tilt = dash_tilt_degrees * facing * 0.35
		target_speed = 2.0
		if dash_started:
			restart_anim = true
	elif not grounded:
		target_state = &"Jump"
		var target_jump_t := clampf(remap(vel.y, -820.0, 680.0, 0.0, 0.66), 0.0, 0.66)
		_cached_target_jump_t = target_jump_t
		if _active_state != &"Jump":
			_jump_anim_time = target_jump_t
		elif _is_headless:
			_jump_anim_time = lerpf(_jump_anim_time, target_jump_t, minf(1.0, dt * 16.0))
		jump_seek_time = _jump_anim_time
		if vel.y > 0.0 and _is_headless:
			var fall_ratio: float = clampf(vel.y / 800.0, 0.0, 1.0)
			var fall_stretch := Vector2(1.0 - 0.04 * fall_ratio, 1.0 + 0.05 * fall_ratio)
			_squash_scale = _squash_scale.lerp(fall_stretch, minf(1.0, dt * 10.0))
	else:
		var speed_x := absf(vel.x)
		if speed_x > 5.0:
			target_state = run_state
			target_tilt = run_tilt_degrees * facing
			target_speed = clampf(speed_x / 360.0, 0.85, 1.45)
		else:
			target_state = idle_state

	_cached_target_tilt = target_tilt
	if not slash_pose:
		_last_attack_age = -1.0
	_last_combat_state = combat_state_name

	_play_master_state(target_state, restart_anim)

	if target_state == &"Jump" and is_instance_valid(_jump_ap) and jump_seek_time >= 0.0:
		_apply_jump_weapon_visual()
		if _jump_ap.has_animation(&"jump_air"):
			if _jump_ap.assigned_animation != &"jump_air":
				_jump_ap.assigned_animation = &"jump_air"
			_jump_ap.seek(jump_seek_time, true)
			_jump_ap.pause()
			# Strip the baked in-place vertical jump arc (-223 bone units = -32 px) from jump_air
			# so Sam's body follows her real CharacterBody2D trajectory smoothly without mid-air surges.
			if is_instance_valid(_jump_hips):
				_jump_hips.position = Vector2(
					_jump_hips.position.x * 0.25,
					lerpf(JUMP_HIPS_BASE_Y, _jump_hips.position.y, 0.10)
				)
	elif target_state != &"Guard" and is_instance_valid(_master_ap):
		if slash_seek_time >= 0.0:
			if _master_ap.assigned_animation != target_state and _master_ap.has_animation(target_state):
				_master_ap.assigned_animation = target_state
			if _is_headless or restart_anim:
				_master_ap.seek(slash_seek_time, true)
				_master_ap.pause()
				_apply_attack_lower_body_split(grounded, vel, facing, dt if _is_headless else 0.0)
				_apply_directional_attack_pitch(attack_direction)
		elif pause_anim:
			_master_ap.pause()
		else:
			_master_ap.speed_scale = target_speed
		_on_master_mixer_applied()

	if not slash_pose:
		_was_run_attacking = false
		_lower_run_blend = 0.0

	if _is_headless:
		_squash_scale = _squash_scale.lerp(Vector2.ONE, minf(1.0, dt * squash_recovery_speed))
		_current_tilt_deg = lerpf(_current_tilt_deg, target_tilt, minf(1.0, dt * 16.0))

	var tint := Color.WHITE
	if is_hurt:
		tint = Color(1.0, 0.55, 0.55, 1.0)
	elif _parry_flash_timer > 0.0:
		tint = Color(0.55, 1.0, 0.78, 1.0) if _parry_accurate else Color(1.0, 0.85, 0.45, 1.0)
	elif is_invincible:
		var pulse: float = 0.75 + 0.25 * sin(inv_timer * 36.0)
		tint = Color(1.0, pulse, pulse, 1.0)

	if is_instance_valid(master_rig):
		master_rig.modulate = tint

	var is_slow_walk: bool = bool(actor.get("opening_slow_walk_mode"))
	var use_intro_sprite := _chamber_pose_frame >= 0 or (is_slow_walk and grounded and not is_dead)
	_cached_use_intro_sprite = use_intro_sprite
	if use_intro_sprite and is_instance_valid(_intro_sprite):
		if is_instance_valid(master_rig):
			master_rig.visible = false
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
			if _intro_sprite.animation != &"limp_walk" or not _intro_sprite.is_playing():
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
		if is_instance_valid(master_rig):
			master_rig.visible = true
		_apply_foot_anchored_transform(facing)

	var needs_overlay_draw: bool = (
		_parry_flash_timer > 0.0
		or combat_state_name == "PARRY"
	)
	if needs_overlay_draw or _had_overlay_draw:
		_had_overlay_draw = needs_overlay_draw
		queue_redraw()


func _process(dt: float) -> void:
	if _is_headless or actor == null:
		return
	var tree := get_tree()
	if tree == null or tree.paused:
		return

	if _post_attack_arm_blend > 0.0:
		_post_attack_arm_blend = maxf(0.0, _post_attack_arm_blend - dt * 11.0)
	if not _cached_slash_pose:
		var k_atk := 1.0 - exp(-dt * 22.0)
		_attack_scale = _attack_scale.lerp(Vector2.ONE, k_atk)
		_attack_offset = _attack_offset.lerp(Vector2.ZERO, k_atk)

	if _active_state == &"Jump" and not _cached_use_intro_sprite:
		_jump_anim_time = lerpf(_jump_anim_time, _cached_target_jump_t, 1.0 - exp(-dt * 16.0))
		if _cached_vel.y > 0.0:
			var fall_ratio: float = clampf(_cached_vel.y / 800.0, 0.0, 1.0)
			var fall_stretch := Vector2(1.0 - 0.04 * fall_ratio, 1.0 + 0.05 * fall_ratio)
			_squash_scale = _squash_scale.lerp(fall_stretch, 1.0 - exp(-dt * 10.0))
		if is_instance_valid(_jump_ap) and _jump_ap.has_animation(&"jump_air"):
			if _jump_ap.assigned_animation != &"jump_air":
				_jump_ap.assigned_animation = &"jump_air"
			_jump_ap.seek(_jump_anim_time, true)
			_jump_ap.pause()
			if is_instance_valid(_jump_hips):
				_jump_hips.position = Vector2(
					_jump_hips.position.x * 0.25,
					lerpf(JUMP_HIPS_BASE_Y, _jump_hips.position.y, 0.10)
				)
	elif _cached_slash_pose and not _cached_use_intro_sprite and is_instance_valid(_master_ap) and _active_state in [&"Attack", &"Attack_Crowbar", &"Pierce"]:
		var tick_sec := 1.0 / maxf(1.0, float(Engine.physics_ticks_per_second))
		var interp_age := minf(_cached_state_dur, _cached_attack_age + Engine.get_physics_interpolation_fraction() * tick_sec)
		var seek_t := 0.0
		if _cached_use_crowbar:
			var cprof: Array = CROWBAR_PROFILES.get(_cached_combat_state, CROWBAR_PROFILES["ATTACK1"])
			seek_t = _eval_attack_seek_time(cprof, interp_age, _cached_startup_t, _cached_active_end_t, _cached_state_dur)
		elif _cached_combat_state == "CHARGED_ATTACK":
			seek_t = _eval_attack_seek_time(PIERCE_PROFILE, interp_age, _cached_startup_t, _cached_active_end_t, _cached_state_dur)
		else:
			var sword_key := "ATTACK2" if _cached_attack_dir.y > 0.1 else _cached_combat_state
			var sprof: Array = SWORD_PROFILES.get(sword_key, SWORD_PROFILES["ATTACK1"])
			seek_t = _eval_attack_seek_time(sprof, interp_age, _cached_startup_t, _cached_active_end_t, _cached_state_dur)
		if _master_ap.assigned_animation != _active_state and _master_ap.has_animation(_active_state):
			_master_ap.assigned_animation = _active_state
		_master_ap.seek(seek_t, true)
		_master_ap.pause()
		_apply_attack_lower_body_split(_cached_grounded, _cached_vel, _cached_facing, dt)
		_apply_directional_attack_pitch(_cached_attack_dir)
		_on_master_mixer_applied()

	_squash_scale = _squash_scale.lerp(Vector2.ONE, 1.0 - exp(-dt * squash_recovery_speed))
	_current_tilt_deg = lerpf(_current_tilt_deg, _cached_target_tilt, 1.0 - exp(-dt * 16.0))
	if not _cached_use_intro_sprite:
		_apply_foot_anchored_transform(_cached_facing)


func _eval_attack_seek_time(profile: Array, age: float, startup: float, active_end: float, dur: float) -> float:
	var t_start: float = float(profile[0])
	var t_apex: float = float(profile[1])
	var t_impact: float = float(profile[2])
	var t_end: float = float(profile[3])
	if age <= startup:
		var u := clampf(age / maxf(startup, 0.001), 0.0, 1.0)
		return lerpf(t_start, t_apex, 1.0 - (1.0 - u) * (1.0 - u))
	if age <= active_end:
		var u := clampf((age - startup) / maxf(active_end - startup, 0.001), 0.0, 1.0)
		var inv := 1.0 - u
		return lerpf(t_apex, t_impact, 1.0 - inv * inv * inv)
	var u := clampf((age - active_end) / maxf(dur - active_end, 0.001), 0.0, 1.0)
	return lerpf(t_impact, t_end, 1.0 - (1.0 - u) * (1.0 - u))


func _apply_attack_lower_body_split(grounded: bool, vel: Vector2, facing: float, dt: float) -> void:
	if _lower_body_bindings.is_empty() or not is_instance_valid(_bone_pelvis):
		return
	var atk_pelvis_rot := _bone_pelvis.rotation

	if not grounded:
		# Mid-air attack: keep agile velocity-driven Jump legs instead of stiff ground-lunge legs!
		_was_run_attacking = false
		_lower_run_blend = 0.0
		if _jump_lower_anim == null:
			return
		var air_u := clampf(remap(vel.y, -550.0, 550.0, 0.0, 1.0), 0.0, 1.0)
		var target_air_t := lerpf(0.10, 0.60, air_u)
		_air_lower_time = lerpf(_air_lower_time, target_air_t, minf(1.0, dt * 16.0))
		for b in _lower_body_bindings:
			var j_idx: int = b["jump_track"]
			if j_idx < 0:
				continue
			var node: Node = b["node"]
			var prop: StringName = b["prop"]
			if b["is_pelvis_pos"]:
				node.set(prop, Vector2(0.0, -430.0 - 70.0 * sin(air_u * PI)))
			else:
				node.set(prop, _jump_lower_anim.value_track_interpolate(j_idx, _air_lower_time))
		var delta_p := _bone_pelvis.rotation - atk_pelvis_rot
		if is_instance_valid(_bone_spine):
			_bone_spine.rotation -= delta_p * 0.50
		if is_instance_valid(_bone_head):
			_bone_head.rotation -= delta_p * 0.25
		return

	# Grounded attack: if moving horizontally, run legs continuously ("chân chạy tay đánh")!
	var speed_x := absf(vel.x)
	var is_moving := speed_x > 22.0
	var target_blend := 1.0 if is_moving else 0.0
	_lower_run_blend = move_toward(_lower_run_blend, target_blend, dt * 15.0)
	_was_run_attacking = _lower_run_blend > 0.15
	if _lower_run_blend <= 0.001 or _run_lower_anim == null:
		return

	var run_len := maxf(_run_lower_anim.length, 0.05)
	var run_speed := clampf(speed_x / 360.0, 0.85, 1.45)
	var dir_sign := 1.0 if (vel.x * facing) >= 0.0 else -1.0
	_run_cycle_time = fposmod(_run_cycle_time + dt * run_speed * dir_sign, run_len)

	for b in _lower_body_bindings:
		var r_idx: int = b["run_track"]
		if r_idx < 0:
			continue
		var node: Node = b["node"]
		var prop: StringName = b["prop"]
		var run_val: Variant = _run_lower_anim.value_track_interpolate(r_idx, _run_cycle_time)
		if _lower_run_blend >= 0.999:
			node.set(prop, run_val)
		elif b["is_angle"]:
			node.set(prop, lerp_angle(float(node.get(prop)), float(run_val), _lower_run_blend))
		else:
			node.set(prop, (node.get(prop) as Vector2).lerp(run_val as Vector2, _lower_run_blend))

	var delta_p := _bone_pelvis.rotation - atk_pelvis_rot
	if is_instance_valid(_bone_spine):
		_bone_spine.rotation -= delta_p * 0.45 * _lower_run_blend
	if is_instance_valid(_bone_head):
		_bone_head.rotation -= delta_p * 0.35 * _lower_run_blend


func _apply_directional_attack_pitch(attack_dir: Vector2) -> void:
	if absf(attack_dir.y) < 0.1:
		return
	if attack_dir.y < 0.0:
		if is_instance_valid(_bone_spine):
			_bone_spine.rotation -= 0.14
		if is_instance_valid(_bone_chest):
			_bone_chest.rotation -= 0.16
		if is_instance_valid(_bone_head):
			_bone_head.rotation -= 0.12
		if is_instance_valid(_bone_upper_arm_r):
			_bone_upper_arm_r.rotation -= 1.05
	else:
		if is_instance_valid(_bone_spine):
			_bone_spine.rotation += 0.14
		if is_instance_valid(_bone_chest):
			_bone_chest.rotation += 0.16
		if is_instance_valid(_bone_head):
			_bone_head.rotation += 0.12
		if is_instance_valid(_bone_upper_arm_r):
			_bone_upper_arm_r.rotation += 0.68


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


func _apply_foot_anchored_transform(facing: float = 1.0) -> void:
	if not is_instance_valid(master_rig):
		return
	var dir_sign := -1.0 if facing < 0.0 else 1.0
	_last_facing_sign = dir_sign
	var state_scale: float = float(STATE_SCALE_MULTS.get(_active_state, 1.0))
	var scale_y_mult := base_scale.y * state_scale * _squash_scale.y * _attack_scale.y
	var sx := MASTER_RIG_SCALE * base_scale.x * state_scale * _squash_scale.x * _attack_scale.x * dir_sign
	var sy := MASTER_RIG_SCALE * scale_y_mult
	var raw_sole_y: float = float(STATE_RAW_SOLE_Y.get(_active_state, 0.0))
	var target_sole_y: float = DASH_TARGET_SOLE_Y if _active_state == &"Dash" else GROUNDED_TARGET_SOLE_Y
	master_rig.scale = Vector2(sx, sy)
	master_rig.rotation_degrees = _current_tilt_deg
	master_rig.position = Vector2(0.0, foot_anchor_y + target_sole_y - raw_sole_y * scale_y_mult) + _attack_offset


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

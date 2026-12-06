class_name NeoHornetBoss
extends CharacterBody2D

const HURTBOX_SCRIPT := preload("res://scenes/combat/hurtbox/hurtbox.gd")
const TEX_SPEN: Texture2D = preload("res://assets/characters/boss_neo/spen_weapon.png")
const NEO_PIXELLAB_ROOT := "res://assets/characters/boss_neo/pixellab"
const STORM_RADIUS := 165.0
const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const PHASE_FLARE_TIME := 0.74

enum State {
	INACTIVE,
	IDLE_RECOVER,
	EVADE_BACKSTEP,
	REPOSITION_RUN,
	GROUND_DASH_WINDUP,
	GROUND_DASH_ACTIVE,
	GROUND_DASH_RECOVER,
	AIR_DIVE_JUMP,
	AIR_DIVE_HOVER,
	AIR_DIVE_ACTIVE,
	AIR_DIVE_LAND,
	THROW_WINDUP,
	THROW_OUT,
	THROW_PAUSE,
	THROW_RETURN,
	STORM_JUMP,
	STORM_WINDUP,
	STORM_ACTIVE,
	BARB_JUMP,
	BARB_DEPLOY,
	COUNTER_STANCE,
	STAGGER
}

@export var maximum_health: int = 60
@export var arena_min_x: float = -520.0
@export var arena_max_x: float = 1950.0
@export var floor_y: float = -1000.0
@export var contact_damage: int = 1

var health: int = 60
var ai_enabled: bool = false
var facing: float = 1.0
var state: State = State.IDLE_RECOVER
var current_phase: int:
	get:
		return 2 if _is_phase2() else 1

var _state_timer: float = 0.0
var _anim_time: float = 0.0
var _contact_cooldown: float = 0.0
var _attack_hit_cooldown: float = 0.0
var _stagger_damage_accum: int = 0
var _hit_flash_timer: float = 0.0
var _last_moves: Array[String] = []
var _move_dir: Vector2 = Vector2.RIGHT
var _storm_airborne: bool = false
var _counter_triggered: bool = false

# S Pen Boomerang Throw state
var _pen_pos: Vector2 = Vector2.ZERO
var _pen_start: Vector2 = Vector2.ZERO
var _pen_target: Vector2 = Vector2.ZERO
var _pen_active: bool = false
var _pen_rot: float = 0.0

# Active Barb Traps
var _active_traps: Array[Node2D] = []
var _afterimages: Array[Dictionary] = []
var _afterimage_timer: float = 0.0
var _phase_flare := 0.0
var _dive_impact := Vector2.ZERO
var _dive_landed := false

var _visuals: Node2D
var _anim_sprite: AnimatedSprite2D
var _pen_holder: Node2D
var _pen_glow: Sprite2D
var _hurtbox: Area2D
var _contact_area: Area2D
var _fx_layer: Node2D

func get_boss_title() -> String:
	return "THẦN ĐẤU TRƯỜNG · NEO"

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 8.0
	health = maximum_health

	_build_nodes()
	_enter_state(State.IDLE_RECOVER)
	preload("res://scenes/vfx/boss_feedback.gd").attach(self)

func _build_nodes() -> void:
	if not has_node("BodyShape"):
		var body_col := CollisionShape2D.new()
		body_col.name = "BodyShape"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(44.0, 96.0)
		body_col.shape = rect
		body_col.position = Vector2(0.0, -48.0)
		add_child(body_col)

	if not has_node("Hurtbox"):
		_hurtbox = Area2D.new()
		_hurtbox.name = "Hurtbox"
		_hurtbox.collision_layer = 4
		_hurtbox.collision_mask = 0
		_hurtbox.monitoring = false
		_hurtbox.set_script(HURTBOX_SCRIPT)
		_hurtbox.set("receiver", self)
		_hurtbox.set("pogo_enabled", true)
		var hcol := CollisionShape2D.new()
		hcol.name = "CollisionShape2D"
		var hrect := RectangleShape2D.new()
		hrect.size = Vector2(54.0, 106.0)
		hcol.shape = hrect
		hcol.position = Vector2(0.0, -53.0)
		_hurtbox.add_child(hcol)
		add_child(_hurtbox)
	else:
		_hurtbox = get_node("Hurtbox") as Area2D

	if not has_node("ContactArea"):
		_contact_area = Area2D.new()
		_contact_area.name = "ContactArea"
		_contact_area.collision_layer = 0
		_contact_area.collision_mask = 2
		_contact_area.monitorable = false
		var ccol := CollisionShape2D.new()
		ccol.name = "CollisionShape2D"
		var crect := RectangleShape2D.new()
		crect.size = Vector2(40.0, 88.0)
		ccol.shape = crect
		ccol.position = Vector2(0.0, -44.0)
		_contact_area.add_child(ccol)
		add_child(_contact_area)
	else:
		_contact_area = get_node("ContactArea") as Area2D

	if not has_node("NeoVisuals"):
		_visuals = Node2D.new()
		_visuals.name = "NeoVisuals"
		add_child(_visuals)

		_anim_sprite = AnimatedSprite2D.new()
		_anim_sprite.name = "NeoAnimatedSprite"
		_anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_anim_sprite.scale = Vector2(0.92, 0.92)
		_anim_sprite.position = Vector2(0.0, -54.28)
		_anim_sprite.sprite_frames = _build_neo_sprite_frames()
		_anim_sprite.play(&"idle")
		_visuals.add_child(_anim_sprite)

		_pen_holder = Node2D.new()
		_pen_holder.name = "NeoSPenHolder"
		_pen_holder.position = Vector2(20.0, -52.0)
		var s_pen := 92.0 / float(TEX_SPEN.get_height())

		_pen_glow = Sprite2D.new()
		_pen_glow.name = "SPenGlow"
		_pen_glow.texture = TEX_SPEN
		_pen_glow.scale = Vector2(s_pen * 1.18, s_pen * 1.18)
		_pen_glow.position = Vector2(0.0, -32.0)
		_pen_glow.modulate = Color(0.25, 0.92, 1.0, 0.55)
		_pen_holder.add_child(_pen_glow)

		var pen_main := Sprite2D.new()
		pen_main.name = "SPenMain"
		pen_main.texture = TEX_SPEN
		pen_main.scale = Vector2(s_pen, s_pen)
		pen_main.position = Vector2(0.0, -32.0)
		_pen_holder.add_child(pen_main)

		_visuals.add_child(_pen_holder)
	else:
		_visuals = get_node("NeoVisuals") as Node2D
		_anim_sprite = _visuals.get_node_or_null("NeoAnimatedSprite") as AnimatedSprite2D
		_pen_holder = _visuals.get_node_or_null("NeoSPenHolder") as Node2D
		if _pen_holder != null:
			_pen_glow = _pen_holder.get_node_or_null("SPenGlow") as Sprite2D

	if has_node("HealthLabel"):
		get_node("HealthLabel").queue_free()

	if not has_node("HornetFX"):
		_fx_layer = _HornetFXLayer.new()
		_fx_layer.name = "HornetFX"
		_fx_layer.boss = self
		add_child(_fx_layer)
	else:
		_fx_layer = get_node("HornetFX") as Node2D

static var _cached_neo_frames: SpriteFrames = null

func _build_neo_sprite_frames() -> SpriteFrames:
	if _cached_neo_frames != null:
		return _cached_neo_frames
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	var specs := {
		"idle": {"count": 4, "fps": 6.0, "loop": true},
		"run": {"count": 6, "fps": 12.0, "loop": true},
		"jump": {"count": 9, "fps": 12.0, "loop": false},
		"attack": {"count": 6, "fps": 14.0, "loop": false},
		"hurt": {"count": 6, "fps": 10.0, "loop": false}
	}
	for anim_key in specs.keys():
		var anim_name := StringName(anim_key)
		var cfg: Dictionary = specs[anim_key]
		sf.add_animation(anim_name)
		sf.set_animation_loop(anim_name, bool(cfg["loop"]))
		sf.set_animation_speed(anim_name, float(cfg["fps"]))
		for i in range(int(cfg["count"])):
			var path := "%s/animations/%s/frame_%03d.png" % [NEO_PIXELLAB_ROOT, anim_key, i]
			var tex := load(path) as Texture2D
			if tex != null:
				sf.add_frame(anim_name, tex)
	_cached_neo_frames = sf
	return _cached_neo_frames

func _is_phase2() -> bool:
	return health <= int(ceil(float(maximum_health) * 0.68))

func _get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D

func _face_player() -> void:
	var p := _get_player()
	if is_instance_valid(p):
		var dx := p.global_position.x - global_position.x
		if absf(dx) > 8.0:
			facing = 1.0 if dx >= 0.0 else -1.0

func clear_active_hazards() -> void:
	_pen_active = false
	_afterimages.clear()
	_phase_flare = 0.0
	_dive_landed = false
	for trap in _active_traps:
		if is_instance_valid(trap):
			trap.queue_free()
	_active_traps.clear()

func receive_hit(damage: int, hit_dir: Vector2, point: Vector2) -> bool:
	if not ai_enabled or damage <= 0 or health <= 0:
		return false

	# Hornet Sentinel Counter Stance: parries melee strikes and launches an instant counter-dash!
	if state == State.COUNTER_STANCE and not _counter_triggered:
		_counter_triggered = true
		_spawn_parry_spark(point)
		_play_sfx("parry", 0.03)
		_face_player()
		_enter_state(State.GROUND_DASH_ACTIVE)
		return true

	var previous_phase := current_phase
	health = maxi(0, health - damage)
	if health > 0 and previous_phase != current_phase:
		_phase_flare = PHASE_FLARE_TIME
	_hit_flash_timer = 0.12
	_stagger_damage_accum += damage

	if state == State.STAGGER and _state_timer < 0.78:
		# Woken up early by a follow-up strike -> quick Hornet backstep evade!
		_face_player()
		_enter_state(State.EVADE_BACKSTEP)
	elif _stagger_damage_accum >= 14 and health > 0:
		_stagger_damage_accum = 0
		_pen_active = false
		_enter_state(State.STAGGER)
	elif state == State.IDLE_RECOVER and absf(hit_dir.x) > 0.1:
		velocity.x = signf(hit_dir.x) * 140.0

	_update_label()
	return true

func _physics_process(dt: float) -> void:
	_anim_time += dt
	_contact_cooldown = maxf(0.0, _contact_cooldown - dt)
	_attack_hit_cooldown = maxf(0.0, _attack_hit_cooldown - dt)
	_hit_flash_timer = maxf(0.0, _hit_flash_timer - dt)
	_phase_flare = maxf(0.0, _phase_flare - dt)

	# Decay afterimages
	for i in range(_afterimages.size() - 1, -1, -1):
		_afterimages[i]["life"] = float(_afterimages[i]["life"]) - dt
		if float(_afterimages[i]["life"]) <= 0.0:
			_afterimages.remove_at(i)

	if not ai_enabled:
		velocity = Vector2.ZERO
		_update_visuals(dt)
		return

	_state_timer -= dt
	var gravity := 1950.0
	var p2 := _is_phase2()

	match state:
		State.IDLE_RECOVER:
			_face_player()
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * dt)
			if not is_on_floor():
				velocity.y += gravity * dt
			if _state_timer <= 0.0:
				_choose_next_hornet_move()

		State.EVADE_BACKSTEP:
			velocity.y += gravity * dt
			if _state_timer <= 0.0 and is_on_floor():
				velocity.x = 0.0
				_enter_state(State.IDLE_RECOVER)

		State.REPOSITION_RUN:
			velocity.y += gravity * dt
			if global_position.x <= arena_min_x + 40.0 or global_position.x >= arena_max_x - 40.0:
				velocity.x = -velocity.x
			if _state_timer <= 0.0:
				_enter_state(State.IDLE_RECOVER)

		State.GROUND_DASH_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 2800.0 * dt)
			velocity.y += gravity * dt
			if _state_timer <= 0.0:
				_enter_state(State.GROUND_DASH_ACTIVE)

		State.GROUND_DASH_ACTIVE:
			velocity = Vector2(facing * (1040.0 if p2 else 920.0), 0.0)
			_spawn_afterimage(dt, Color(0.35, 0.98, 1.0, 0.5))
			if is_on_wall() or global_position.x <= arena_min_x + 24.0 or global_position.x >= arena_max_x - 24.0 or _state_timer <= 0.0:
				_enter_state(State.GROUND_DASH_RECOVER)

		State.GROUND_DASH_RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 3200.0 * dt)
			velocity.y += gravity * dt
			if _state_timer <= 0.0:
				_enter_state(State.IDLE_RECOVER)

		State.AIR_DIVE_JUMP:
			velocity.y += gravity * dt
			if _state_timer <= 0.0 or velocity.y >= -60.0 or global_position.y <= floor_y - 260.0:
				_enter_state(State.AIR_DIVE_HOVER)

		State.AIR_DIVE_HOVER:
			velocity = Vector2.ZERO
			_face_player()
			var p := _get_player()
			if is_instance_valid(p):
				var target_pt := p.global_position + Vector2(0.0, -24.0)
				var raw := (target_pt - global_position).normalized()
				raw.y = maxf(raw.y, 0.42)
				_move_dir = raw.normalized()
			else:
				_move_dir = Vector2(facing * 0.7, 0.72).normalized()
			if _state_timer <= 0.0:
				_enter_state(State.AIR_DIVE_ACTIVE)

		State.AIR_DIVE_ACTIVE:
			var dive_speed := 1140.0 if p2 else 1020.0
			velocity = _move_dir * dive_speed
			_spawn_afterimage(dt, Color(1.0, 0.45, 0.55, 0.55) if p2 else Color(0.35, 0.98, 1.0, 0.55))
			if is_on_floor() or global_position.y >= floor_y - 2.0 or _state_timer <= 0.0:
				_enter_state(State.AIR_DIVE_LAND)

		State.AIR_DIVE_LAND:
			velocity.x = move_toward(velocity.x, 0.0, 3200.0 * dt)
			velocity.y += gravity * dt
			if _state_timer <= 0.0:
				_enter_state(State.IDLE_RECOVER)

		State.THROW_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * dt)
			velocity.y += gravity * dt
			if _state_timer <= 0.0:
				_enter_state(State.THROW_OUT)

		State.THROW_OUT:
			velocity = Vector2.ZERO
			var t := 1.0 - clampf(_state_timer / 0.34, 0.0, 1.0)
			_pen_pos = _pen_start.lerp(_pen_target, ease(t, 0.65))
			_pen_rot += dt * 26.0
			_check_pen_hit()
			if _state_timer <= 0.0:
				_enter_state(State.THROW_PAUSE)

		State.THROW_PAUSE:
			velocity = Vector2.ZERO
			_pen_rot += dt * 30.0
			_check_pen_hit()
			if _state_timer <= 0.0:
				_enter_state(State.THROW_RETURN)

		State.THROW_RETURN:
			velocity = Vector2.ZERO
			var t := 1.0 - clampf(_state_timer / 0.30, 0.0, 1.0)
			var hand_pos := global_position + Vector2(facing * 24.0, -52.0)
			_pen_pos = _pen_target.lerp(hand_pos, ease(t, 1.4))
			_pen_rot += dt * 28.0
			_check_pen_hit()
			if _state_timer <= 0.0:
				_pen_active = false
				_enter_state(State.IDLE_RECOVER)

		State.STORM_JUMP:
			velocity.y += gravity * dt
			if _state_timer <= 0.0 or velocity.y >= -40.0 or global_position.y <= floor_y - 210.0:
				_enter_state(State.STORM_WINDUP)

		State.STORM_WINDUP:
			if not _storm_airborne:
				velocity.y += gravity * dt
				velocity.x = move_toward(velocity.x, 0.0, 2400.0 * dt)
			else:
				velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_enter_state(State.STORM_ACTIVE)

		State.STORM_ACTIVE:
			if not _storm_airborne:
				velocity.y += gravity * dt
			else:
				velocity = Vector2.ZERO
			_check_storm_hit()
			if _state_timer <= 0.0:
				_storm_airborne = false
				_enter_state(State.IDLE_RECOVER)

		State.BARB_JUMP:
			velocity.y += gravity * dt
			if _state_timer <= 0.0 or velocity.y >= -40.0 or global_position.y <= floor_y - 220.0:
				_enter_state(State.BARB_DEPLOY)

		State.BARB_DEPLOY:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_enter_state(State.IDLE_RECOVER)

		State.COUNTER_STANCE:
			_face_player()
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * dt)
			velocity.y += gravity * dt
			if _state_timer <= 0.0:
				_enter_state(State.IDLE_RECOVER)

		State.STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 1800.0 * dt)
			velocity.y += gravity * dt
			if _state_timer <= 0.0:
				_enter_state(State.EVADE_BACKSTEP)

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
	if global_position.y > floor_y:
		global_position.y = floor_y
		velocity.y = 0.0

	_check_contact_damage()
	_update_visuals(dt)

func _enter_state(new_state: State) -> void:
	state = new_state
	_dive_landed = new_state == State.AIR_DIVE_LAND and absf(global_position.y - floor_y) < 40.0
	if _dive_landed:
		_dive_impact = Vector2(global_position.x, floor_y)
	var p2 := _is_phase2()
	match new_state:
		State.IDLE_RECOVER:
			_state_timer = randf_range(0.22, 0.36) if p2 else randf_range(0.36, 0.56)
			_pen_active = false
		State.EVADE_BACKSTEP:
			_face_player()
			var back_dir := -facing
			if global_position.x < arena_min_x + 140.0:
				back_dir = 1.0
			elif global_position.x > arena_max_x - 140.0:
				back_dir = -1.0
			velocity = Vector2(back_dir * 460.0, -340.0)
			_state_timer = 0.12
		State.REPOSITION_RUN:
			_face_player()
			var p := _get_player()
			var dist := absf(p.global_position.x - global_position.x) if is_instance_valid(p) else 300.0
			var dir := facing if dist > 260.0 else -facing
			velocity.x = dir * (480.0 if p2 else 410.0)
			_state_timer = randf_range(0.25, 0.42)
		State.GROUND_DASH_WINDUP:
			_face_player()
			_state_timer = 0.28 if p2 else 0.38
			_play_sfx("terminal_click", 0.02)
		State.GROUND_DASH_ACTIVE:
			_state_timer = 0.32
			_play_sfx("dash", 0.03)
		State.GROUND_DASH_RECOVER:
			_state_timer = 0.20 if p2 else 0.28
		State.AIR_DIVE_JUMP:
			_face_player()
			velocity = Vector2(facing * 180.0, -880.0)
			_state_timer = 0.36
			_play_sfx("jump", 0.03)
		State.AIR_DIVE_HOVER:
			velocity = Vector2.ZERO
			_state_timer = 0.24 if p2 else 0.34
		State.AIR_DIVE_ACTIVE:
			_state_timer = 0.65
			_play_sfx("slash", 0.04)
		State.AIR_DIVE_LAND:
			velocity.y = 0.0
			_state_timer = 0.18 if p2 else 0.25
			_play_sfx("boss_roar", 0.02)
		State.THROW_WINDUP:
			_face_player()
			_state_timer = 0.34 if p2 else 0.42
			_play_sfx("terminal_click", 0.02)
		State.THROW_OUT:
			_pen_active = true
			_pen_start = global_position + Vector2(facing * 24.0, -52.0)
			var reach := clampf(540.0, 260.0, (arena_max_x - _pen_start.x) if facing > 0.0 else (_pen_start.x - arena_min_x))
			_pen_target = _pen_start + Vector2(facing * reach, 0.0)
			_pen_pos = _pen_start
			_state_timer = 0.34
			_play_sfx("slash", 0.04)
		State.THROW_PAUSE:
			_state_timer = 0.10 if p2 else 0.14
		State.THROW_RETURN:
			_state_timer = 0.30
			_play_sfx("dash", 0.02)
		State.STORM_JUMP:
			_face_player()
			_storm_airborne = true
			velocity = Vector2(facing * 140.0, -820.0)
			_state_timer = 0.32
			_play_sfx("jump", 0.03)
		State.STORM_WINDUP:
			_state_timer = 0.38 if p2 else 0.48
			_play_sfx("terminal_click", 0.03)
		State.STORM_ACTIVE:
			_state_timer = 0.56
			_play_sfx("slash", 0.04)
		State.BARB_JUMP:
			_face_player()
			velocity = Vector2(-facing * 120.0, -840.0)
			_state_timer = 0.30
			_play_sfx("jump", 0.03)
		State.BARB_DEPLOY:
			velocity = Vector2.ZERO
			_spawn_hornet_barbs()
			_state_timer = 0.28
			_play_sfx("boss_warning", 0.03)
		State.COUNTER_STANCE:
			_face_player()
			_counter_triggered = false
			_state_timer = 0.55
			_play_sfx("parry", 0.02)
		State.STAGGER:
			velocity = Vector2(-facing * 160.0, -140.0)
			_state_timer = 0.95
			_play_sfx("boss_roar", 0.03)
	_update_label()

func _choose_next_hornet_move() -> void:
	var p := _get_player()
	var dist := absf(p.global_position.x - global_position.x) if is_instance_valid(p) else 320.0
	var p2 := _is_phase2()

	# Cleanup freed traps
	for i in range(_active_traps.size() - 1, -1, -1):
		if not is_instance_valid(_active_traps[i]):
			_active_traps.remove_at(i)

	var candidates: Array[String] = []
	if dist < 150.0:
		candidates = ["evade", "storm_ground", "ground_dash"]
		if p2:
			candidates.append("counter")
			candidates.append("storm_air")
	elif dist < 380.0:
		candidates = ["ground_dash", "air_dive", "throw", "storm_ground", "storm_air"]
		if p2:
			candidates.append("counter")
			if _active_traps.size() < 2:
				candidates.append("barbs")
	else:
		candidates = ["ground_dash", "air_dive", "throw", "run"]
		if p2 and _active_traps.size() < 2:
			candidates.append("barbs")

	# Anti-repeat filter: avoid repeating the exact last move twice
	var filtered: Array[String] = []
	for c in candidates:
		if _last_moves.is_empty() or _last_moves.back() != c:
			filtered.append(c)
	if filtered.is_empty():
		filtered = candidates

	var pick: String = filtered[randi() % filtered.size()]
	_last_moves.append(pick)
	if _last_moves.size() > 3:
		_last_moves.remove_at(0)

	match pick:
		"evade":
			_enter_state(State.EVADE_BACKSTEP)
		"run":
			_enter_state(State.REPOSITION_RUN)
		"ground_dash":
			_enter_state(State.GROUND_DASH_WINDUP)
		"air_dive":
			_enter_state(State.AIR_DIVE_JUMP)
		"throw":
			_enter_state(State.THROW_WINDUP)
		"storm_ground":
			_storm_airborne = false
			_enter_state(State.STORM_WINDUP)
		"storm_air":
			_enter_state(State.STORM_JUMP)
		"barbs":
			_enter_state(State.BARB_JUMP)
		"counter":
			_enter_state(State.COUNTER_STANCE)

func _spawn_hornet_barbs() -> void:
	var parent: Node = get_parent() if is_instance_valid(get_parent()) else self
	var count := 3 if _active_traps.is_empty() else 2
	for i in range(count):
		if _active_traps.size() >= 4:
			break
		var trap := _HornetBarbTrap.new()
		var off_x := (float(i) - float(count - 1) * 0.5) * 210.0 + randf_range(-40.0, 40.0)
		var spawn_x := clampf(global_position.x + off_x, arena_min_x + 120.0, arena_max_x - 120.0)
		var spawn_y := floor_y - randf_range(115.0, 225.0)
		trap.global_position = Vector2(spawn_x, spawn_y)
		parent.add_child(trap)
		_active_traps.append(trap)

func _check_contact_damage() -> void:
	if _contact_cooldown > 0.0 or _contact_area == null or state == State.STAGGER:
		return
	for body in _contact_area.get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			_contact_cooldown = 0.65
			body.call("take_damage", contact_damage, global_position, true)
			return

func _check_pen_hit() -> void:
	if not _pen_active or _attack_hit_cooldown > 0.0:
		return
	var p := _get_player()
	if not is_instance_valid(p):
		return
	var p_center := p.global_position + Vector2(0.0, 24.0)
	if p_center.distance_to(_pen_pos) <= 44.0 and p.has_method("take_damage"):
		_attack_hit_cooldown = 0.45
		p.call("take_damage", 1, _pen_pos, true)

func _check_storm_hit() -> void:
	if _attack_hit_cooldown > 0.0:
		return
	var p := _get_player()
	if not is_instance_valid(p):
		return
	var boss_center := global_position + Vector2(0.0, -52.0)
	var p_center := p.global_position + Vector2(0.0, 24.0)
	if p_center.distance_to(boss_center) <= STORM_RADIUS and p.has_method("take_damage"):
		_attack_hit_cooldown = 0.50
		p.call("take_damage", 1, boss_center, true)

func _spawn_afterimage(dt: float, col: Color) -> void:
	_afterimage_timer -= dt
	if _afterimage_timer > 0.0 or not is_instance_valid(_anim_sprite):
		return
	var sprite := _anim_sprite
	var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if frame == null:
		return
	_afterimage_timer = 0.045
	var extent := frame.get_size()
	var offset := sprite.offset - extent * 0.5 if sprite.centered else sprite.offset
	var mirror := Vector2(-1.0 if facing < 0.0 else 1.0, -1.0 if sprite.flip_v else 1.0)
	_afterimages.append({
		"pose": sprite.global_transform.scaled_local(mirror),
		"frame": frame,
		"rect": Rect2(offset, extent),
		"life": 0.18,
		"col": col
	})


func _spawn_parry_spark(pt: Vector2) -> void:
	var spark := _HornetParrySpark.new()
	spark.global_position = pt
	get_parent().add_child(spark)
	var tw := spark.create_tween()
	tw.tween_property(spark, "progress", 1.0, 0.24)
	tw.tween_callback(spark.queue_free)

func _play_sfx(sfx_name: String, vol: float) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", sfx_name, vol)

func _update_label() -> void:
	pass

func _update_visuals(dt: float) -> void:
	if _visuals != null:
		if _hit_flash_timer > 0.0:
			_visuals.modulate = Color(2.0, 1.8, 1.8, 1.0)
		elif state == State.STAGGER:
			_visuals.modulate = Color(0.75, 0.85, 1.0, 0.85)
		elif _is_phase2():
			_visuals.modulate = Color(1.15, 0.85, 0.92, 1.0)
		else:
			_visuals.modulate = Color.WHITE

		if state == State.STAGGER:
			_visuals.rotation_degrees = lerpf(_visuals.rotation_degrees, -14.0 * facing, dt * 14.0)
		elif state == State.GROUND_DASH_ACTIVE:
			_visuals.rotation_degrees = lerpf(_visuals.rotation_degrees, 10.0 * facing, dt * 20.0)
		else:
			_visuals.rotation_degrees = lerpf(_visuals.rotation_degrees, 0.0, dt * 14.0)

	if _anim_sprite != null:
		_anim_sprite.flip_h = facing < 0.0
		var target_anim := &"idle"
		var anim_speed := 1.0
		if health <= 0 or state == State.STAGGER:
			target_anim = &"hurt"
		elif state in [State.REPOSITION_RUN, State.GROUND_DASH_ACTIVE, State.GROUND_DASH_RECOVER]:
			target_anim = &"run"
			anim_speed = 1.65 if state == State.GROUND_DASH_ACTIVE else 1.0
		elif state in [State.AIR_DIVE_JUMP, State.AIR_DIVE_HOVER, State.AIR_DIVE_ACTIVE, State.EVADE_BACKSTEP, State.STORM_JUMP, State.BARB_JUMP]:
			target_anim = &"jump"
		elif state in [State.GROUND_DASH_WINDUP, State.THROW_WINDUP, State.THROW_OUT, State.THROW_PAUSE, State.THROW_RETURN, State.COUNTER_STANCE, State.STORM_WINDUP, State.STORM_ACTIVE, State.BARB_DEPLOY]:
			target_anim = &"attack"
		_anim_sprite.speed_scale = anim_speed
		if _anim_sprite.animation != target_anim:
			_anim_sprite.play(target_anim)

	if _pen_holder != null:
		_pen_holder.visible = not _pen_active
		var target_rot := 25.0 + sin(_anim_time * 4.5) * 4.0
		var target_pos := Vector2(20.0 * facing, -52.0)
		match state:
			State.GROUND_DASH_WINDUP:
				target_rot = 90.0 * facing
				target_pos = Vector2(-10.0 * facing, -42.0)
			State.GROUND_DASH_ACTIVE:
				target_rot = 90.0 * facing
				target_pos = Vector2(36.0 * facing, -44.0)
			State.AIR_DIVE_HOVER, State.AIR_DIVE_ACTIVE:
				target_rot = 135.0 * facing
				target_pos = Vector2(24.0 * facing, -34.0)
			State.THROW_WINDUP:
				target_rot = -75.0 * facing
				target_pos = Vector2(-16.0 * facing, -58.0)
			State.COUNTER_STANCE:
				target_rot = -15.0 * facing
				target_pos = Vector2(12.0 * facing, -54.0)
			State.STORM_WINDUP, State.STORM_ACTIVE:
				target_rot = _anim_time * 900.0
				target_pos = Vector2(0.0, -54.0)
		_pen_holder.rotation_degrees = target_rot if state in [State.STORM_WINDUP, State.STORM_ACTIVE] else lerpf(_pen_holder.rotation_degrees, target_rot, dt * 20.0)
		_pen_holder.position = _pen_holder.position.lerp(target_pos, dt * 20.0)

	if _fx_layer != null and ai_enabled and health > 0:
		_fx_layer.queue_redraw()


class _HornetFXLayer extends Node2D:
	const THRUST := Color("#76f5fc")
	const DIVE := Color("#fc879b")
	const GUARD := Color("#ffd190")
	@onready var _soft := PARTICLES.soft_texture()
	var boss: NeoHornetBoss

	func _draw() -> void:
		if not is_instance_valid(boss) or not boss.ai_enabled or boss.health <= 0:
			return
		var space := global_transform.affine_inverse()
		for img in boss._afterimages:
			var pose: Transform2D = img.pose
			var alpha := clampf(float(img.life) / 0.18, 0.0, 1.0)
			var tint: Color = img.col
			draw_set_transform_matrix(space * pose)
			draw_texture_rect(img.frame, img.rect, false, Color(tint, alpha * alpha * 0.49))
		draw_set_transform_matrix(Transform2D.IDENTITY)

		var center := Vector2(0.0, -52.0)
		_draw_phase_light(center)
		match boss.state:
			NeoHornetBoss.State.GROUND_DASH_WINDUP:
				_draw_dash_telegraph(center)
			NeoHornetBoss.State.GROUND_DASH_ACTIVE:
				_draw_speed_wake(Vector2(boss.facing, 0.0), center, THRUST)
			NeoHornetBoss.State.AIR_DIVE_HOVER:
				_draw_dive_telegraph(center)
			NeoHornetBoss.State.AIR_DIVE_ACTIVE:
				_draw_speed_wake(boss._move_dir, center, DIVE)
			NeoHornetBoss.State.AIR_DIVE_LAND:
				if boss._dive_landed:
					_draw_dive_contact()
			NeoHornetBoss.State.THROW_WINDUP:
				_draw_pen_charge()
			NeoHornetBoss.State.COUNTER_STANCE:
				_draw_counter(center)
			NeoHornetBoss.State.STORM_WINDUP, NeoHornetBoss.State.STORM_ACTIVE:
				_draw_storm(center)
		if boss._pen_active:
			_draw_flying_pen()


	func _spill(center: Vector2, size: Vector2, tint: Color, power: float) -> void:
		draw_texture_rect(_soft, Rect2(center - size * 0.5, size), false, Color(tint, power))


	func _draw_phase_light(center: Vector2) -> void:
		if boss._phase_flare <= 0.0:
			return
		var age := 1.0 - boss._phase_flare / PHASE_FLARE_TIME
		var power := smoothstep(0.0, 0.11, age) * (1.0 - smoothstep(0.20, 1.0, age))
		var floor_contact := to_local(Vector2(boss.global_position.x, boss.floor_y - 1.0))
		_spill(center, Vector2(172.0, 138.0), DIVE, power * 0.43)
		_spill(floor_contact, Vector2(200.0 + age * 273.0, 32.0), DIVE, power * 0.60)
		for side in [-1.0, 1.0]:
			var head := floor_contact + Vector2(side * (32.0 + age * 280.0), -1.0)
			draw_polyline_colors(PackedVector2Array([head - Vector2(side * 50.0, 0.0), head]),
				PackedColorArray([Color(DIVE, 0.0), Color(DIVE.lightened(0.48), power * 0.78)]), 1.8, true)


	func _draw_dash_telegraph(center: Vector2) -> void:
		var p2 := boss._is_phase2()
		var ratio := 1.0 - clampf(boss._state_timer / (0.28 if p2 else 0.38), 0.0, 1.0)
		var distance := (1040.0 if p2 else 920.0) * 0.32
		var limit := clampf(boss.global_position.x + boss.facing * distance, boss.arena_min_x + 24.0, boss.arena_max_x - 24.0)
		var tip := Vector2(limit - boss.global_position.x, center.y)
		var axis := Vector2(boss.facing, 0.0)
		var pulse := smoothstep(0.0, 0.94, ratio)
		_spill(center + axis * 23.0, Vector2(92.0, 48.0), THRUST, 0.16 + pulse * 0.54)
		if (tip - center).dot(axis) < 28.0:
			return
		draw_dashed_line(center + axis * 23.0, tip, Color(THRUST, 0.32 + pulse * 0.49), 1.8, 12.0)
		for i in range(3):
			var cursor := center.lerp(tip, fposmod(ratio * 1.50 + float(i) * 0.30, 1.0))
			var tail := cursor - axis * 12.0
			var chevron := PackedVector2Array([tail - Vector2(0, 6), cursor, tail + Vector2(0, 6)])
			draw_polyline(chevron, Color(THRUST.lightened(0.6), 0.36 + pulse * 0.47), 1.65, true)


	func _draw_dive_telegraph(center: Vector2) -> void:
		var axis := boss._move_dir
		var ratio := 1.0 - clampf(boss._state_timer / (0.24 if boss._is_phase2() else 0.34), 0.0, 1.0)
		var floor_point := to_local(Vector2(boss.global_position.x, boss.floor_y))
		var length := maxf(0.0, floor_point.y / maxf(0.38, axis.y))
		var landing_x := clampf(boss.global_position.x + axis.x * length, boss.arena_min_x, boss.arena_max_x)
		var end := to_local(Vector2(landing_x, boss.floor_y))
		_spill(end, Vector2(111.0, 27.0), DIVE, 0.20 + ratio * 0.58)
		draw_dashed_line(center, end + center, Color(DIVE, 0.33 + ratio * 0.44), 1.75, 11.0)
		draw_line(end + center, end - Vector2(0.0, 4.0), Color(DIVE, ratio * 0.27), 1.0, true)
		for side in [-1.0, 1.0]:
			var base := end + Vector2(side * 20.0, -3.0)
			draw_polyline(PackedVector2Array([base + Vector2(side * 9.0, -8.0), base, base - Vector2(side * 9.0, 0.0)]),
				Color(DIVE.lightened(0.53), 0.48 + ratio * 0.48), 1.9, true)


	func _draw_speed_wake(axis: Vector2, center: Vector2, tint: Color) -> void:
		var side := axis.orthogonal()
		_spill(center - axis * 39.0, Vector2(160.0, 53.0), tint, 0.55)
		for i in range(5):
			var phase := fposmod(boss._anim_time * (3.8 + i % 3 * 0.4) + float(i) * 0.17, 1.0)
			var head := center - axis * lerpf(34.0, 148.0, phase) + side * float(i - 2) * 9.0
			var tail := head - axis * (46.0 - phase * 23.0)
			draw_polyline_colors(PackedVector2Array([tail, head]),
				PackedColorArray([Color(tint, 0.0), Color(tint.lightened(0.55), sin(PI * phase) * 0.77)]), 1.85, true)


	func _draw_dive_contact() -> void:
		var duration := 0.18 if boss._is_phase2() else 0.25
		var age := 1.0 - clampf(boss._state_timer / duration, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.05, 1.0, age)
		var center := to_local(boss._dive_impact) - Vector2(0.0, 2.0)
		_spill(center, Vector2(124.0 + age * 156.0, 38.0), DIVE, fade * 0.74)
		VFX_ART.draw_muzzle_blast(self, center, Vector2.UP, 86.0 * (0.7 + age * 0.45), 110.0, DIVE.lightened(0.45), fade * 0.90)
		VFX_ART.draw_emp_ring(self, center, lerpf(18.0, 68.0, age), age * 2.5, DIVE.lightened(0.32), fade * 0.82)
		for side in [-1.0, 1.0]:
			VFX_ART.draw_motion_frame(self, center + Vector2(side * (36.0 + age * 64.0), -10.0), Vector2(side, 0.0), 88.0, 42.0, 0, mini(3, int(age * 4.0)), DIVE.lightened(0.35), fade * 0.76)


	func _draw_counter(center: Vector2) -> void:
		var pulse := sin(PI * clampf(boss._state_timer / 0.55, 0.0, 1.0))
		var face := Vector2(boss.facing, 0.0)
		var hand := center + face * 29.0
		_spill(hand, Vector2(76.0, 108.0), GUARD, 0.28 + pulse * 0.36)
		VFX_ART.draw_emp_ring(self, hand, 30.0 + pulse * 8.0, boss._anim_time * 3.0, GUARD.lightened(0.35), 0.52 + pulse * 0.42)
		VFX_ART.draw_parry_star(self, hand + face * 8.0, 48.0 + pulse * 14.0, 0.0, GUARD.lightened(0.55), 0.48 + pulse * 0.46)


	func _draw_pen_charge() -> void:
		var progress := 1.0 - clampf(boss._state_timer / (0.34 if boss._is_phase2() else 0.42), 0.0, 1.0)
		var axis := Vector2(boss.facing, 0.0)
		var launch := Vector2(boss.facing * 24.0, -52.0)
		var art := to_local(boss._pen_holder.to_global(Vector2(0.0, -32.0))) if is_instance_valid(boss._pen_holder) else launch
		var power := smoothstep(0.05, 0.85, progress)
		_spill(art, Vector2(68.0, 62.0), THRUST, power * 0.76)
		var tip := launch + axis * lerpf(42.0, 172.0, progress)
		VFX_ART.draw_energy_beam(self, launch, tip, 9.0, THRUST.lightened(0.45), power * 0.72)
		VFX_ART.draw_parry_star(self, art, lerpf(24.0, 56.0, progress), progress * 1.8, THRUST.lightened(0.55), power * 0.88)


	func _draw_flying_pen() -> void:
		var hand := to_local(boss.global_position + Vector2(boss.facing * 24.0, -52.0))
		var pen := to_local(boss._pen_pos)
		var recalling := boss.state == NeoHornetBoss.State.THROW_RETURN
		var parked := boss.state == NeoHornetBoss.State.THROW_PAUSE
		var origin := to_local(boss._pen_start)
		var turnaround := to_local(boss._pen_target)
		var axis := turnaround.direction_to(hand) if recalling else origin.direction_to(turnaround)
		if axis.is_zero_approx():
			axis = Vector2(-boss.facing if recalling else boss.facing, 0.0)
		var tint := Color("#ff9d76") if recalling else Color("#74f4ff")
		var core := tint.lightened(0.65)

		# Silk-energy tether ribbon between Neo's hand and flying S-Pen
		VFX_ART.draw_energy_beam(self, hand, pen, 5.5, tint, 0.36)
		if parked:
			VFX_ART.draw_emp_ring(self, pen, 24.0, boss._anim_time * 6.0, tint, 0.85)
			VFX_ART.draw_parry_star(self, pen, 52.0, boss._anim_time * 4.0, core, 0.88)
			_draw_pen_sprite(pen, tint)
			return

		var runup := pen.distance_to(turnaround if recalling else origin)
		var wake := minf(runup, 78.0 if recalling else 96.0)
		var tip := pen + axis * (22.0 if recalling else 34.0)
		VFX_ART.draw_approved_cell(self, tip, axis, wake + 36.0, 42.0, 4 if recalling else 5, tint.lightened(0.25), 0.88)
		VFX_ART.draw_energy_beam(self, pen - axis * wake, tip, 14.0, core, 0.82)
		_draw_pen_sprite(pen, tint)


	func _draw_pen_sprite(pen: Vector2, tint: Color) -> void:
		var extent := TEX_SPEN.get_size() * (49.0 / TEX_SPEN.get_height())
		draw_set_transform(pen, boss._pen_rot)
		draw_texture_rect(TEX_SPEN, Rect2(-extent * 0.5, extent), false, tint.lightened(0.71))
		draw_set_transform(Vector2.ZERO)


	func _draw_storm(center: Vector2) -> void:
		var radius := NeoHornetBoss.STORM_RADIUS
		if boss.state == NeoHornetBoss.State.STORM_WINDUP:
			var duration := 0.38 if boss._is_phase2() else 0.48
			var charge := clampf(1.0 - boss._state_timer / duration, 0.0, 1.0)
			var warning := Color("#ffbb85")
			_spill(center, Vector2(148.0, 120.0), warning, charge * 0.48)
			VFX_ART.draw_emp_ring(self, center, radius * lerpf(1.04, 0.92, charge), -charge * 2.4, warning, 0.45 + charge * 0.45)
			VFX_ART.draw_parry_star(self, center, lerpf(38.0, 86.0, charge), charge * 2.2, warning.lightened(0.45), charge * 0.85)
			return

		var hot := Color("#ff638f")
		var age := 0.56 - boss._state_timer
		var rise := 1.0 - smoothstep(0.0, 0.14, age)
		var frame := int(age * 28.0)
		_spill(center, Vector2(240.0, 210.0), hot, 0.28 + rise * 0.38)
		# Multi-layered spinning painted shock rings & lightning arcs (replaces raw draw_circle/draw_arc)
		VFX_ART.draw_emp_ring(self, center, radius * 0.98, age * 9.5, hot, 0.88)
		VFX_ART.draw_emp_ring(self, center, radius * 0.74, -age * 12.0, Color("#fff1f6"), 0.72 + rise * 0.24)
		for i in range(4):
			var ang := age * 11.0 + float(i) * PI * 0.5
			var p1 := center + Vector2.from_angle(ang) * (radius * 0.88)
			var p2 := center + Vector2.from_angle(ang + 1.15) * (radius * 0.88)
			VFX_ART.draw_lightning_arc(self, p1, p2, 30.0, Color("#ffd6e6"), 0.76, frame * 2 + i * 7, true)


class _HornetParrySpark extends Node2D:
	var progress: float = 0.0:
		set(v):
			progress = v
			queue_redraw()
	func _draw() -> void:
		var fade := 1.0 - smoothstep(0.06, 1.0, progress)
		VFX_ART.draw_parry_star(self, Vector2.ZERO, lerpf(42.0, 96.0, progress), 0.18, Color("#fff2cb"), fade * 0.95)
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, lerpf(12.0, 38.0, progress), progress * 2.6, Color("#ffbf76"), fade * 0.78)


class _HornetBarbTrap extends Area2D:
	@onready var _soft := PARTICLES.soft_texture()
	var _life: float = 11.0
	var _hit_cd: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		monitoring = true
		monitorable = false

		var col := CollisionShape2D.new()
		var s := CircleShape2D.new()
		s.radius = 20.0
		col.shape = s
		add_child(col)

		# Destructible Hurtbox so Sam can slash/pogo the barb traps away just like Hollow Knight!
		var hb := Area2D.new()
		hb.collision_layer = 4
		hb.collision_mask = 0
		hb.monitoring = false
		hb.set_script(HURTBOX_SCRIPT)
		hb.set("receiver", self)
		hb.set("pogo_enabled", true)
		var hcol := CollisionShape2D.new()
		var hs := CircleShape2D.new()
		hs.radius = 24.0
		hcol.shape = hs
		hb.add_child(hcol)
		add_child(hb)

	func receive_hit(damage: int, _dir: Vector2, _pt: Vector2) -> bool:
		if damage <= 0:
			return false
		VFX_ART.spawn_spark_burst(get_parent(), global_position, Vector2.UP, 8, Color("#ff9cb0"), 0.75)
		queue_free()
		return true

	func _physics_process(dt: float) -> void:
		_t += dt
		_life -= dt
		_hit_cd = maxf(0.0, _hit_cd - dt)
		if _life <= 0.0:
			queue_free()
			return
		if _hit_cd <= 0.0:
			for b in get_overlapping_bodies():
				if b.is_in_group("player") and b.has_method("take_damage"):
					_hit_cd = 0.6
					b.call("take_damage", 1, global_position, true)
					break
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.78 + 0.22 * sin(_t * 6.0)
		var tint := Color("#ff879d")
		var fade := smoothstep(0.0, 0.40, _life)
		var size := Vector2(58.0, 54.0)
		draw_texture_rect(_soft, Rect2(-size * 0.5, size), false, Color(tint, pulse * fade * 0.62))
		VFX_ART.draw_parry_star(self, Vector2.ZERO, 44.0 * pulse, _t * 1.45, Color("#ffdbe3"), fade * 0.92)
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, 18.0 * pulse, -_t * 2.1, tint, fade * 0.68)

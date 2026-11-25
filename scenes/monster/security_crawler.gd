extends CharacterBody2D

enum State { PATROL, WINDUP, DASH, RECOVER }

const CONTACT_COOLDOWN := 0.65
const TARGET_HEIGHT_TOLERANCE := 38.0
const RECOVERY_DURATION := 0.7

@export_range(1.0, 1000.0, 1.0, "or_greater", "suffix:px") var patrol_distance := 96.0
@export_range(1.0, 300.0, 1.0, "or_greater", "suffix:px/s") var patrol_speed := 52.0
@export_range(1.0, 500.0, 1.0, "or_greater", "suffix:px") var detection_range := 150.0
@export_range(1.0, 300.0, 1.0, "or_greater", "suffix:px") var dash_distance := 112.0
@export_range(1.0, 600.0, 1.0, "or_greater", "suffix:px/s") var dash_speed := 330.0
@export_range(0.05, 2.0, 0.01, "suffix:s") var windup_duration := 0.32
@export_range(1, 10, 1, "or_greater") var contact_damage := 1

var health := 2

@onready var walking_sprite: AnimatedSprite2D = $WalkingSprite
@onready var ground_ahead: RayCast2D = $GroundAhead
@onready var ground_probe_offset := ground_ahead.position.x
@onready var dash_trail: Line2D = $DashTrail
@onready var contact_area: Area2D = $ContactArea

var _state := State.PATROL
var _spawn_x: float
var _patrol_direction := -1.0
var _dash_direction := -1.0
var _dash_start_x: float
var _state_time_left := 0.0
var _contact_cooldown_left := 0.0
var _player: CharacterBody2D


func _ready() -> void:
	preload("res://scenes/vfx/combat_actor_vfx.gd").attach(self, "security_crawler")
	var motion_audio := preload("res://systems/audio/actor_motion_audio.gd").new()
	motion_audio.monster = true
	add_child(motion_audio)
	_spawn_x = global_position.x


func _physics_process(delta: float) -> void:
	velocity += get_gravity() * delta
	velocity.x = 0.0
	match _state:
		State.PATROL:
			if is_on_floor() and not _try_begin_windup():
				_patrol(delta)
		State.WINDUP:
			_state_time_left -= delta
			if _state_time_left <= 0.0:
				walking_sprite.self_modulate = Color.WHITE
				_dash_start_x = global_position.x
				_state = State.DASH
		State.DASH:
			var distance_left := dash_distance - absf(global_position.x - _dash_start_x)
			var step := minf(dash_speed * delta, distance_left)
			if step > 0.01 and is_on_floor() and _has_ground(_dash_direction, step):
				velocity.x = _dash_direction * step / delta
			else:
				_end_dash()
		State.RECOVER:
			_state_time_left -= delta
			if _state_time_left <= 0.0:
				_state = State.PATROL

	move_and_slide()
	if _state == State.DASH and (is_on_wall() or not is_on_floor()):
		_end_dash()
	_update_visuals()
	_apply_contact_damage(delta)


func _patrol(delta: float) -> void:
	var distance_left := patrol_distance - _patrol_direction * (global_position.x - _spawn_x)
	var step := minf(patrol_speed * delta, distance_left)
	var wall_ahead := is_on_wall() and get_wall_normal().x * _patrol_direction < 0.0
	if wall_ahead or step <= 0.01 or not _has_ground(_patrol_direction, step):
		_patrol_direction = -_patrol_direction
		distance_left = patrol_distance - _patrol_direction * (global_position.x - _spawn_x)
		step = minf(patrol_speed * delta, distance_left)
		if step <= 0.01 or not _has_ground(_patrol_direction, step):
			return
	velocity.x = _patrol_direction * step / delta


func _try_begin_windup() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody2D
	if not is_instance_valid(_player) or _player.get("is_dead") == true:
		return false

	var origin := contact_area.global_position
	var player_hurtbox := _player.get_node_or_null("HurtboxArea") as Node2D
	var aim := player_hurtbox.global_position if player_hurtbox != null else _player.global_position
	var offset := aim - origin
	if absf(offset.y) > TARGET_HEIGHT_TOLERANCE or offset.length_squared() > detection_range * detection_range:
		return false
	var direction := signf(offset.x)
	if direction == 0.0 or not _has_ground(direction, 0.0):
		return false
	var sight := PhysicsRayQueryParameters2D.create(origin, aim, collision_mask)
	if not get_world_2d().direct_space_state.intersect_ray(sight).is_empty():
		return false

	_dash_direction = direction
	walking_sprite.flip_h = direction > 0.0
	walking_sprite.self_modulate = Color(1.55, 0.87, 0.5)
	_state_time_left = windup_duration
	_state = State.WINDUP
	return true


func _has_ground(direction: float, step: float) -> bool:
	ground_ahead.position.x = direction * (ground_probe_offset + step)
	ground_ahead.force_raycast_update()
	return ground_ahead.is_colliding()


func _end_dash() -> void:
	_state_time_left = RECOVERY_DURATION
	_state = State.RECOVER


func _update_visuals() -> void:
	var moved_x := get_position_delta().x
	var dashing := _state == State.DASH
	if is_on_floor() and absf(moved_x) > 0.01:
		walking_sprite.flip_h = moved_x > 0.0
		walking_sprite.play(&"walk", 2.0 if dashing else 1.0)
	else:
		walking_sprite.play(&"idle")

	dash_trail.visible = dashing and absf(moved_x) > 0.01
	if dash_trail.visible:
		var trail_length := minf(absf(global_position.x - _dash_start_x), 38.0)
		dash_trail.points = PackedVector2Array([Vector2(-_dash_direction * trail_length, 0.0), Vector2.ZERO])


func _apply_contact_damage(delta: float) -> void:
	_contact_cooldown_left = maxf(0.0, _contact_cooldown_left - delta)
	if _contact_cooldown_left > 0.0:
		return

	for body in contact_area.get_overlapping_bodies():
		if body.is_in_group(&"player") and body.has_method(&"take_damage"):
			_contact_cooldown_left = CONTACT_COOLDOWN
			body.take_damage(contact_damage, global_position)
			return


func receive_hit(damage: int, _direction: Vector2, _point: Vector2) -> bool:
	if damage <= 0 or health <= 0:
		return false

	health -= 1
	get_node("CombatVFX").accepted_hit(_direction, _point, health == 0)
	if health == 0:
		get_node("/root/GameManager").play_sfx("monster_death",0.025,global_position)
		set_physics_process(false)
		queue_free()
	return true

extends CharacterBody2D

const CONTACT_COOLDOWN := 0.65

@export_range(1.0, 300.0, 1.0, "or_greater", "suffix:px/s") var patrol_speed := 62.0
@export_range(1.0, 400.0, 1.0, "or_greater", "suffix:px/s") var chase_speed := 145.0
@export_range(1.0, 800.0, 1.0, "or_greater", "suffix:px") var aggro_range := 400.0
@export_range(1.0, 1000.0, 1.0, "or_greater", "suffix:px") var patrol_distance := 192.0
@export var starts_facing_left := false
@export_range(1, 10, 1, "or_greater") var contact_damage := 1
@export_range(0.1, 5.0, 0.1, "suffix:s") var obstacle_pause := 0.45
@export_range(0.0, 600.0, 5.0, "suffix:px/s") var knockback_speed := 240.0
@export_range(0.0, 300.0, 5.0, "suffix:px/s") var knockback_lift := 85.0
@export_range(0.05, 0.6, 0.01, "suffix:s") var knockback_duration := 0.18

@onready var walking_sprite: AnimatedSprite2D = $WalkingSprite
@onready var ground_ahead: RayCast2D = $GroundAhead
@onready var ground_probe_offset := ground_ahead.position.x
@onready var contact_area: Area2D = $ContactArea

var _spawn_x: float
var _direction := 1.0
var _contact_cooldown_left := 0.0
var _hits_remaining := 3
var _pause_left := 0.0
var _knockback_left := 0.0
var _knockback_vel_x := 0.0
var _player: CharacterBody2D
var _player_hurtbox: Node2D
var _sight_query := PhysicsRayQueryParameters2D.new()
var _los_timer := 0.0
var _los_clear := false


func _ready() -> void:
	add_to_group(&"enemies")
	_spawn_x = global_position.x
	if starts_facing_left:
		_direction = -1.0
	walking_sprite.flip_h = _direction > 0.0
	_sight_query.collision_mask = collision_mask
	_los_timer = randf_range(0.0, 0.08)


func _physics_process(delta: float) -> void:
	_los_timer = maxf(0.0, _los_timer - delta)
	velocity += get_gravity() * delta
	if _knockback_left > 0.0:
		_knockback_left = maxf(0.0, _knockback_left - delta)
		velocity.x = _knockback_vel_x
		_knockback_vel_x = move_toward(_knockback_vel_x, 0.0, knockback_speed * 5.2 * delta)
		move_and_slide()
		_spawn_x = global_position.x
		walking_sprite.pause()
		_apply_contact_damage(delta)
		return
	velocity.x = 0.0
	if is_on_floor():
		_update_patrol_velocity(delta)

	move_and_slide()
	if is_on_floor() and absf(get_position_delta().x) > 0.01:
		if walking_sprite.animation != &"walk" or not walking_sprite.is_playing():
			walking_sprite.play(&"walk")
	else:
		walking_sprite.pause()

	walking_sprite.flip_h = _direction > 0.0
	_apply_contact_damage(delta)


func receive_hit(damage: int, hit_dir: Vector2, point: Vector2) -> bool:
	if damage <= 0 or _hits_remaining == 0:
		return false

	_hits_remaining -= 1
	if _hits_remaining == 0:
		set_physics_process(false)
		queue_free()
		return true

	var kb_dir := signf(hit_dir.x)
	if kb_dir == 0.0:
		kb_dir = signf(global_position.x - point.x)
	if kb_dir == 0.0:
		kb_dir = -_direction
	var mult := 1.35 if damage >= 5 else (1.15 if damage >= 3 else 1.0)
	_knockback_vel_x = kb_dir * knockback_speed * mult
	_knockback_left = knockback_duration
	velocity.y = minf(velocity.y, -knockback_lift * mult)
	_pause_left = 0.0
	return true


func _apply_contact_damage(delta: float) -> void:
	_contact_cooldown_left = maxf(0.0, _contact_cooldown_left - delta)
	if _contact_cooldown_left > 0.0:
		return

	for body in contact_area.get_overlapping_bodies():
		if body.is_in_group(&"player") and body.has_method(&"take_damage"):
			_contact_cooldown_left = CONTACT_COOLDOWN
			body.take_damage(contact_damage, global_position)
			return


func _update_patrol_velocity(delta: float) -> void:
	if _try_chase_player(delta):
		return
	if _pause_left > 0.0:
		_pause_left = maxf(0.0, _pause_left - delta)
		return
	var distance_left := patrol_distance - _direction * (global_position.x - _spawn_x)
	var wall_ahead := is_on_wall() and get_wall_normal().x * _direction < 0.0
	if wall_ahead or distance_left <= 0.01 or not _has_ground():
		_direction = -_direction
		_pause_left = obstacle_pause
		return
	velocity.x = _direction * minf(patrol_speed, maxf(distance_left, 0.0) / delta)


func _try_chase_player(delta: float) -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody2D
		_player_hurtbox = _player.get_node_or_null("HurtboxArea") as Node2D if is_instance_valid(_player) else null
	if not is_instance_valid(_player) or _player.get("is_dead") == true:
		return false
	var origin := contact_area.global_position
	var aim := _player_hurtbox.global_position if is_instance_valid(_player_hurtbox) else _player.global_position
	var offset := aim - origin
	if absf(offset.y) > 130.0 or offset.length_squared() > aggro_range * aggro_range:
		_los_clear = false
		return false
	if _los_timer <= 0.0:
		_los_timer = 0.08
		_sight_query.from = origin
		_sight_query.to = aim
		_los_clear = get_world_2d().direct_space_state.intersect_ray(_sight_query).is_empty()
	if not _los_clear:
		return false
	_pause_left = 0.0
	if absf(offset.x) < 8.0:
		return true
	_direction = signf(offset.x)
	var wall_ahead := is_on_wall() and get_wall_normal().x * _direction < 0.0
	if wall_ahead or not _has_ground():
		return true
	velocity.x = _direction * minf(chase_speed, absf(offset.x) / delta)
	_spawn_x = global_position.x
	return true


func _has_ground() -> bool:
	ground_ahead.position.x = ground_probe_offset * _direction
	ground_ahead.force_raycast_update()
	return ground_ahead.is_colliding()

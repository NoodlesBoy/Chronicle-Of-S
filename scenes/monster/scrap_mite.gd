extends CharacterBody2D

const CONTACT_COOLDOWN := 0.65

@export_range(1.0, 300.0, 1.0, "or_greater", "suffix:px/s") var patrol_speed := 48.0
@export_range(1.0, 1000.0, 1.0, "or_greater", "suffix:px") var patrol_distance := 192.0
@export var starts_facing_left := false
@export_range(1, 10, 1, "or_greater") var contact_damage := 1
@export_range(1, 500, 1, "or_greater") var max_health := 9

@onready var walking_sprite: AnimatedSprite2D = $WalkingSprite
@onready var ground_ahead: RayCast2D = $GroundAhead
@onready var ground_probe_offset := ground_ahead.position.x
@onready var contact_area: Area2D = $ContactArea

var _spawn_x: float
var _direction := 1.0
var _contact_cooldown_left := 0.0
var _hits_remaining := 9


func _ready() -> void:
	preload("res://scenes/vfx/combat_actor_vfx.gd").attach(self, "scrap_mite")
	_hits_remaining = max_health
	_spawn_x = global_position.x
	if starts_facing_left:
		_direction = -1.0
	walking_sprite.flip_h = _direction < 0.0


func _physics_process(delta: float) -> void:
	velocity += get_gravity() * delta
	velocity.x = 0.0
	if is_on_floor():
		_update_patrol_velocity(delta)

	move_and_slide()
	if is_on_floor() and absf(get_position_delta().x) > 0.01:
		walking_sprite.flip_h = _direction < 0.0
		walking_sprite.play(&"walk")
	else:
		walking_sprite.pause()

	_apply_contact_damage(delta)


func receive_hit(damage: int, _direction: Vector2, _point: Vector2) -> bool:
	if damage <= 0 or _hits_remaining <= 0:
		return false

	_hits_remaining = maxi(0, _hits_remaining - damage)
	get_node("CombatVFX").accepted_hit(_direction, _point, _hits_remaining == 0)
	if _hits_remaining == 0:
		get_node("/root/GameManager").play_sfx("monster_small_death",0.025,global_position)
		set_physics_process(false)
		queue_free()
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
	var distance_left := patrol_distance - _direction * (global_position.x - _spawn_x)
	if is_on_wall() or distance_left <= 0.01 or not _has_ground():
		_direction = -_direction
		distance_left = patrol_distance - _direction * (global_position.x - _spawn_x)
		if not _has_ground():
			return
	velocity.x = _direction * minf(patrol_speed, maxf(distance_left, 0.0) / delta)


func _has_ground() -> bool:
	ground_ahead.position.x = ground_probe_offset * _direction
	ground_ahead.force_raycast_update()
	return ground_ahead.is_colliding()

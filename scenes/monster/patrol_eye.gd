extends CharacterBody2D

enum State { PATROL, WINDUP, DASH, RETURN }

const CONTACT_COOLDOWN := 0.65
const ARRIVAL_DISTANCE := 0.05

@export_range(1.0, 1000.0, 1.0, "or_greater", "suffix:px") var patrol_distance := 120.0
@export_range(1.0, 300.0, 1.0, "or_greater", "suffix:px/s") var patrol_speed := 62.0
@export_range(1.0, 500.0, 1.0, "or_greater", "suffix:px") var detection_range := 155.0
@export_range(1.0, 300.0, 1.0, "or_greater", "suffix:px") var dash_distance := 112.0
@export_range(1.0, 600.0, 1.0, "or_greater", "suffix:px/s") var dash_speed := 345.0
@export_range(0.05, 2.0, 0.01, "suffix:s") var windup_duration := 0.28
@export_range(0.1, 5.0, 0.05, "or_greater", "suffix:s") var attack_cooldown := 1.25
@export_range(1, 10, 1, "or_greater") var contact_damage := 1

@onready var flying_sprite: AnimatedSprite2D = $FlyingSprite
@onready var dash_trail: Line2D = $DashTrail
@onready var contact_area: Area2D = $ContactArea

var _state := State.PATROL
var _origin: Vector2
var _patrol_direction := -1.0
var _launch_point: Vector2
var _dash_target: Vector2
var _windup_left := 0.0
var _attack_cooldown_left := 0.0
var _contact_cooldown_left := 0.0
var _hits_remaining := 2
var _player: CharacterBody2D


func _ready() -> void:
	preload("res://scenes/vfx/combat_actor_vfx.gd").attach(self, "patrol_eye")
	_origin = global_position


func _physics_process(delta: float) -> void:
	match _state:
		State.PATROL:
			_patrol(delta)
		State.WINDUP:
			_windup_left -= delta
			if _windup_left <= 0.0:
				flying_sprite.self_modulate = Color.WHITE
				_state = State.DASH
		State.DASH:
			if _move_toward(_dash_target, dash_speed * delta):
				dash_trail.hide()
				_state = State.RETURN
			else:
				var trail_end := to_local(_launch_point).limit_length(36.0)
				dash_trail.points = PackedVector2Array([trail_end, Vector2.ZERO])
				dash_trail.show()
		State.RETURN:
			if _move_toward(_launch_point, patrol_speed * 1.5 * delta):
				_attack_cooldown_left = attack_cooldown
				_state = State.PATROL

	_apply_contact_damage(delta)


func _patrol(delta: float) -> void:
	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)
	if _attack_cooldown_left == 0.0 and _try_begin_windup():
		return

	var endpoint := _origin + Vector2(patrol_distance * _patrol_direction, 0.0)
	if _move_toward(endpoint, patrol_speed * delta):
		_patrol_direction = -_patrol_direction


func _try_begin_windup() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody2D
	if not is_instance_valid(_player) or _player.get("is_dead") == true:
		return false

	var player_hurtbox := _player.get_node_or_null("HurtboxArea") as Node2D
	var aim := player_hurtbox.global_position if player_hurtbox != null else _player.global_position
	var offset := aim - global_position
	if offset.length_squared() > detection_range * detection_range or offset.is_zero_approx():
		return false
	var sight := PhysicsRayQueryParameters2D.create(global_position, aim, collision_mask)
	if not get_world_2d().direct_space_state.intersect_ray(sight).is_empty():
		return false

	_launch_point = global_position
	_dash_target = _launch_point + offset.limit_length(dash_distance)
	_face(offset.x)
	flying_sprite.self_modulate = Color(1.45, 0.62, 1.35)
	_windup_left = windup_duration
	_state = State.WINDUP
	return true


func _move_toward(target: Vector2, max_step: float) -> bool:
	var offset := target - global_position
	_face(offset.x)
	if move_and_collide(offset.limit_length(max_step)) != null:
		return true
	return global_position.distance_squared_to(target) <= ARRIVAL_DISTANCE * ARRIVAL_DISTANCE


func _face(horizontal: float) -> void:
	if not is_zero_approx(horizontal):
		flying_sprite.flip_h = horizontal > 0.0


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
	if damage <= 0 or _hits_remaining == 0:
		return false

	_hits_remaining -= 1
	get_node("CombatVFX").accepted_hit(_direction, _point, _hits_remaining == 0)
	if _hits_remaining == 0:
		get_node("/root/GameManager").play_sfx("monster_small_death",0.025,global_position)
		set_physics_process(false)
		queue_free()
	return true

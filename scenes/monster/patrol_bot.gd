extends CharacterBody2D

const CONTACT_COOLDOWN := 0.65
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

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
var _bot_fx: Node2D
var _fx_clock := 0.0
var _alert_flash := 0.0
var _was_alert := false


func _ready() -> void:
	add_to_group(&"enemies")
	_spawn_x = global_position.x
	if starts_facing_left:
		_direction = -1.0
	walking_sprite.flip_h = _direction > 0.0
	_sight_query.collision_mask = collision_mask
	_los_timer = randf_range(0.0, 0.08)
	_bot_fx = Node2D.new()
	_bot_fx.name = "PatrolBotVFX"
	_bot_fx.z_index = 2
	_bot_fx.material = VFX_ART.additive_material()
	_bot_fx.draw.connect(_draw_bot_fx)
	add_child(_bot_fx)


func _physics_process(delta: float) -> void:
	_fx_clock += delta
	_alert_flash = maxf(0.0, _alert_flash - delta * 3.2)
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
		if is_instance_valid(_bot_fx):
			_bot_fx.queue_redraw()
		return
	velocity.x = 0.0
	if is_on_floor():
		_update_patrol_velocity(delta)
	if _los_clear and not _was_alert:
		_alert_flash = 1.0
	_was_alert = _los_clear

	move_and_slide()
	if is_on_floor() and absf(get_position_delta().x) > 0.01:
		if walking_sprite.animation != &"walk" or not walking_sprite.is_playing():
			walking_sprite.play(&"walk")
	else:
		walking_sprite.pause()

	walking_sprite.flip_h = _direction > 0.0
	_apply_contact_damage(delta)
	if is_instance_valid(_bot_fx):
		_bot_fx.queue_redraw()


func receive_hit(damage: int, hit_dir: Vector2, point: Vector2) -> bool:
	if damage <= 0 or _hits_remaining == 0:
		return false

	_hits_remaining -= 1
	if get_parent() != null:
		var hit_pos := point if point != Vector2.ZERO else global_position + Vector2(0.0, -16.0)
		var bdir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector2.UP
		if _hits_remaining == 0:
			VFX_ART.spawn_spark_burst(get_parent(), global_position + Vector2(0.0, -16.0), Vector2.UP, 16, Color(1.0, 0.62, 0.24, 1.0), 1.2)
			VFX_ART.spawn_spark_burst(get_parent(), global_position + Vector2(0.0, -16.0), bdir, 10, Color(0.38, 0.92, 1.0, 1.0), 0.95)
		else:
			VFX_ART.spawn_spark_burst(get_parent(), hit_pos, bdir, 8, Color(1.0, 0.72, 0.28, 1.0), 0.85)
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


func _draw_bot_fx() -> void:
	if not is_instance_valid(_bot_fx):
		return
	var eye := Vector2(_direction * 14.0, -22.0)
	var pulse := 0.72 + 0.28 * sin(_fx_clock * (12.0 if _los_clear else 4.2))
	var scan_col := Color(1.0, 0.24, 0.28, 1.0) if _los_clear else Color(1.0, 0.76, 0.28, 1.0)
	var scan_len := 92.0 if _los_clear else 54.0
	var scan_tip := eye + Vector2(_direction * scan_len, 10.0)
	VFX_ART.draw_energy_beam(_bot_fx, eye, scan_tip, 24.0 if _los_clear else 14.0, scan_col, (0.72 if _los_clear else 0.30) * pulse)
	VFX_ART.draw_soft_light(_bot_fx, eye, Vector2(44.0, 44.0), scan_col, (0.45 if _los_clear else 0.20) * pulse)
	VFX_ART.draw_optical_flare(_bot_fx, eye, Vector2(42.0 if _los_clear else 24.0, 12.0), 0.0, scan_col, (0.95 if _los_clear else 0.58) * pulse)
	if _alert_flash > 0.01:
		VFX_ART.draw_parry_star(_bot_fx, eye + Vector2(0.0, -14.0), lerpf(20.0, 44.0, 1.0 - _alert_flash), _fx_clock * 4.0, Color(1.0, 0.36, 0.30, 1.0), _alert_flash * 0.96)
	if _knockback_left > 0.0:
		var arc_f := int(_fx_clock * 28.0)
		VFX_ART.draw_lightning_arc(_bot_fx, Vector2(-18.0, -28.0), Vector2(18.0, -6.0), 24.0, Color(1.0, 0.80, 0.32, 1.0), 0.92, arc_f, false)
		VFX_ART.draw_lightning_arc(_bot_fx, Vector2(-14.0, -8.0), Vector2(16.0, -26.0), 18.0, Color(0.45, 0.95, 1.0, 1.0), 0.78, arc_f + 9, true)
		VFX_ART.draw_soft_light(_bot_fx, Vector2(0.0, -18.0), Vector2(72.0, 56.0), Color(1.0, 0.68, 0.25, 1.0), 0.54)
		VFX_ART.draw_optical_flare(_bot_fx, Vector2(0.0, -18.0), Vector2(56.0, 16.0), 0.2, Color(1.0, 0.86, 0.42, 1.0), 0.82)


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

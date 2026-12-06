extends Node2D

const WingShot = preload("res://scenes/monster/phantom_moth_shot.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export var patrol_extent := Vector2(125.0, 28.0)
@export_range(1.0, 1000.0, 1.0, "or_greater", "suffix:px") var detection_range := 480.0
@export_range(1.0, 1000.0, 1.0, "or_greater", "suffix:px") var aggro_range := 560.0
@export_range(1.0, 400.0, 1.0, "or_greater", "suffix:px/s") var chase_speed := 145.0
@export_range(0.5, 10.0, 0.1, "suffix:s") var attack_interval := 2.2
const CONTACT_COOLDOWN := 0.65
@export_range(1, 10, 1, "or_greater") var projectile_damage := 1
@export_range(1, 10, 1, "or_greater") var contact_damage := 1
@export_range(0.0, 600.0, 5.0, "suffix:px/s") var knockback_speed := 300.0
@export_range(0.05, 0.6, 0.01, "suffix:s") var knockback_duration := 0.20

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var contact_area: Area2D = $ContactArea
@onready var illusions: Array[AnimatedSprite2D] = [$IllusionLeft, $IllusionRight]

var health := 1
var _contact_cooldown_left := 0.0
var _origin: Vector2
var _clock := 0.0
var _cooldown := 0.0
var _cast_left := 0.0
var _illusion_left := 0.0
var _knockback_left := 0.0
var _knockback_vel := Vector2.ZERO
var _player: CharacterBody2D
var _player_hurtbox: Node2D
var _ray_query := PhysicsRayQueryParameters2D.new()
var _los_timer := 0.0
var _los_clear := false
var _moth_fx: Node2D
var _split_flash := 0.0


func _ready() -> void:
	add_to_group(&"enemies")
	_origin = global_position
	_ray_query.collision_mask = 1
	_los_timer = randf_range(0.0, 0.08)
	_moth_fx = Node2D.new()
	_moth_fx.name = "PhantomMothVFX"
	_moth_fx.z_index = 2
	_moth_fx.material = VFX_ART.additive_material()
	_moth_fx.draw.connect(_draw_moth_fx)
	add_child(_moth_fx)


func _ray_clear(from: Vector2, to: Vector2) -> bool:
	_ray_query.from = from
	_ray_query.to = to
	return get_world_2d().direct_space_state.intersect_ray(_ray_query).is_empty()


func _ensure_player() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody2D
		_player_hurtbox = _player.get_node_or_null("HurtboxArea") as Node2D if is_instance_valid(_player) else null
	return is_instance_valid(_player) and _player.get("is_dead") != true


func _physics_process(delta: float) -> void:
	_clock += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	_illusion_left = maxf(0.0, _illusion_left - delta)
	_split_flash = maxf(0.0, _split_flash - delta * 2.8)
	_los_timer = maxf(0.0, _los_timer - delta)
	_apply_contact_damage(delta)
	if is_instance_valid(_moth_fx) and (_split_flash > 0.0 or _cast_left > 0.0 or _illusion_left > 0.0):
		_moth_fx.queue_redraw()
	if _knockback_left > 0.0:
		_knockback_left = maxf(0.0, _knockback_left - delta)
		var step := _knockback_vel * delta
		if step.length_squared() > 0.0001:
			var next_pos := global_position + step
			if _ray_clear(global_position, next_pos + step.normalized() * 18.0):
				global_position = next_pos
			else:
				_knockback_vel = Vector2.ZERO
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, knockback_speed * 5.0 * delta)
		var show_illusions := _illusion_left > 0.0
		for illusion in illusions:
			if illusion.visible != show_illusions:
				illusion.visible = show_illusions
		return
	if _cast_left > 0.0:
		_cast_left = maxf(0.0, _cast_left - delta)
		if _cast_left == 0.0:
			_fire_volley()
			sprite.play(&"fly")
			for illusion in illusions:
				illusion.play(&"fly")
	else:
		_patrol(delta)
		if _cooldown == 0.0 and _can_see_player():
			_begin_cast()
	var show_illusions := _illusion_left > 0.0
	for illusion in illusions:
		if illusion.visible != show_illusions:
			illusion.visible = show_illusions


func _apply_contact_damage(delta: float) -> void:
	_contact_cooldown_left = maxf(0.0, _contact_cooldown_left - delta)
	if _contact_cooldown_left > 0.0:
		return
	for body in contact_area.get_overlapping_bodies():
		if body.is_in_group(&"player") and body.has_method(&"take_damage"):
			_contact_cooldown_left = CONTACT_COOLDOWN
			body.take_damage(contact_damage, global_position)
			return


func _patrol(delta: float) -> void:
	if _try_chase_player(delta):
		return
	var extent := patrol_extent.abs()
	var target := _origin + Vector2(sin(_clock * 0.75) * extent.x, sin(_clock * 1.5) * extent.y)
	if _ray_clear(global_position, target):
		global_position = global_position.move_toward(target, 75.0 * delta)


func _try_chase_player(delta: float) -> bool:
	if not _ensure_player():
		return false
	var ppos := _target_position()
	if global_position.distance_squared_to(ppos) > aggro_range * aggro_range:
		_los_clear = false
		return false
	if _los_timer <= 0.0:
		_los_timer = 0.08
		_los_clear = _ray_clear(global_position, ppos)
	if not _los_clear:
		return false
	var side := -1.0 if global_position.x < ppos.x else 1.0
	var desired := ppos + Vector2(side * 140.0 + sin(_clock * 2.2) * 28.0, -95.0 + cos(_clock * 2.8) * 18.0)
	if _ray_clear(global_position, desired):
		global_position = global_position.move_toward(desired, chase_speed * delta)
	else:
		# Move straight toward player if flanking hover point is blocked by ceiling/wall
		var direct := global_position.move_toward(ppos + Vector2(0.0, -48.0), chase_speed * delta)
		if _ray_clear(global_position, direct):
			global_position = direct
	return true


func _can_see_player() -> bool:
	if not _ensure_player():
		return false
	var target := _target_position()
	if global_position.distance_squared_to(target) > detection_range * detection_range:
		return false
	return _los_clear if _los_timer > 0.0 else _ray_clear(global_position, target)


func _target_position() -> Vector2:
	return _player_hurtbox.global_position if is_instance_valid(_player_hurtbox) else _player.global_position


func _begin_cast() -> void:
	_cast_left = 0.75
	_illusion_left = 2.0
	_split_flash = 1.0
	_cooldown = attack_interval
	sprite.play(&"cast")
	for illusion in illusions:
		illusion.show()
		illusion.play(&"cast")


func _fire_volley() -> void:
	if not is_instance_valid(_player) or _player.get("is_dead") == true:
		return
	var target := _target_position()
	var emitters: Array[Node2D] = [sprite, illusions[0], illusions[1]]
	if get_parent() != null:
		VFX_ART.spawn_spark_burst(get_parent(), global_position, global_position.direction_to(target), 10, Color(0.76, 0.42, 1.0, 1.0), 0.92)
	for emitter in emitters:
		for side in [-1.0, 1.0]:
			var start := emitter.global_position + Vector2(side * 15.0, -4.0)
			if not _ray_clear(global_position, start):
				continue
			var shot := WingShot.new()
			shot.direction = start.direction_to(target)
			shot.damage = projectile_damage
			shot.source_position = global_position
			get_parent().add_child(shot)
			shot.global_position = start


func receive_hit(damage: int, hit_dir: Vector2, point: Vector2) -> bool:
	if damage <= 0 or health <= 0:
		return false
	health -= 1
	if get_parent() != null:
		var hit_pos := point if point != Vector2.ZERO else global_position
		var bdir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector2.UP
		if health == 0:
			VFX_ART.spawn_spark_burst(get_parent(), global_position, Vector2.UP, 18, Color(0.80, 0.44, 1.0, 1.0), 1.25)
			VFX_ART.spawn_spark_burst(get_parent(), global_position, Vector2.DOWN, 10, Color(0.45, 0.92, 1.0, 1.0), 0.95)
		else:
			VFX_ART.spawn_spark_burst(get_parent(), hit_pos, bdir, 8, Color(0.76, 0.48, 1.0, 1.0), 0.85)
	if health == 0:
		set_physics_process(false)
		hide()
		queue_free()
		return true
	var kb_vec := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else point.direction_to(global_position)
	if kb_vec.length_squared() < 0.01:
		kb_vec = Vector2.RIGHT
	kb_vec = (kb_vec + Vector2(0.0, -0.18)).normalized()
	var mult := 1.35 if damage >= 5 else (1.15 if damage >= 3 else 1.0)
	_knockback_vel = kb_vec * knockback_speed * mult
	_knockback_left = knockback_duration
	return true


func _draw_moth_fx() -> void:
	if not is_instance_valid(_moth_fx):
		return
	var violet := Color(0.78, 0.36, 1.0, 1.0)
	var cyan := Color(0.42, 0.92, 1.0, 1.0)
	var pulse := 0.72 + 0.28 * sin(_clock * 6.5)
	VFX_ART.draw_soft_light(_moth_fx, Vector2.ZERO, Vector2(64.0, 56.0), violet, 0.22 * pulse)
	if _split_flash > 0.01:
		for illusion in illusions:
			if is_instance_valid(illusion):
				VFX_ART.draw_energy_beam(_moth_fx, Vector2.ZERO, illusion.position, 14.0 * _split_flash, cyan, 0.80 * _split_flash)
				VFX_ART.draw_emp_ring(_moth_fx, illusion.position, lerpf(28.0, 12.0, _split_flash), _clock * 4.0, violet, 0.65 * _split_flash)
	if _cast_left > 0.0:
		var prog := 1.0 - clampf(_cast_left / 0.75, 0.0, 1.0)
		var anchors: Array[Vector2] = [Vector2.ZERO]
		for illusion in illusions:
			if is_instance_valid(illusion) and illusion.visible:
				anchors.append(illusion.position)
		for pos in anchors:
			VFX_ART.draw_soft_light(_moth_fx, pos, Vector2(72.0, 72.0), violet, (0.28 + 0.38 * prog) * pulse)
			VFX_ART.draw_emp_ring(_moth_fx, pos, lerpf(28.0, 12.0, prog), _clock * 3.8, cyan if pos != Vector2.ZERO else violet, 0.55 + 0.35 * prog)
			VFX_ART.draw_parry_star(_moth_fx, pos, lerpf(16.0, 38.0, prog), _clock * 5.0, Color(0.96, 0.84, 1.0, 1.0), 0.55 + 0.40 * prog)
	elif _illusion_left > 0.0:
		for illusion in illusions:
			if is_instance_valid(illusion) and illusion.visible:
				VFX_ART.draw_soft_light(_moth_fx, illusion.position, Vector2(54.0, 48.0), cyan, 0.22 * pulse)

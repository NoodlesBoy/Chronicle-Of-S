extends Node2D

enum State { SCAN, FIRE }

@export_range(0.1, 20.0, 0.1, "suffix:s") var scan_duration := 3.0
@export_range(0.1, 10.0, 0.1, "suffix:s") var fire_duration := 2.0
@export_range(1.0, 1500.0, 1.0, "or_greater", "suffix:px") var laser_range := 650.0
@export_range(1, 10, 1, "or_greater") var laser_damage := 1
@export_range(1, 10, 1, "or_greater") var contact_damage := 1

const CONTACT_COOLDOWN := 0.65

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var contact_area: Area2D = $ContactArea

var health := 3
var _contact_cooldown_left := 0.0
var _state := State.SCAN
var _time_left := 0.0
var _facing := -1.0
var _damage_cooldown := 0.0
var _beam_end := Vector2.ZERO
var _player: CharacterBody2D
var _beam_shape := RectangleShape2D.new()
var _ray_query := PhysicsRayQueryParameters2D.new()
var _beam_query := PhysicsShapeQueryParameters2D.new()
var _base_sprite_pos := Vector2.ZERO
var _recoil_offset := Vector2.ZERO
var _recoil_rot := 0.0
var _had_beam_draw := false


func _ready() -> void:
	add_to_group(&"enemies")
	_time_left = scan_duration
	_base_sprite_pos = sprite.position
	_ray_query.collision_mask = 1
	_beam_query.shape = _beam_shape
	_beam_query.collision_mask = 2
	_beam_query.collide_with_areas = false
	_beam_query.collide_with_bodies = true


func _physics_process(delta: float) -> void:
	if health <= 0:
		return
	_apply_contact_damage(delta)
	if _recoil_offset.length_squared() > 0.01 or absf(_recoil_rot) > 0.001:
		_recoil_offset = _recoil_offset.lerp(Vector2.ZERO, minf(1.0, delta * 18.0))
		_recoil_rot = lerpf(_recoil_rot, 0.0, minf(1.0, delta * 18.0))
		sprite.position = _base_sprite_pos + _recoil_offset
		sprite.rotation = _recoil_rot
	_time_left -= delta
	_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
	if _state == State.SCAN:
		var elapsed := scan_duration - _time_left
		_facing = -1.0 if fmod(elapsed, 2.0) < 1.0 else 1.0
		var scan_anim := &"scan_left" if _facing < 0.0 else &"scan_right"
		if sprite.animation != scan_anim or not sprite.is_playing():
			sprite.play(scan_anim)
		if _had_beam_draw:
			_had_beam_draw = false
			queue_redraw()
		if _time_left <= 0.0:
			_begin_fire()
	else:
		if _time_left <= 0.0:
			_state = State.SCAN
			_time_left = scan_duration
			_had_beam_draw = false
			queue_redraw()
		else:
			_update_beam()
			_damage_player()
			_had_beam_draw = true
			queue_redraw()


func _apply_contact_damage(delta: float) -> void:
	_contact_cooldown_left = maxf(0.0, _contact_cooldown_left - delta)
	if _contact_cooldown_left > 0.0:
		return
	for body in contact_area.get_overlapping_bodies():
		if body.is_in_group(&"player") and body.has_method(&"take_damage"):
			_contact_cooldown_left = CONTACT_COOLDOWN
			body.take_damage(contact_damage, global_position)
			return


func _begin_fire() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as CharacterBody2D
	if is_instance_valid(_player) and _player.get("is_dead") != true:
		_facing = -1.0 if _player.global_position.x < global_position.x else 1.0
	_state = State.FIRE
	_time_left = fire_duration
	_damage_cooldown = 0.0
	sprite.play(&"fire_left" if _facing < 0.0 else &"fire_right")
	_update_beam()
	_had_beam_draw = true
	queue_redraw()


func _muzzle() -> Vector2:
	return Vector2(_facing * 17.0, -32.8)


func _update_beam() -> void:
	var start := to_global(_muzzle())
	var end := to_global(_muzzle() + Vector2(_facing * laser_range, 0.0))
	_ray_query.from = start
	_ray_query.to = end
	var obstruction := get_world_2d().direct_space_state.intersect_ray(_ray_query)
	if not obstruction.is_empty():
		end = obstruction.position
	_beam_end = to_local(end)


func _damage_player() -> void:
	if _damage_cooldown > 0.0:
		return
	var start := to_global(_muzzle())
	var end := to_global(_beam_end)
	var length := start.distance_to(end)
	if length < 0.01:
		return
	_beam_shape.size = Vector2(length, 6.0)
	_beam_query.transform = Transform2D((end - start).angle(), (start + end) * 0.5)
	for hit in get_world_2d().direct_space_state.intersect_shape(_beam_query):
		var body: Node = hit.collider
		if body.is_in_group(&"player") and body.has_method(&"take_damage"):
			body.take_damage(laser_damage, global_position)
			_damage_cooldown = 0.65
			return


func _draw() -> void:
	if _state != State.FIRE or health <= 0:
		return
	var start := _muzzle()
	draw_line(start, _beam_end, Color(1.0, 0.25, 0.02, 0.18), 12.0)
	draw_line(start, _beam_end, Color(1.0, 0.5, 0.05, 0.9), 5.0)
	draw_line(start, _beam_end, Color(1.0, 0.96, 0.75), 1.5)
	draw_circle(start, 4.0, Color(1.0, 0.8, 0.35))


func receive_hit(damage: int, hit_dir: Vector2, point: Vector2) -> bool:
	if damage <= 0 or health <= 0:
		return false
	health -= 1
	if health == 0:
		set_physics_process(false)
		hide()
		queue_free()
		return true
	var kb_dir := signf(hit_dir.x)
	if kb_dir == 0.0:
		kb_dir = signf(global_position.x - point.x)
	if kb_dir == 0.0:
		kb_dir = 1.0
	var mult := 1.35 if damage >= 5 else (1.15 if damage >= 3 else 1.0)
	_recoil_offset = Vector2(kb_dir * 12.0 * mult, -4.0 * mult)
	_recoil_rot = kb_dir * 0.22 * mult
	sprite.position = _base_sprite_pos + _recoil_offset
	sprite.rotation = _recoil_rot
	return true

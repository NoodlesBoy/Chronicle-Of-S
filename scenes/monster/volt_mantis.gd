extends "res://scenes/monster/security_crawler.gd"

@export_range(0.1, 10.0, 0.1, "suffix:s") var paralysis_duration := 0.5
@export_range(0.1, 10.0, 0.1, "suffix:s") var attack_interval := 2.4

var _attack_cooldown_left := 0.0


func _physics_process(delta: float) -> void:
	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)
	super._physics_process(delta)


func _try_begin_windup() -> bool:
	if _attack_cooldown_left > 0.0:
		return false
	if not super._try_begin_windup():
		return false
	walking_sprite.flip_h = _dash_direction < 0.0
	walking_sprite.self_modulate = Color(0.55, 1.3, 1.65)
	return true


func _end_dash() -> void:
	super._end_dash()
	_spawn_x = global_position.x
	_attack_cooldown_left = attack_interval


func _update_visuals() -> void:
	super._update_visuals()
	if _knockback_left > 0.0:
		return
	if absf(get_position_delta().x) > 0.01:
		walking_sprite.flip_h = get_position_delta().x < 0.0


func _apply_contact_damage(delta: float) -> void:
	super._apply_contact_damage(delta)
	if _state != State.DASH:
		return
	for body in contact_area.get_overlapping_bodies():
		if body.is_in_group(&"player") and body.has_method(&"apply_paralysis"):
			if body.apply_paralysis(paralysis_duration):
				_end_dash()
				dash_trail.hide()
			return

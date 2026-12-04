extends "res://scenes/monster/security_crawler.gd"

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export_range(0.1, 10.0, 0.1, "suffix:s") var paralysis_duration := 0.5
@export_range(0.1, 10.0, 0.1, "suffix:s") var attack_interval := 2.4

var _attack_cooldown_left := 0.0
var _volt_fx: Node2D
var _fx_clock := 0.0


func _ready() -> void:
	super._ready()
	if is_instance_valid(dash_trail):
		dash_trail.texture = VFX_ART.energy_ribbon()
		dash_trail.texture_mode = Line2D.LINE_TEXTURE_STRETCH
		dash_trail.width = 16.0
		dash_trail.material = VFX_ART.additive_material()
	_volt_fx = Node2D.new()
	_volt_fx.name = "VoltMantisVFX"
	_volt_fx.z_index = 2
	_volt_fx.material = VFX_ART.additive_material()
	_volt_fx.draw.connect(_draw_volt_fx)
	add_child(_volt_fx)


func _physics_process(delta: float) -> void:
	_fx_clock += delta
	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)
	var before_state := _state
	super._physics_process(delta)
	if before_state == State.WINDUP and _state == State.DASH and get_parent() != null:
		VFX_ART.spawn_spark_burst(get_parent(), global_position + Vector2(0.0, -18.0), Vector2(-_dash_direction, -0.35).normalized(), 10, Color(0.32, 0.92, 1.0, 1.0), 0.9)
	if is_instance_valid(_volt_fx):
		_volt_fx.queue_redraw()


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
				if get_parent() != null:
					VFX_ART.spawn_spark_burst(get_parent(), body.global_position + Vector2(0.0, -18.0), Vector2.UP, 14, Color(0.38, 0.96, 1.0, 1.0), 1.1)
				_end_dash()
				dash_trail.hide()
			return


func receive_hit(damage: int, hit_dir: Vector2, point: Vector2) -> bool:
	var will_die := damage > 0 and health == 1
	var accepted := super.receive_hit(damage, hit_dir, point)
	if accepted and get_parent() != null:
		var hit_pos := point if point != Vector2.ZERO else global_position + Vector2(0.0, -22.0)
		var bdir := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector2.UP
		if will_die:
			VFX_ART.spawn_spark_burst(get_parent(), global_position + Vector2(0.0, -22.0), Vector2.UP, 18, Color(0.34, 0.95, 1.0, 1.0), 1.25)
		else:
			VFX_ART.spawn_spark_burst(get_parent(), hit_pos, bdir, 8, Color(0.50, 0.96, 1.0, 1.0), 0.85)
	return accepted


func _draw_volt_fx() -> void:
	if not is_instance_valid(_volt_fx):
		return
	var cy := Color(0.28, 0.92, 1.0, 1.0)
	var hot := Color(0.84, 0.98, 1.0, 1.0)
	var center := Vector2(0.0, -18.0)
	var pulse := 0.72 + 0.28 * sin(_fx_clock * 12.0)
	var arc_f := int(_fx_clock * 26.0)
	if _state == State.WINDUP:
		var ratio := 1.0 - clampf(_state_time_left / maxf(0.01, windup_duration), 0.0, 1.0)
		VFX_ART.draw_soft_light(_volt_fx, center, Vector2(76.0, 62.0), cy, (0.34 + 0.36 * ratio) * pulse)
		VFX_ART.draw_emp_ring(_volt_fx, center, lerpf(32.0, 14.0, ratio), _fx_clock * 5.0, cy, 0.58 + 0.30 * ratio)
		VFX_ART.draw_lightning_arc(_volt_fx, Vector2(-18.0, -24.0), Vector2(18.0, -12.0), 22.0, cy, 0.78, arc_f, false)
		VFX_ART.draw_lightning_arc(_volt_fx, Vector2(-14.0, -8.0), Vector2(20.0, -24.0), 16.0, hot, 0.65, arc_f + 11, true)
		VFX_ART.draw_parry_star(_volt_fx, center + Vector2(_dash_direction * 14.0, -4.0), lerpf(16.0, 36.0, ratio), _fx_clock * 6.0, hot, 0.72 + 0.24 * ratio)
	elif _state == State.DASH:
		var tail_p := center + Vector2(-_dash_direction * 42.0, 0.0)
		VFX_ART.draw_energy_beam(_volt_fx, tail_p, center + Vector2(_dash_direction * 16.0, 0.0), 26.0, cy, 0.78)
		VFX_ART.draw_lightning_arc(_volt_fx, tail_p, center + Vector2(_dash_direction * 14.0, 0.0), 26.0, hot, 0.88, arc_f, false)
		VFX_ART.draw_optical_flare(_volt_fx, center + Vector2(_dash_direction * 14.0, -2.0), Vector2(48.0, 18.0), 0.0, hot, 0.85)
	elif _knockback_left > 0.0:
		VFX_ART.draw_lightning_arc(_volt_fx, Vector2(-14.0, -26.0), Vector2(14.0, -10.0), 18.0, cy, 0.68, arc_f, true)
	else:
		# Subtle idle electric claw crackle every ~1.2s
		var flicker := maxf(0.0, sin(_fx_clock * 4.2) - 0.55) / 0.45
		if flicker > 0.02:
			VFX_ART.draw_soft_light(_volt_fx, center, Vector2(46.0, 36.0), cy, 0.18 * flicker)
			VFX_ART.draw_lightning_arc(_volt_fx, Vector2(-12.0, -20.0), Vector2(12.0, -14.0), 14.0, cy, 0.48 * flicker, arc_f, true)

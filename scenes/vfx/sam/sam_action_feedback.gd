extends Node2D
## Owns presentation only. Charge and damage cues follow the accepted combat events.

const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const AMBER := Color("#ffc988")
const BLADE := Color("#a3efff")
const HIT := Color("#ff977b")
const ARC := Color("#b3a1ff")
const WHITE := Color("#fff7f1")
const HIT_TIME := 0.38
const RELEASE_TIME := 0.19
const CHARGE_STREAMS := [Vector2(-64.0, -23.0), Vector2(-52.0, 29.0),
	Vector2(-27.0, -38.0), Vector2(-76.0, 6.0)]

@onready var _sam: CharacterBody2D = get_parent() as CharacterBody2D
@onready var _combat: Node2D = _sam.get_node("Combat")
@onready var _body: CollisionShape2D = _sam.get_node("CollisionShape2D")

var _age := HIT_TIME
var _kind: StringName = &""
var _fatal := false
var _in_air := false
var _during_dash := false
var _impact := Vector2.ZERO
var _push := Vector2.RIGHT
var _recover_age := 1.0
var _released_age := RELEASE_TIME
var _release_pending := false
var _release_from := Vector2.ZERO
var _release_to := Vector2.ZERO
var _ready_ping := 1.0
var _charge := 0.0
var _charge_age := 0.0
var _ready_before := false
var _grips: Array[Node2D] = []
var _idle_torso: Node2D
var _had_draw := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 7
	material = ART.additive_material()
	_sam.connect("impact_feedback", _on_impact)
	_sam.connect("respawned", _on_respawn)
	_combat.connect("attack_started", _on_attack_started)
	var visuals := _sam.get_node("Visuals")
	_idle_torso = visuals.get_node_or_null("SamMasterRig/IdleRig/IdleSkeleton/IdleRoot/IdleTorso") as Node2D
	for anchor in ["Sword", "hand_sword", "SwordHand_F"]:
		for bone in visuals.find_children(anchor, "Bone2D", true, false):
			_grips.append(bone as Node2D)

func _on_attack_started(_direction: Vector2, _alternate: bool) -> void:
	_release_pending = _combat.current_state_name == "CHARGED_ATTACK"

func _on_impact(kind: StringName, origin: Vector2, source: Vector2, airborne: bool, dashing: bool, fatal: bool) -> void:
	_age = 0.0
	_kind = kind
	_fatal = fatal
	_in_air = airborne
	_during_dash = dashing
	_impact = origin
	_push = source.direction_to(origin) if source.is_finite() else Vector2.ZERO
	if _push.length_squared() < 0.01:
		_push = Vector2(-_sam.facing, -0.16).normalized()
	_release_pending = false
	_released_age = RELEASE_TIME
	_charge = 0.0
	_charge_age = 0.0
	_ready_before = false
	_ready_ping = 1.0
	if kind in [&"trap", &"retry"] and not fatal:
		_recover_age = 0.0
	_had_draw = true
	queue_redraw()

func _on_respawn() -> void:
	var returning := _fatal
	clear_visuals()
	if returning:
		_recover_age = 0.0

func clear_visuals() -> void:
	_age = HIT_TIME
	_fatal = false
	_kind = &""
	_recover_age = 1.0
	_release_pending = false
	_released_age = RELEASE_TIME
	_charge = 0.0
	_charge_age = 0.0
	_ready_before = false
	_ready_ping = 1.0
	_had_draw = false
	queue_redraw()

func _physics_process(dt: float) -> void:
	_age = minf(_age + dt, HIT_TIME)
	_released_age = minf(_released_age + dt, RELEASE_TIME)
	_recover_age = minf(_recover_age + dt, 1.0)
	_ready_ping = minf(_ready_ping + dt, 1.0)
	var show_charge: bool = not (_sam.is_dead or _sam.is_hurt or _sam.menu_input_lock > 0.0
		or _sam.dash_left > 0.0 or _sam.entry_axis_left > 0.0)
	var ready_now: bool = show_charge and bool(_combat.charge_ready) and (_combat.current_state_name == "NONE" or _combat.can_break_cancel)
	if ready_now and not _ready_before:
		_ready_ping = 0.0
	_ready_before = ready_now
	_charge = _combat.get_charge_feedback_progress() if show_charge else 0.0
	_charge_age = _charge_age + dt if _charge > 0.0 else 0.0

	if _release_pending and _combat.current_state_name != "CHARGED_ATTACK":
		_release_pending = false
	elif _release_pending and _combat.active:
		_release_pending = false
		var box := _combat.get_node("Hitbox/CollisionShape2D") as CollisionShape2D
		var bounds: Rect2 = box.global_transform * box.shape.get_rect()
		var sign_x := signf(_combat.direction.x)
		var start_x := clampf(_sam.global_position.x, bounds.position.x, bounds.end.x)
		var end_x := bounds.end.x if sign_x > 0.0 else bounds.position.x
		_release_from = Vector2(start_x, bounds.get_center().y)
		_release_to = Vector2(end_x, bounds.get_center().y)
		_released_age = 0.0
	var wants_draw: bool = _charge > 0.18 or _released_age < RELEASE_TIME or _age < HIT_TIME or _recover_age < 0.99 or bool(_sam.get("is_invincible"))
	if wants_draw or _had_draw:
		_had_draw = wants_draw
		queue_redraw()

func _draw() -> void:
	if _charge > 0.18:
		_draw_charge()
	if _released_age < RELEASE_TIME:
		_draw_release()
	if _age < HIT_TIME:
		_draw_impact()
	if not _sam.is_dead:
		_draw_recovery()

func _feet() -> Vector2:
	return to_local(_body.to_global(Vector2(0.0, _body.shape.get_rect().end.y)))

func _weapon_grip(facing: float) -> Vector2:
	for bone in _grips:
		if is_instance_valid(bone) and bone.is_visible_in_tree():
			return to_local(bone.global_position)
	if is_instance_valid(_idle_torso) and _idle_torso.is_visible_in_tree():
		# Offset from the idle torso to the wrist painted into the idle meshes.
		return to_local(_idle_torso.to_global(Vector2(-142.0, 101.0)))
	return Vector2(-facing * 25.0, 15.0)

func _draw_charge() -> void:
	var crowbar: bool = _combat.slash_weapon() == 1
	var ink := AMBER if crowbar else BLADE
	var power := smoothstep(0.18, 0.94, _charge)
	var facing: float = _sam.facing
	var hand := _weapon_grip(facing)
	var sharp := ink.lightened(0.52)
	var pulse := 0.84 + 0.16 * sin(_charge_age * 23.0)
	var ready_light := 1.0 - smoothstep(0.012, 0.17, _ready_ping)
	var feed := smoothstep(0.18, 0.52, _charge)
	if _ready_before:
		feed *= ready_light
	var edge := Vector2(-facing, 0.18 if crowbar else 0.28).normalized()

	# An uneven set of short reflections travels into one local point on the weapon.
	for i in CHARGE_STREAMS.size():
		var start: Vector2 = CHARGE_STREAMS[i] * Vector2(facing, 1.0)
		var phase := fposmod(_charge_age * (3.08 + 0.44 * float(i)) + float(i) * 0.31, 1.0)
		var flow := smoothstep(0.0, 1.0, phase)
		var bend := Vector2(0.0, sin(phase * PI) * (4.0 if i % 2 == 0 else -5.0))
		var head := hand + start * (1.0 - flow) * lerpf(1.0, 0.52, power) + bend
		var tail := head + start.normalized() * (9.0 + 5.0 * (1.0 - flow))
		var streak_alpha := sin(phase * PI) * feed * (0.48 + power * 0.40)
		ART.draw_energy_beam(self, tail, head, 5.0 + float(i % 2) * 1.6, ink, streak_alpha)
		ART.draw_optical_flare(self, head, Vector2(11.0, 5.0), start.angle(), sharp, streak_alpha * 0.78)

	ART.draw_soft_light(self, hand, Vector2(34.0, 29.0), ink, 0.48 * power)
	ART.draw_optical_flare(self, hand + edge * 4.0, Vector2(24.0 + power * 10.0, 9.0),
		edge.angle(), sharp, power * pulse * 0.81)
	if _ready_before:
		ART.draw_optical_flare(self, hand - edge * 1.0, Vector2(31.0 + 32.0 * ready_light, 12.0 + 9.0 * ready_light),
			edge.angle(), WHITE, pulse * 0.64 + 0.32 * ready_light)
		ART.draw_optical_flare(self, hand, Vector2(24.0, 6.5), edge.angle() + 1.05, sharp, ready_light * 0.60)

func _draw_release() -> void:
	var alpha := 1.0 - smoothstep(0.02, RELEASE_TIME, _released_age)
	var a := to_local(_release_from)
	var b := to_local(_release_to)
	var span := a.distance_to(b)
	var ink := AMBER if _combat.slash_weapon() == 1 else BLADE
	ART.draw_optical_flare(self, a.lerp(b, 0.5), Vector2(span, lerpf(9.0, 21.0, alpha)), 0.0, ink, 0.66 * alpha)
	ART.draw_optical_flare(self, a, Vector2(51.0, 28.0), 0.18, WHITE, alpha * 0.77)

func _draw_impact() -> void:
	var t := _age / HIT_TIME
	var flash := 1.0 - smoothstep(0.015, 0.23, t)
	var tail := 1.0 - smoothstep(0.18, 0.97, t)
	var center := to_local(_impact)
	match _kind:
		&"fall":
			var local_view := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
			center.y = minf(center.y, local_view.end.y - 22.0)
			ART.draw_optical_flare(self, center, Vector2(83.0 + t * 26.0, 14.0), PI * 0.5, BLADE, tail * 0.47)
			return
		&"trap", &"retry":
			var sole := center + (_feet() if not _in_air else Vector2(0.0, 48.0))
			var ink := AMBER if _kind == &"trap" else BLADE
			ART.draw_muzzle_blast(self, sole, Vector2.UP, 66.0 + t * 40.0, 72.0, ink, tail * 0.77)
			ART.draw_optical_flare(self, sole, Vector2(80.0, 22.0), 0.0, WHITE, flash * 0.81)
		&"laser", &"energy":
			center += Vector2(0.0, 14.0)
			var axis := _push.rotated(PI * 0.5)
			var span := 31.0 + t * 12.0
			ART.draw_soft_light(self, center, Vector2(84.0, 99.0), ARC, tail * 0.30)
			ART.draw_painted_bolt(self, center - axis * span, center + axis * span, 30.0,
				ARC.lightened(0.48), tail * 0.97, floori(t * 7.0) % 2 == 0)
			ART.draw_lightning_arc(self, center - axis * span + _push * 15.0, center + axis * span,
				25.0, ARC, tail * 0.72, floori(t * 17.0), true)
			ART.draw_optical_flare(self, center, Vector2(74.0, 25.0), axis.angle(), WHITE, flash * 0.91)
		_:
			center += Vector2(0.0, 15.0) - _push * 12.0
			var spread := 52.0 if _in_air else 34.0
			var reach := 69.0 if _during_dash else 47.0
			ART.draw_muzzle_blast(self, center, _push, reach + t * 21.0, spread, HIT, tail * 0.86)
			if _during_dash:
				ART.draw_optical_flare(self, center - _push * 28.0, Vector2(70.0, 17.0), _push.angle(), BLADE, tail * 0.54)
			ART.draw_optical_flare(self, center, Vector2(46.0, 34.0), _push.angle(), WHITE, flash * 0.87)
	if _fatal:
		ART.draw_soft_light(self, center, Vector2(116.0, 98.0), ARC.lerp(WHITE, 0.32), tail * 0.39)

func _draw_recovery() -> void:
	if _recover_age < 0.32:
		var glow := 1.0 - smoothstep(0.06, 0.32, _recover_age)
		ART.draw_optical_flare(self, _feet(), Vector2(69.0, 18.0), 0.0, BLADE, glow * 0.64)
	if _kind == &"" or _sam.invincibility_timer <= 0.0:
		return
	var remaining := clampf(_sam.invincibility_timer / maxf(0.01, _sam.invincibility_duration), 0.0, 1.0)
	# Small stable segments disappear with the real timer. They leave the sprite colors to the rig.
	for index in range(3):
		var alpha := clampf(remaining * 3.0 - float(index), 0.0, 1.0)
		var at := Vector2(20.0 * _sam.facing, 24.0 + index * 6.0)
		draw_rect(Rect2(at - Vector2(1.0, 0.0), Vector2(2.0, 4.0)), Color(BLADE.lightened(0.25), alpha * 0.78))

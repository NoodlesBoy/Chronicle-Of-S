extends RefCounted
## Textured boss contact & weapon slash accents (replaces old raw draw_line/draw_polyline sticks).
const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")


static func draw_contact(fx: Node2D) -> void:
	var t: float = clampf(fx.age / fx.lifetime, 0.0, 1.0)
	var size: float = fx.contact_size
	var energy: float = minf(0.96, fx.gain * 2.2)
	var strike: float = 1.0 - smoothstep(0.06, 0.55, t)
	var spark_fade: float = 1.0 - smoothstep(0.14, 0.92, t)
	var angle: float = [-0.16, 0.24, -0.30][fx.attack_step - 1]
	var axis: Vector2 = fx.direction.rotated(angle)

	# 1. Painted katana star-flare + directional plasma impact burst
	ART.draw_parry_star(fx, Vector2.ZERO, (54.0 + float(fx.attack_step) * 14.0) * size * (0.72 + t * 0.35), axis.angle(), Color(0.88, 0.99, 1.0), energy * strike)
	ART.draw_muzzle_blast(fx, Vector2.ZERO, axis, (58.0 + float(fx.attack_step) * 12.0) * size * (0.68 + t * 0.45), 42.0 * size, Color(0.58, 0.95, 1.0), energy * spark_fade * 0.92)

	# 2. Secondary counter-cut painted energy ribbon for multi-step hits
	if fx.attack_step >= 2:
		var cross_axis := axis.rotated(0.72 if fx.attack_step == 2 else -0.82)
		var cut_len := (38.0 + float(fx.attack_step) * 9.0) * size
		ART.draw_energy_beam(fx, -cross_axis * cut_len * 0.45, cross_axis * cut_len * 0.75, 14.0 * size * strike, Color(0.78, 0.98, 1.0), energy * strike * 0.85)

	# 3. Branching electric armor discharge arcs along the struck silhouette rim
	var armor: float = fx.armor_gain * fx.gain * 1.85
	if armor > 0.02 and spark_fade > 0.02:
		var tangent: Vector2 = fx.direction.orthogonal()
		var span: float = minf(56.0, fx.armor_extent.y * 0.38)
		ART.draw_painted_bolt(fx, -tangent * span * 0.65, tangent * span * 0.65, 22.0 * size, Color(0.54, 0.94, 1.0), armor * spark_fade * 0.82, fx.attack_step % 2 == 0)
		ART.draw_emp_ring(fx, Vector2.ZERO, lerpf(14.0, 38.0, t) * size, t * 2.4, Color(0.48, 0.90, 1.0), armor * (1.0 - t) * 0.55)


static func draw_weapon(fx: Node2D) -> void:
	var t: float = clampf(fx.age / fx.lifetime, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.05, 1.0, t)
	var reach := 64.0 if fx.variant in ["drone", "neo_hornet_boss"] else 92.0
	var color := Color(0.66, 0.92, 1.0)
	if fx.variant == "m7_boss_room":
		color = Color(0.88, 0.72, 1.0)
	var frame := mini(3, int(t * 4.0))
	ART.draw_motion_frame(fx, fx.direction * (reach * 0.35), fx.direction, reach * (0.85 + t * 0.35), reach * 0.68, 1, frame, color, fx.gain * fade * 0.92)
	ART.draw_approved_cell(fx, fx.direction * (reach * 0.25), fx.direction, reach * 0.95, reach * 0.52, 4 if fx.variant == "m7_boss_room" else 5, color.lightened(0.28), fx.gain * fade * 0.78)

extends RefCounted
## Presentation only. The hazard owns its timer, shape and accepted damage.
const STYLE := preload("res://assets/vfx/world/polished_world.tres")
const CONTACT := preload("res://scenes/vfx/environment/laser_contact_vfx.gd")
const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")


static func draw_beam(canvas: CanvasItem, size: Vector2, clock: float, electric: bool) -> void:
	var axis := Vector2.DOWN if size.y >= size.x else Vector2.RIGHT
	var half := maxf(size.x, size.y) * 0.5
	var width: float = minf(size.x, size.y) * clampf(STYLE.laser_beam_width, 0.65, 1.25)
	var gain: float = clampf(STYLE.laser_beam_gain, 0.35, 1.2)
	var pulse := 0.92 + 0.08 * sin(clock * 14.0)
	var tint := Color(0.42, 0.90, 1.0) if not electric else Color(0.88, 0.98, 0.58)
	var p_start := -axis * half
	var p_end := axis * half

	# Layered textured energy beam (outer corona + saturated plasma sheath + white-hot core)
	ART.draw_energy_beam(canvas, p_start, p_end, width * 2.1, tint, 0.28 * gain * pulse)
	ART.draw_energy_beam(canvas, p_start, p_end, maxf(6.0, width * 0.95), tint.lightened(0.28), 0.78 * gain * pulse)
	ART.draw_energy_beam(canvas, p_start, p_end, maxf(3.2, width * 0.38), Color(0.97, 1.0, 1.0), 0.98 * gain)

	# Crackling painted lightning arcs coiled along the beam (stronger on high-voltage electric traps)
	var frame := int(clock * 26.0)
	var arc_alpha := (0.78 if electric else 0.36) * gain
	ART.draw_painted_bolt(canvas, p_start, p_end, maxf(18.0, width * 1.45), tint.lightened(0.35), arc_alpha, frame % 2 == 0)
	if electric:
		ART.draw_lightning_arc(canvas, p_start, p_end, maxf(22.0, width * 1.75), Color(1.0, 0.92, 0.48), 0.62 * gain, frame * 2)

	# Optical emitter lens flares at both ends
	ART.draw_optical_flare(canvas, p_start, Vector2(width * 2.8, width * 1.4), axis.orthogonal().angle(), tint.lightened(0.4), 0.62 * gain)
	ART.draw_optical_flare(canvas, p_end, Vector2(width * 2.8, width * 1.4), axis.orthogonal().angle(), tint.lightened(0.4), 0.62 * gain)
	CONTACT.draw_contacts(canvas, size, clock, tint)

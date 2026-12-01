extends RefCounted
## Presentation only. The hazard owns its timer, shape and accepted damage.
const STYLE := preload("res://assets/vfx/world/polished_world.tres")
const CONTACT := preload("res://scenes/vfx/environment/laser_contact_vfx.gd")

static func draw_beam(canvas: CanvasItem, size: Vector2, clock: float, electric: bool) -> void:
	var axis := Vector2.DOWN if size.y >= size.x else Vector2.RIGHT
	var half := maxf(size.x,size.y)*0.5
	var width: float = minf(size.x,size.y)*clampf(STYLE.laser_beam_width,0.65,1.25)
	# Even the lowest cosmetic setting must leave an active hazard readable.
	var gain: float = clampf(STYLE.laser_beam_gain,0.35,1.2)
	var pulse := 0.94+0.06*sin(clock*12.0)
	var tint := Color(0.40,0.88,1.0) if not electric else Color(0.72,0.94,0.65)
	for layer in 4:
		canvas.draw_line(-axis*half,axis*half,Color(tint,(0.047+layer*0.020)*gain*pulse),width*(1.0-layer*0.18),true)
	canvas.draw_line(-axis*half,axis*half,Color(0.72,0.96,1.0,0.78*gain),maxf(2.0,width*0.37),true)
	canvas.draw_line(-axis*half,axis*half,Color(0.96,1.0,1.0,0.98*gain),clampf(width*0.18,1.1,4.4),true)
	CONTACT.draw_contacts(canvas, size, clock, tint)

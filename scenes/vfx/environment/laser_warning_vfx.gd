extends RefCounted
const STYLE := preload("res://assets/vfx/world/polished_world.tres")

static func progress(at: float, on: float, off: float, warning: float) -> float:
	if warning <= 0.0: return 0.0
	var total := maxf(0.5,on+off)
	var t := fposmod(at,total)
	var start := maxf(on,total-warning)
	if t < start or t < on or start >= total: return 0.0
	return clampf((t-start)/(total-start),0.0,1.0)

static func draw_warning(canvas: CanvasItem, size: Vector2, charge: float, clock: float) -> void:
	var gain: float = STYLE.laser_warning_gain
	if gain <= 0.0: return
	var axis := Vector2.DOWN if size.y >= size.x else Vector2.RIGHT
	var cross := axis.orthogonal()
	var half := maxf(size.x,size.y)*0.5
	var a := -axis*half
	var b := axis*half
	var cyan := Color(0.40,0.89,1.0)
	var power := gain*(0.28+charge*0.72)
	canvas.draw_line(a,b,Color(cyan,power*0.06),5.0,true)
	canvas.draw_line(a,b,Color(cyan,power*0.52),0.75,true)
	# Two short filaments converge into the existing emitter lenses.
	for direction in [-1.0,1.0]:
		var anchor: Vector2 = axis*half*direction-axis*direction*12.0
		var inward: Vector2 = -axis*direction
		var length := 12.0+charge*19.0
		var gap := 4.0+(1.0-charge)*8.0
		for side in [-1.0,1.0]:
			var start: Vector2 = anchor+cross*side*gap
			var end: Vector2 = anchor+inward*length+cross*side*1.5
			canvas.draw_line(start,end,Color(cyan,power*0.10),3.0,true)
			canvas.draw_line(start,end,Color(cyan,power*0.82),0.8,true)
		var glint := 0.75+0.25*sin(clock*18.0)
		canvas.draw_line(anchor-cross*3.0,anchor+cross*3.0,Color(0.84,0.98,1.0,power*glint),1.2,true)

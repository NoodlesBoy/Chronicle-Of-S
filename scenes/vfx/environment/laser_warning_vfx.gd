extends RefCounted
const STYLE := preload("res://assets/vfx/world/polished_world.tres")

static func progress(at: float, on: float, off: float, warning: float) -> float:
	if warning <= 0.0: return 0.0
	var total := maxf(0.5,on+off)
	var t := fposmod(at,total)
	var start := maxf(on,total-warning)
	if t < start or t < on or start >= total: return 0.0
	return clampf((t-start)/(total-start),0.0,1.0)

static func charge_geometry(size: Vector2, charge: float) -> Dictionary:
	charge = clampf(charge,0.0,1.0)
	var axis := Vector2.DOWN if size.y >= size.x else Vector2.RIGHT
	var cross := axis.orthogonal()
	var half := maxf(size.x,size.y)*0.5
	var half_cross := minf(size.x,size.y)*0.5
	var inset := minf(12.0,half*0.2)
	var reach := minf(12.0+charge*19.0,(half-inset)*0.9)
	var gap := minf(4.0+(1.0-charge)*8.0,half_cross*0.75)
	var anchors := PackedVector2Array()
	var filaments: Array[PackedVector2Array] = []
	var ticks: Array[Dictionary] = []
	for direction in [-1.0,1.0]:
		var anchor: Vector2 = axis*(half-inset)*direction
		anchors.append(anchor)
		for side in [-1.0,1.0]:
			filaments.append(PackedVector2Array([anchor+cross*side*gap,anchor-axis*direction*reach+cross*side*minf(1.5,gap*0.35)]))
		if half < 18.0: continue
		for i in 3:
			var travel := clampf(charge*1.35-float(i)*0.22,0.0,1.0)
			if travel <= 0.0 or travel >= 1.0: continue
			var at: Vector2 = axis*direction*lerpf(half-inset,0.0,travel)
			var width := minf(1.8,half_cross*0.45)
			ticks.append({"points":PackedVector2Array([at-cross*width,at+cross*width]),"alpha":sin(travel*PI)*0.52})
	return {"axis":axis,"cross":cross,"half":half,"glint_width":minf(3.0,half_cross*0.8),"anchors":anchors,"filaments":filaments,"ticks":ticks}

static func draw_warning(canvas: CanvasItem, size: Vector2, charge: float, clock: float) -> void:
	var gain: float = STYLE.laser_warning_gain
	if gain <= 0.0: return
	var shape := charge_geometry(size,charge)
	var axis: Vector2 = shape.axis
	var cross: Vector2 = shape.cross
	var cyan := Color(0.40,0.89,1.0)
	var power := gain*(0.28+charge*0.72)
	canvas.draw_line(-axis*shape.half,axis*shape.half,Color(cyan,power*0.06),minf(5.0,minf(size.x,size.y)*0.6),true)
	canvas.draw_line(-axis*shape.half,axis*shape.half,Color(cyan,power*0.52),0.75,true)
	for tick in shape.ticks:
		canvas.draw_line(tick.points[0],tick.points[1],Color(0.78,0.96,1.0,power*tick.alpha),0.9,true)
	for points in shape.filaments:
		canvas.draw_line(points[0],points[1],Color(cyan,power*0.10),minf(3.0,minf(size.x,size.y)*0.35),true)
		canvas.draw_line(points[0],points[1],Color(cyan,power*0.82),0.8,true)
	var glint := 0.75+0.25*sin(clock*18.0)
	for anchor in shape.anchors:
		canvas.draw_line(anchor-cross*shape.glint_width,anchor+cross*shape.glint_width,Color(0.84,0.98,1.0,power*glint),1.2,true)

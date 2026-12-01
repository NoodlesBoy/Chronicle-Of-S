extends RefCounted
const Brush := preload("res://scenes/vfx/brush_stroke.gd")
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
	var reach := minf(16.0+charge*25.0,(half-inset)*0.9)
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
	var amber := Color(1.0, 0.69, 0.33)
	var power := gain*(0.47+charge*0.70)
	canvas.draw_line(-axis*shape.half,axis*shape.half,Color(amber,power*0.06),minf(5.0,minf(size.x,size.y)*0.6),true)
	canvas.draw_line(-axis*shape.half,axis*shape.half,Color(amber,power*0.52),0.75,true)
	for tick in shape.ticks:
		canvas.draw_line(tick.points[0],tick.points[1],Color(0.78,0.96,1.0,power*tick.alpha),0.9,true)
	for i in shape.anchors.size():
		var outward := -axis if i == 0 else axis
		var anchor: Vector2 = shape.anchors[i]
		var beat := fposmod(clock * 4.5 + i * 0.14, 1.0)
		var frame := mini(3, floori(beat * 4.0))
		var reach := minf(25.0, float(shape.half) * 0.72)
		var height := minf(41.0, minf(size.x, size.y) * 1.85)
		var surge := power * (1.0 - smoothstep(0.72, 1.0, beat) * 0.64)
		Brush.charge_arc(canvas, anchor + outward * 1.5, outward, reach, height, amber, surge * 1.22, frame)
		canvas.draw_line(anchor - cross * shape.glint_width, anchor + cross * shape.glint_width,
			Color(1.0, 0.88, 0.69, surge), 1.2, true)

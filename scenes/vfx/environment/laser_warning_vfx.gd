extends RefCounted
const Brush := preload("res://scenes/vfx/brush_stroke.gd")
const STYLE := preload("res://assets/vfx/world/polished_world.tres")
const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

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
		for i in 2:
			var travel := (charge - 0.16 - float(i) * 0.19) / 0.62
			if travel <= 0.0 or travel >= 1.0: continue
			var distance := (half - inset) * travel
			var inward: Vector2 = -axis * direction
			var head := anchor + inward * distance
			var tail := head - inward * minf(distance, minf(26.0, half * 0.26))
			var strength := smoothstep(0.0, 0.14, travel) * (1.0 - smoothstep(0.75, 1.0, travel))
			ticks.append({"points": PackedVector2Array([tail, head]), "alpha": strength})
	return {"axis":axis,"cross":cross,"half":half,"glint_width":minf(3.0,half_cross*0.8),"anchors":anchors,"filaments":filaments,"ticks":ticks}

static func draw_warning(canvas: CanvasItem, size: Vector2, charge: float, clock: float) -> void:
	var gain: float = STYLE.laser_warning_gain
	if gain <= 0.0: return
	var shape := charge_geometry(size,charge)
	var axis: Vector2 = shape.axis
	var cross: Vector2 = shape.cross
	var amber := Color(1.0, 0.69, 0.33)
	var power := gain*(0.47+charge*0.70)
	var half: float = shape.half
	var p_from: Vector2 = -axis * half
	var p_to: Vector2 = axis * half
	var pulse_w := 0.76 + 0.24 * sin(clock * 14.0)
	ART.draw_energy_beam(canvas, p_from, p_to, lerpf(3.5, 9.5, charge), amber, power * pulse_w * 0.48)
	for tick in shape.ticks:
		var tail: Vector2 = tick.points[0]
		var head: Vector2 = tick.points[1]
		var alpha: float = power * tick.alpha
		ART.draw_energy_beam(canvas, tail, head, 6.5, Color(1.0, 0.88, 0.62), alpha * 0.88)
	for i in shape.anchors.size():
		var outward := -axis if i == 0 else axis
		var anchor: Vector2 = shape.anchors[i]
		var beat := fposmod(clock * 4.5 + i * 0.14, 1.0)
		var frame := mini(3, floori(beat * 4.0))
		var reach := minf(25.0, float(shape.half) * 0.72)
		var height := minf(41.0, minf(size.x, size.y) * 1.85)
		var surge := power * lerpf(0.63, 1.0, smoothstep(0.32, 0.93, charge)) * (1.0 - smoothstep(0.66, 1.0, beat) * 0.61)
		Brush.charge_arc(canvas, anchor + outward * 1.5, outward, reach, height, amber, surge * 1.22, frame)
		ART.draw_optical_flare(canvas, anchor, Vector2(shape.glint_width * 6.5, shape.glint_width * 3.0), cross.angle(), Color(1.0, 0.88, 0.69), surge * 0.85)

extends RefCounted
const Brush := preload("res://scenes/vfx/brush_stroke.gd")
const STYLE := preload("res://assets/vfx/world/polished_world.tres")

static func filaments(size: Vector2, clock: float) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var axis := Vector2.DOWN if size.y >= size.x else Vector2.RIGHT
	var cross := axis.orthogonal()
	var half := maxf(size.x,size.y)*0.5
	var span := minf(34.0,half*0.42)
	for direction in [-1.0,1.0]:
		var inward: Vector2 = -axis*direction
		var anchor: Vector2 = axis*(half-minf(10.0,half*0.2))*direction
		for i in 3:
			var side := -1.0 if i%2 == 0 else 1.0
			var flicker := 0.8+0.2*sin(clock*13.0+float(i)*2.3+direction)
			var reach := span*(0.60+float(i)*0.16)*flicker
			result.append(PackedVector2Array([
				anchor+inward*1.5,
				anchor+inward*reach*0.28+cross*side*2.8,
				anchor+inward*reach*0.63+cross*side*(5.0+float(i)*2.0),
				anchor+inward*reach+cross*side*(9.0+float(i)*2.0)
			]))
	return result

static func draw_contacts(canvas: CanvasItem,size: Vector2,clock: float,tint: Color) -> void:
	var gain: float = STYLE.laser_contact_gain
	if gain <= 0.0: return
	var axis := Vector2.DOWN if size.y >= size.x else Vector2.RIGHT
	var paths := filaments(size, clock)
	var reach := minf(maxf(size.x, size.y) * 0.19, 30.0)
	var span := minf(size.x, size.y) * 1.74
	for i in 2:
		var outward := -axis if i == 0 else axis
		var anchor := paths[i * 3][0] + outward * 1.5
		var pulse := 0.94 + 0.06 * sin(clock * 16.0 + i * 2.1)
		Brush.flare(canvas, anchor, outward, reach * pulse, span * pulse,
			tint, gain * pulse * 1.48)

static func draw_cooldown(canvas: CanvasItem, size: Vector2, elapsed: float, tint: Color) -> void:
	var gain: float = (1.0 - smoothstep(0.0, 0.18, elapsed)) * STYLE.laser_contact_gain
	if gain <= 0.0:
		return
	var axis := Vector2.DOWN if size.y >= size.x else Vector2.RIGHT
	var half := maxf(size.x, size.y) * 0.5
	for i in 2:
		var outward := axis if i == 0 else -axis
		var anchor := outward * (half - minf(10.0, half * 0.2))
		Brush.flare(canvas, anchor, outward, minf(half * 0.30, 17.0), 15.0, tint, gain * 1.35)

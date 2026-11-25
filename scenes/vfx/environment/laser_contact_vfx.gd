extends RefCounted
const STYLE := preload("res://assets/vfx/world/polished_world.tres")

static func filaments(size: Vector2, clock: float) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var axis := Vector2.DOWN if size.y >= size.x else Vector2.RIGHT
	var cross := axis.orthogonal()
	var half := maxf(size.x,size.y)*0.5
	var span := minf(24.0,half*0.32)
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
	var index := 0
	for pts in filaments(size,clock):
		var pulse := 0.75+0.25*sin(clock*19.0+float(index)*1.8)
		var previous: Vector2 = pts[0]
		for segment in range(1,9):
			var t := float(segment)/8.0
			var point: Vector2 = pts[0].bezier_interpolate(pts[1],pts[2],pts[3],t)
			var fade := (1.0-t*0.78)*gain*pulse
			canvas.draw_line(previous,point,Color(tint,fade*0.07),lerpf(3.2,1.4,t),true)
			canvas.draw_line(previous,point,Color(0.79,0.96,1.0,fade*0.8),lerpf(1.0,0.25,t),true)
			previous = point
		index += 1

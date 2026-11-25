extends Node2D
## Accepted launch only. Open strokes leave the sprite and route visible.
@export var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
@export var enabled := true
var events: Array[Dictionary] = []
var launches := 0
var last_air := false
var _actor: CharacterBody2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	top_level = true
	global_position = Vector2.ZERO
	z_index = -1
	_actor = get_parent() as CharacterBody2D
	var ink := CanvasItemMaterial.new()
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	ink.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = ink
	set_process(false)

func play_jump(air: bool = false) -> void:
	if not enabled or get_tree().paused or not is_instance_valid(_actor) or _actor.is_dead: return
	var strength: float = style.air_jump_gain if air else style.jump_gain
	if strength <= 0.0: return
	if events.size() >= 4: events.pop_front()
	events.append({"at":_actor.global_position+Vector2(0,55.625),"air":air,"age":0.0,"life":0.30 if air else 0.22,"gain":strength})
	launches += 1; last_air = air
	set_process(true); queue_redraw()

func reset_feedback() -> void:
	events.clear(); set_process(false); queue_redraw()

func _process(dt: float) -> void:
	if not enabled or not is_instance_valid(_actor) or _actor.is_dead:
		reset_feedback(); return
	for i in range(events.size()-1,-1,-1):
		events[i].age += dt
		if events[i].age >= events[i].life: events.remove_at(i)
	if events.is_empty(): set_process(false)
	queue_redraw()

func _stroke(points: PackedVector2Array, width: float, fade: float, origin: Vector2) -> void:
	if points.size() < 2 or fade <= 0.0: return
	width *= clampf(style.jump_stroke_width,0.65,1.4)
	# A subpixel reveal/erase can fold its ribbon; wait for a drawable span.
	if points[0].distance_to(points[points.size()-1]) < width*2.0: return
	# Build/triangulate local offsets, then place them once; large maps stay precise.
	draw_set_transform(origin)
	# One narrow halo and a tapered solid brush, with no filled disc at the feet.
	draw_polyline(points,Color(0.42,0.85,1.0,fade*0.07),width*2.4,true)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in points.size():
		var tangent := points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
		var normal := tangent.normalized().orthogonal()
		var u := float(i)/float(points.size()-1)
		var radius := maxf(0.04,pow(sin(u*PI),0.65)*width*0.5)
		left.append(points[i]+normal*radius)
		right.append(points[i]-normal*radius)
	right.reverse()
	left.append_array(right)
	draw_colored_polygon(left,Color(0.78,0.96,1.0,fade*0.86))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not enabled: return
	var size_gain: float = clampf(style.jump_size,0.5,1.8)
	for event in events:
		var t: float = clampf(event.age/event.life,0.0,1.0)
		var fade: float = (1.0-smoothstep(0.12,1.0,t))*event.gain
		var at: Vector2 = to_local(event.at)
		var head := clampf(t/0.24,0.0,1.0)
		var tail := smoothstep(0.38,1.0,t)
		if head <= tail: continue
		if event.air:
			for band in 2:
				var points := PackedVector2Array()
				for i in 17:
					var u := lerpf(tail,head,float(i)/16.0)
					var angle := lerpf(0.08,0.92,u)*PI
					points.append(Vector2(cos(angle)*(18.0+t*19.0+band*3.0),sin(angle)*(5.0+band*2.0)+band*5.0+t*4.0)*size_gain)
				_stroke(points,(1.9 if band == 0 else 1.1)*size_gain,fade*(1.0 if band == 0 else 0.48),at)
		else:
			for side in [-1.0,1.0]:
				var points := PackedVector2Array()
				for i in 13:
					var u := lerpf(tail,head,float(i)/12.0)
					points.append(Vector2(side*(3.0+u*28.0+t*10.0),-1.0-sin(u*PI)*5.0+u*3.0+t*3.0)*size_gain)
				_stroke(points,1.65*size_gain,fade*0.85,at)

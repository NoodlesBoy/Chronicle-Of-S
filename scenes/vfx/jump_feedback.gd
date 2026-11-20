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

func _draw() -> void:
	if not enabled: return
	var size_gain: float = clampf(style.jump_size,0.5,1.8)
	for event in events:
		var t: float = clampf(event.age/event.life,0.0,1.0)
		var fade: float = (1.0-smoothstep(0.12,1.0,t))*event.gain
		var at: Vector2 = to_local(event.at)
		if event.air:
			for band in 2:
				var points := PackedVector2Array()
				for i in 13:
					var angle := float(i)/12.0*PI
					points.append(at+Vector2(cos(angle)*(16.0+t*22.0),sin(angle)*(4.0+float(band)*3.0)+float(band)*5.0+t*5.0)*size_gain)
				draw_polyline(points,Color(0.42,0.85,1.0,fade*0.10),3.0,true)
				draw_polyline(points,Color(0.72,0.96,1.0,fade*(0.75 if band == 0 else 0.35)),0.9,true)
		else:
			for side in [-1.0,1.0]:
				var points := PackedVector2Array([at+Vector2(side*(5.0+t*8.0),-2.0-t*10.0)*size_gain,at+Vector2(side*(10.0+t*11.0),1.0-t*3.0)*size_gain,at+Vector2(side*(18.0+t*13.0),2.0+t*2.0)*size_gain])
				draw_polyline(points,Color(0.42,0.85,1.0,fade*0.08),3.0,true)
				draw_polyline(points,Color(0.78,0.96,1.0,fade*0.65),0.8,true)

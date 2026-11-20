extends Node2D
## Finite edge accents; never owns gameplay state or fills the actor silhouette.
var kind := "door"
var extent := Vector2(40,180)
var gain := 0.5
var age := 0.0
var lifetime := 0.6
var tint := Color(0.52,0.88,1.0)

static func spawn(parent: Node, at: Vector2, cue: String, dimensions := Vector2(40,180)) -> Node2D:
	if parent == null or not parent.is_inside_tree() or Engine.is_editor_hint(): return null
	if parent.get_tree().get_nodes_in_group("interaction_vfx").size() >= 24: return null
	var profile: Resource = load("res://assets/vfx/world/polished_world.tres")
	var strength := 0.0
	match cue:
		"door": strength = profile.door_gain
		"boss_hit": strength = profile.boss_hit_gain
		"boss_phase": strength = profile.boss_phase_gain
		"boss_defeat": strength = profile.boss_defeat_gain
	if strength <= 0.0: return null
	var fx := Node2D.new()
	fx.set_script(load("res://scenes/vfx/event_vfx.gd"))
	fx.kind = cue
	fx.extent = dimensions.abs().clamp(Vector2(20,20),Vector2(260,550))
	fx.gain = strength
	fx.name = "VFX_"+cue
	parent.add_child(fx)
	fx.global_position = at
	return fx

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("interaction_vfx")
	add_to_group("world_vfx_transients")
	z_index = 55
	var ink := CanvasItemMaterial.new()
	ink.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = ink
	match kind:
		"boss_hit": lifetime = 0.18
		"boss_phase": lifetime = 0.7
		"boss_defeat": lifetime = 0.8
	queue_redraw()

func _process(dt: float) -> void:
	age += dt
	if age >= lifetime:
		queue_free()
		return
	queue_redraw()

func _line(a: Vector2, b: Vector2, alpha: float, width := 0.8) -> void:
	draw_line(a,b,Color(tint,alpha*gain*0.07),width+3.5,true)
	draw_line(a,b,Color(tint,alpha*gain),width,true)

func _draw() -> void:
	var t := clampf(age/lifetime,0.0,1.0)
	var fade := 1.0-smoothstep(0.12,1.0,t)
	if kind == "door":
		var half := extent*0.5
		var spread := sin(t*PI)*7.0
		var corner := minf(22.0,extent.y*0.12)
		for x in [-1.0,1.0]:
			for y in [-1.0,1.0]:
				var at := Vector2(x*(half.x+spread),y*half.y)
				_line(at,at+Vector2(-x*10.0,0),fade*0.75)
				_line(at,at+Vector2(0,-y*corner),fade*0.75)
		_line(Vector2(0,-half.y),Vector2(0,half.y),exp(-t*18.0)*0.35)
		for i in 6:
			var side := -1.0 if i%2 == 0 else 1.0
			var at := Vector2(side*(half.x+6.0+t*18.0),((float(i)/5.0)-0.5)*extent.y*0.7-t*9.0)
			_line(at,at+Vector2(side*(1.0-t)*3.0,-2.0),fade*0.6,0.6)
	elif kind == "boss_hit":
		for i in 3:
			var angle := float(i)*2.25+0.3
			var axis := Vector2(cos(angle),sin(angle))
			var at := axis*extent*0.46+axis*t*9.0
			var points := PackedVector2Array([at,at+axis*3.0+axis.orthogonal()*2.0,at+axis*6.0])
			draw_polyline(points,Color(tint,fade*gain),0.65,true)
	else:
		var radius := 0.65+t*0.4 if kind == "boss_phase" else 1.0-t*0.55
		for side in 2:
			var points := PackedVector2Array()
			for i in 13:
				var angle := float(side)*PI-0.65+float(i)/12.0*0.85+t*0.22
				points.append(Vector2(cos(angle),sin(angle))*extent*radius)
			draw_polyline(points,Color(tint,fade*gain*0.06),4.0,true)
			draw_polyline(points,Color(tint,fade*gain*0.8),0.8,true)
		for i in 5:
			var seed := fmod(float(i)*0.618034,1.0)
			var at := Vector2((seed-0.5)*extent.x*1.2,-extent.y*0.15-t*(16.0+seed*22.0))
			_line(at,at+Vector2(1,-3)*(1.0-t),fade*0.7,0.6)

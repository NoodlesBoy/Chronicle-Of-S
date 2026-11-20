extends Node2D
## Small finite accent shared by equipment and cyborg shutdown; no gameplay state.
var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
var kind := "death"
var age := 0.0
var lifetime := 0.65
var direction := Vector2.RIGHT
var gain := 1.0
var _snapshot: Sprite2D

static func spawn(parent: Node, at: Vector2, cue: String, aim := Vector2.RIGHT) -> Node2D:
	var fx := Node2D.new()
	fx.set_script(load("res://scenes/vfx/transient_cue.gd"))
	fx.kind = cue
	fx.direction = aim
	fx.name = "VFX_" + cue
	parent.add_child(fx)
	fx.global_position = at
	return fx

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("world_vfx_transients")
	z_index = 45
	if kind == "death":
		add_to_group("cyborg_shutdowns")
		gain = style.death_gain
	else:
		lifetime = 0.8
		gain = style.checkpoint_gain if kind == "checkpoint" else style.skill_gain

func take_snapshot(sprite: AnimatedSprite2D) -> void:
	_snapshot = Sprite2D.new()
	_snapshot.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	_snapshot.flip_h = sprite.flip_h
	_snapshot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_snapshot)
	_snapshot.global_transform = sprite.global_transform

func _process(dt: float) -> void:
	age += dt
	if age >= lifetime:
		queue_free()
		return
	if _snapshot != null:
		_snapshot.position += Vector2(direction.x * 24.0, 36.0 * age) * dt
		_snapshot.rotation += direction.x * dt * 1.3
		_snapshot.modulate = Color(0.45, 0.7, 0.78, (1.0 - smoothstep(0.0, 0.28, age)) * 0.7)
	queue_redraw()

func _glint(at: Vector2, axis: Vector2, size: float, tint: Color) -> void:
	draw_line(at-axis*size, at+axis*size, Color(tint,tint.a*0.10), 3.2, true)
	draw_line(at-axis*size, at+axis*size, tint, 0.7, true)

func _draw() -> void:
	if gain <= 0.0: return
	var t := clampf(age / lifetime, 0.0, 1.0)
	var fade := (1.0 - smoothstep(0.12,1.0,t)) * gain
	if kind == "death":
		var core := exp(-age * 28.0) * gain
		_glint(Vector2.ZERO, Vector2(1,-0.2), 15.0, Color(0.65,0.95,1.0,core))
		for i in style.metal_fragments:
			var velocity := Vector2(cos(i*2.4)*54.0+direction.x*22.0,-45.0-float(i%3)*16.0)
			var at := velocity*age + Vector2(0,100.0*age*age)
			var axis := Vector2.RIGHT.rotated(age*(2.0+float(i))+float(i))
			var normal := axis.orthogonal()
			var size := 2.6*(1.0-t*0.6)
			draw_colored_polygon(PackedVector2Array([at-axis*size,at+axis*size,at+normal*1.1]),Color(0.52,0.7,0.78,fade))
			if i < 3 and age < 0.20:
				var tip := at + Vector2(7,-5).rotated(i*2.0)
				draw_polyline(PackedVector2Array([at,at+Vector2(2,-3),at+Vector2(4,-1),tip]),Color(0.6,0.94,1.0,fade*0.65),0.6,true)
	elif kind == "checkpoint":
		for i in 7:
			var seed := fmod(float(i)*0.618034,1.0)
			var rise := clampf((t-float(i%3)*0.06)/0.85,0.0,1.0)
			var at := Vector2((seed-0.5)*42.0+sin(t*4.0+float(i))*3.0,-rise*(26.0+seed*32.0))
			var ink := Color(1.0,0.85+seed*0.10,0.52,fade*sin(rise*PI)*0.75)
			_glint(at,Vector2(0.12,-1).normalized(),1.1+seed,ink)
	else:
		# Unequal curved filaments converge into the core, without a circular ring.
		for i in 3:
			var angle := float(i)*2.4+0.4
			var axis := Vector2(cos(angle),sin(angle)*0.7)
			var points := PackedVector2Array()
			for j in 9:
				var u := float(j)/8.0
				var radius := lerpf(38.0+float(i)*7.0,3.0,t)*(1.0-u)
				points.append(axis*radius + axis.orthogonal()*sin(u*PI)*(1.0-t)*7.0)
			draw_polyline(points,Color(0.4,0.87,1.0,fade*0.08),3.5,true)
			draw_polyline(points,Color(0.65,0.96,1.0,fade*0.48),0.65,true)
		_glint(Vector2.ZERO,Vector2(0.98,-0.16),5.0*(1.0-t),Color(0.72,0.98,1.0,fade*0.65))

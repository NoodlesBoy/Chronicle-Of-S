extends Node2D
## Finite edge accents; never owns gameplay state or fills the actor silhouette.
var kind := "door"
var extent := Vector2(40,180)
var gain := 0.5
var age := 0.0
var lifetime := 0.6
var direction := Vector2.RIGHT
var variant := "boss"
const BOSS_ART := preload("res://scenes/vfx/boss_contact_art.gd")
const WORLD_PROFILE := preload("res://assets/vfx/world/polished_world.tres")
static var _shared_add_mat: CanvasItemMaterial
static var _self_script: Script
var attack_step := 1
var armor_extent := Vector2(64,100)
var armor_gain := 0.65
var contact_size := 1.0
var follow_ref: WeakRef
var follow_point := Vector2.ZERO
var tint := Color(0.52,0.88,1.0)

static func _get_shared_add_mat() -> CanvasItemMaterial:
	if _shared_add_mat == null:
		_shared_add_mat = CanvasItemMaterial.new()
		_shared_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_shared_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _shared_add_mat

static func spawn(parent: Node, at: Vector2, cue: String, dimensions := Vector2(40,180), aim := Vector2.RIGHT, actor_variant := "boss") -> Node2D:
	if parent == null or not parent.is_inside_tree() or Engine.is_editor_hint(): return null
	if parent.get_tree().get_nodes_in_group("interaction_vfx").size() >= 24: return null
	var profile: Resource = WORLD_PROFILE
	var strength := 0.0
	match cue:
		"enemy_hit": strength = profile.enemy_hit_gain
		"enemy_defeat": strength = profile.enemy_defeat_gain
		"enemy_attack": strength = profile.enemy_attack_gain
		"boss_attack": strength = profile.boss_attack_gain
		"door": strength = profile.door_gain
		"boss_hit": strength = profile.boss_hit_gain
		"boss_phase": strength = profile.boss_phase_gain
		"boss_defeat": strength = profile.boss_defeat_gain
	if strength <= 0.0: return null
	if _self_script == null:
		_self_script = load("res://scenes/vfx/event_vfx.gd")
	var fx := Node2D.new()
	fx.set_script(_self_script)
	fx.direction = aim.normalized() if aim.length_squared() > 0.001 else Vector2.RIGHT
	fx.variant = actor_variant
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
	material = _get_shared_add_mat()
	match kind:
		"enemy_hit": lifetime = 0.16
		"enemy_defeat": lifetime = 0.48
		"enemy_attack", "boss_attack": lifetime = 0.2
		"boss_hit": lifetime = 0.18
		"boss_phase": lifetime = 0.7
		"boss_defeat": lifetime = 0.8
	queue_redraw()

func _process(dt: float) -> void:
	age += dt
	if follow_ref != null:
		var shape := follow_ref.get_ref() as Node2D
		if not is_instance_valid(shape) or not shape.is_inside_tree(): queue_free(); return
		var next := shape.to_global(follow_point)
		if next.distance_to(global_position) > 220.0: queue_free(); return
		global_position = next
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
	elif kind == "boss_contact":
		BOSS_ART.draw_contact(self)
	elif kind in ["boss_hit", "enemy_hit"]:
		_draw_contact(t, fade)
	elif kind == "boss_attack":
		BOSS_ART.draw_weapon(self)
	elif kind == "enemy_attack":
		for side in [-1.0, 1.0]:
			var head: Vector2 = direction*(10.0+t*extent.x*0.45)+direction.orthogonal()*side*7.0
			_line(head-direction*(1.0-t)*18.0, head, fade*0.75, 1.0)
	elif kind == "enemy_defeat":
		_draw_shutdown(t, fade)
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

func _draw_contact(t: float, fade: float) -> void:
	# Asymmetric contact filaments, with open space across the actor silhouette.
	var size := minf(extent.x, 75.0) / 28.0
	for i in 3:
		var side := -1.0 if i % 2 == 0 else 1.0
		var axis := direction.rotated(side*(0.45+float(i)*0.55))
		var at := axis*(5.0+t*8.0)*size
		var bend := axis.orthogonal()*side*2.1*size
		var points := PackedVector2Array([at, at+axis*4.0*size+bend, at+axis*7.0*size-bend*0.3, at+axis*11.0*size])
		draw_polyline(points, Color(tint, fade*gain*0.12), 3.5, true)
		draw_polyline(points, Color(0.87,0.98,1.0,fade*gain), 0.85, true)

func _draw_shutdown(t: float, fade: float) -> void:
	var size := extent.x/28.0
	var count := 4 if variant == "scrap_mite" else 5
	for i in count:
		var axis := Vector2.from_angle(-2.7+float(i)*0.69)
		var travel := 12.0+float(i%3)*7.0
		var at := axis*travel*t*size+Vector2(0,t*t*24.0*size)
		var edge := Vector2(2.5,0).rotated(t*float(i+2))*(1.0-t*0.6)*size
		var chip := PackedVector2Array([at-edge,at+edge,at+edge.orthogonal()*0.55])
		draw_colored_polygon(chip, Color(0.55,0.73,0.8,fade*gain*0.8))
		if t < 0.45:
			_line(at,at-axis*(1.0-t)*6.0*size,fade*0.7,0.7)

func upgrade_boss_contact(shape: CollisionShape2D, at: Vector2, aim: Vector2, step: int, role: String) -> void:
	var profile: Resource = load("res://assets/vfx/world/polished_world.tres")
	kind = "boss_contact"; attack_step = clampi(step,1,3); variant = role
	direction = aim; age = 0.0
	lifetime = clampf(float(profile.boss_contact_duration),0.18,0.38)
	contact_size = clampf(float(profile.boss_contact_size),0.65,1.4)
	armor_gain = clampf(float(profile.boss_armor_gain),0.0,1.0)
	global_position = at; follow_ref = weakref(shape); follow_point = shape.to_local(at)
	armor_extent = (shape.shape.get_rect().size*shape.global_scale.abs()).clamp(Vector2(24,24),Vector2(200,280))
	queue_redraw()

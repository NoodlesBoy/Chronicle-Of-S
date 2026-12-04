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
const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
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
		ART.draw_optical_flare(self, Vector2.ZERO, Vector2(extent.x * 2.2, extent.y * 1.15), PI * 0.5, tint, fade * gain * 0.72)
		ART.draw_energy_beam(self, Vector2(0.0, -half.y), Vector2(0.0, half.y), 22.0 * (1.0 - t * 0.5), Color(0.75, 0.96, 1.0), exp(-t * 9.0) * gain * 0.9)
		ART.draw_lightning_arc(self, Vector2(-half.x, -half.y * 0.4), Vector2(half.x, half.y * 0.4), 34.0, tint, fade * gain * 0.68, int(t * 24.0))
	elif kind == "boss_contact":
		BOSS_ART.draw_contact(self)
	elif kind in ["boss_hit", "enemy_hit"]:
		_draw_contact(t, fade)
	elif kind == "boss_attack":
		BOSS_ART.draw_weapon(self)
	elif kind == "enemy_attack":
		ART.draw_approved_cell(self, Vector2.ZERO, direction, extent.x * (0.95 + t * 0.55), extent.y * 1.15, 0, tint, fade * gain * 0.85)
		ART.draw_optical_flare(self, direction * 8.0, Vector2(46.0, 22.0), direction.angle(), Color(0.80, 0.97, 1.0), fade * gain * 0.75)
	elif kind == "enemy_defeat":
		_draw_shutdown(t, fade)
	else:
		var ring_r := maxf(extent.x, extent.y) * (0.55 + t * 0.55 if kind == "boss_phase" else 0.95 - t * 0.35)
		ART.draw_emp_ring(self, Vector2.ZERO, ring_r, t * 2.4, tint, fade * gain * 0.88)
		ART.draw_parry_star(self, Vector2.ZERO, ring_r * 1.8, t * 0.8, Color(0.88, 0.98, 1.0), fade * gain * 0.72)

func _draw_contact(t: float, fade: float) -> void:
	var size := minf(extent.x, 75.0) / 28.0
	ART.draw_muzzle_blast(self, Vector2.ZERO, direction, 54.0 * size * (0.75 + t * 0.45), 42.0 * size, Color(0.88, 0.97, 1.0), fade * gain * 0.92)
	ART.draw_parry_star(self, Vector2.ZERO, 44.0 * size * (0.8 + t * 0.3), direction.angle() + 0.28, tint.lightened(0.35), fade * gain * 0.82)

func _draw_shutdown(t: float, fade: float) -> void:
	var size := extent.x/28.0
	ART.draw_emp_ring(self, Vector2.ZERO, (18.0 + t * 34.0) * size, t * 3.1, Color(0.55, 0.94, 1.0), fade * gain * 0.90)
	ART.draw_muzzle_blast(self, Vector2.ZERO, Vector2.UP, 48.0 * size * (0.65 + t * 0.5), 44.0 * size, Color(1.0, 0.82, 0.46), (1.0 - t) * gain * 0.85)
	ART.draw_approved_cell(self, Vector2(0.0, -t * 14.0 * size), Vector2.RIGHT, 52.0 * size * (0.7 + t * 0.5), 38.0 * size, 2, Color(0.75, 0.86, 0.94), fade * gain * 0.65, true)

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

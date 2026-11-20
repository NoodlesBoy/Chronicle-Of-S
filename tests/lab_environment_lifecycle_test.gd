extends SceneTree
class ProbeActor extends CharacterBody2D:
	signal respawned
	var is_dead := false
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var packed = load("res://scenes/vfx/environment/lab_atmosphere.tscn")
	var pack = packed.instantiate()
	world.add_child(pack)
	pack.set_process(false)
	var water = pack.get_node("Water")
	water.set_process(false)
	water.set_physics_process(false)
	check(water.z_index <= 0, "Pipe and ripples must render behind Sam while remaining above earlier R02 terrain")
	# Portability regression: GLSL pow has undefined negative bases, even with exponent 2.
	var shader = load("res://scenes/vfx/environment/lab_mist.gdshader")
	check(not shader.code.contains("pow((UV.y"), "Mist bands must not square signed offsets with undefined GLSL pow")
	pack.style = null
	pack._process(0.02)
	check(pack.style != null and pack.clock > 0.0, "Clearing the profile restores defaults and continues the complete atmosphere")
	var actor := ProbeActor.new()
	var body := CollisionShape2D.new()
	body.name = "CollisionShape2D"
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(20,40)
	body.shape = rectangle
	actor.add_child(body)
	world.add_child(actor)
	actor.global_position = water.to_global(Vector2(-90,-20))
	water.reset_water()
	water.observe_actor(actor,0.016)
	actor.global_position = water.to_global(Vector2(0,-20))
	actor.respawned.emit()
	water.observe_actor(actor,0.016)
	check(water.active_ripple_count() == 0, "Sub-250px nonlethal respawn into water must be silent")
	water.reset_water()
	actor.is_dead = true
	actor.global_position = water.to_global(Vector2(-90,-20))
	water.observe_actor(actor,0.016)
	actor.is_dead = false
	actor.global_position = water.to_global(Vector2(0,-20))
	water.observe_actor(actor,0.016)
	check(water.active_ripple_count() == 0, "First alive sample after death must rebind feet silently")
	actor.global_position.x -= 90
	water.observe_actor(actor,0.2)
	actor.global_position.x += 90
	water.observe_actor(actor,0.2)
	check(water.active_ripple_count() == 1, "Normal movement still splashes after respawn history reset")
	# Exercise the editor/save/reinstance path, including a preassigned shared material.
	var fixture = packed.instantiate()
	var shared := ShaderMaterial.new()
	shared.shader = shader
	fixture.get_node("DistantHaze").material = shared
	var saved := PackedScene.new()
	check(saved.pack(fixture) == OK, "Pack serialization succeeds")
	fixture.free()
	check(ResourceSaver.save(saved,"user://lab-material-isolation.tscn") == OK,"Saved material fixture")
	saved = ResourceLoader.load("user://lab-material-isolation.tscn","",ResourceLoader.CACHE_MODE_IGNORE)
	var a = saved.instantiate()
	var b = saved.instantiate()
	world.add_child(a)
	world.add_child(b)
	a.set_process(false)
	b.set_process(false)
	a.style = a.style.duplicate(true)
	a.style.haze_opacity = 0.21
	a.refresh()
	var ma: ShaderMaterial = a.get_node("DistantHaze").material
	var mb: ShaderMaterial = b.get_node("DistantHaze").material
	check(ma != mb and ma.resource_local_to_scene and mb.resource_local_to_scene,"Saved packs need instance-owned quad shader materials")
	check(not is_equal_approx(ma.get_shader_parameter("opacity"),mb.get_shader_parameter("opacity")),"One saved pack profile cannot recolor another instance")
	a.clock = 2.0
	b.clock = 8.0
	a._process(0.01)
	b._process(0.01)
	check(not is_equal_approx(ma.get_shader_parameter("clock"),mb.get_shader_parameter("clock")),"Saved instances retain independent shader clocks")
	world.queue_free()
	await process_frame
	await process_frame
	if failures == 0: print("PASS: portable mist, pipe occlusion, profile reset, short respawn/death, saved shader isolation")
	quit(1 if failures else 0)

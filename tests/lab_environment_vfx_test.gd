extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func run_checks() -> void:
	if not check(ResourceLoader.exists("res://scenes/vfx/environment/lab_atmosphere.tscn"), "R02 needs the reusable eight-layer lab atmosphere scene"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var packed = load("res://scenes/vfx/environment/lab_atmosphere.tscn")
	var pack = packed.instantiate()
	world.add_child(pack)
	pack.set_process(false)
	pack.set_physics_process(false)
	for label in ["DistantHaze", "FloorMist", "LightShafts", "BeamDust", "LED", "LEDSpill", "VentSteam", "Water"]:
		if not check(pack.has_node(label), "Missing editable Local layer: " + label): return
	var dust = pack.get_node("BeamDust")
	var steam = pack.get_node("VentSteam")
	if not check(dust.amount <= 32 and steam.amount <= 12, "Ambient GPU counts must stay bounded"): return
	var water = pack.get_node("Water")
	water.set_process(false)
	water.set_physics_process(false)
	water.reset_water()
	water._process(0.60)
	if not check(water.impact_count == 1, "One falling drip creates exactly one impact ripple"): return
	water._process(0.05)
	if not check(water.impact_count == 1, "A drip must not create repeated impacts each frame"): return
	for i in 30: water.add_ripple(float(i))
	if not check(water.active_ripple_count() <= 4, "Ripple pool is capped at four with oldest replacement"): return
	water.drips_enabled = false
	water._process(2.0)
	if not check(water.active_ripple_count() == 0, "Ripples expire instead of accumulating"): return
	# Fake actor feet allow lifecycle checks without touching player mechanics.
	var actor := CharacterBody2D.new()
	var body := CollisionShape2D.new()
	body.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(20, 40)
	body.shape = shape
	actor.add_child(body)
	world.add_child(actor)
	actor.global_position = water.to_global(Vector2(0,-20))
	water.reset_water()
	water.observe_actor(actor, 0.016)
	if not check(water.active_ripple_count() == 0, "First actor bind in water is silent"): return
	actor.global_position.x -= 100
	water.observe_actor(actor,0.2)
	actor.global_position.x += 100
	water.observe_actor(actor,0.2)
	if not check(water.active_ripple_count() == 1, "Actual puddle entry produces a small foot ripple"): return
	water.reset_water()
	actor.global_position.x += 500
	water.observe_actor(actor,0.2)
	actor.global_position.x -= 500
	water.observe_actor(actor,0.2)
	if not check(water.active_ripple_count() == 0, "Teleporting does not splash across rooms"): return
	pack.enabled = false
	pack._process(0.1)
	if not check(not pack.visible and not dust.emitting and not steam.emitting, "Master switch hides every new layer and stops emission"): return
	pack.enabled = true
	pack._process(0.01)
	pack.set_process(true)
	var clock: float = pack.clock
	paused = true
	await process_frame
	await process_frame
	paused = false
	if not check(is_equal_approx(pack.clock,clock), "Shader clock follows tree pause"): return
	var other = packed.instantiate()
	world.add_child(other)
	var old_scale: float = other.get_node("BeamDust").process_material.scale_max
	pack.style = pack.style.duplicate(true)
	pack.style.dust_size = 0.12
	pack.refresh()
	if not check(is_equal_approx(other.get_node("BeamDust").process_material.scale_max,old_scale), "Editing one pack must not mutate another particle material"): return
	var gm = root.get_node("GameManager")
	gm.set_meta("s1_color_unlocked", true)
	gm.set_meta("s1_intro_shown", true)
	set_meta("opening_start_room", "Hanoi_R02")
	var game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	await process_frame
	game.get_node("ParticlePrototype/EnvironmentOverlays").sync_room()
	var room: Node = game.current_room
	if not check(room.has_node("LabAtmosphere") and room.get_node("LabAtmosphere").position == Vector2(3120,1140), "Runtime R02 attaches the pack on its safe floor without rewriting the map"): return
	game.queue_free()
	print("PASS: eight native layers, bounded GPU/ripples, drip timing, foot entry/teleport, pause, master toggle, independent materials, R02 integration")
	world.queue_free()
	await process_frame
	await process_frame
	gm._current_bgm_key = ""
	gm._bgm_player.stop()
	gm._bgm_player.stream = null
	gm._hanoi_bgm_stream = null
	await create_timer(0.1).timeout
	await preload("res://tests/vfx_test_cleanup.gd").finish(self)

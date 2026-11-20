extends SceneTree
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok: push_error(message); quit(1)
	return ok
func run() -> void:
	if not check(ResourceLoader.exists("res://scenes/vfx/environment/environment_overlay_adapter.gd"),"Need effect-only runtime adapter without room file edits"):return
	var gm = root.get_node("GameManager")
	gm.has_crowbar = true
	gm.set_meta("s1_color_unlocked",true)
	gm.set_meta("s1_intro_shown",true)
	set_meta("opening_start_room","Hanoi_R03")
	var game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 3: await process_frame
	game.player.set_physics_process(false)
	var adapter = game.get_node("ParticlePrototype/EnvironmentOverlays")
	for room_id in ["Hanoi_R01","Hanoi_R02","Hanoi_R03"]:
		game.load_room(room_id)
		adapter.sync_room()
		await process_frame
		await process_frame
		var fx = game.current_room.get_node("EnvironmentOverlays")
		if not check(fx.get_child_count() >= (8 if room_id == "Hanoi_R01" else 3),"Effect regions cover the first three maps"):return
		if not check(fx.find_children("*","CollisionObject2D",true,false).is_empty(),"No VFX collision bodies"):return
		if not check(fx.find_children("*Fan*","",true,false).is_empty(),"Rejected fan must not exist"):return
		for zone in fx.get_children():
			if not check(zone.get_node("CeilingDust").amount <= 24 and zone.get_node("AirDraft").amount <= 24,"Bounded particles"):return
			if not check(zone.get_child_count() == 5,"Only light, two particle sources and two haze layers; no fixture geometry"):return
			zone.enabled = false
			if not check(not zone.visible and not zone.get_node("AirDraft").emitting,"Visual master shuts down emission"):return
			zone.enabled = true
		var first = fx.get_child(0)
		var second = fx.get_child(1)
		var clock: float = first.clock
		paused = true
		await process_frame
		await process_frame
		if not check(is_equal_approx(first.clock,clock),"Overlay shader/arc clock pauses with game"):return
		paused = false
		await process_frame
		await process_frame
		if not check(first.clock > clock,"Overlay resumes without a frozen clock"):return
		var before: float = second.get_node("AirDraft").process_material.initial_velocity_max
		first.style = first.style.duplicate(true)
		first.style.draft_speed = 1.8
		first.refresh()
		if not check(is_equal_approx(second.get_node("AirDraft").process_material.initial_velocity_max,before) and first.get_node("DistantHaze").material != second.get_node("DistantHaze").material,"Particle/shader materials remain instance-owned"):return
		first.style.enabled = false
		first._process(0.21)
		if not check(not first.visible and not first.get_node("CeilingDust").emitting,"Profile master stops effects live"):return
		first.style = null
		first._process(0.01)
		if not check(first.style != null and first.visible,"Cleared profile restores a usable default"):return
		if not check(get_nodes_in_group("environment_overlay_zones").size() == fx.get_child_count(),"Room changes clean old overlays"):return
	game.load_room("Hanoi_R04")
	adapter.sync_room()
	await process_frame
	await process_frame
	if not check(not game.current_room.has_node("EnvironmentOverlays") and get_nodes_in_group("environment_overlay_zones").is_empty(),"Fourth map stays untouched and has no overlay"):return
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS: VFX only in R01/R02/R03, no fan/props/collisions, bounded counts, disable and room cleanup")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self, 0)

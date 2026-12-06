extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func run_checks() -> void:
	if not check(ResourceLoader.exists("res://scenes/vfx/boss_feedback.gd"), "Bosses need a shared non-gameplay feedback observer"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var gm = root.get_node("GameManager")
	gm.defeated_bosses.clear()
	# V1.5 removed Red Centaur. Test retained bosses without restoring PIC-deleted content.
	for scene in ["res://scenes/actors/m8/m8.tscn"]:
		var boss = load(scene).instantiate()
		boss.ai_enabled = false
		world.add_child(boss)
		boss.set_physics_process(false)
		boss.set_process(false)
		var fx = boss.get_node_or_null("BossVFX")
		if not check(fx != null, "Each real actor boss installs common feedback"): return
		boss.receive_hit(1,Vector2.RIGHT,boss.global_position)
		fx._process(0.016)
		if not check(fx.counts.boss_hit == 1, "Damage signal plus polling creates one hit accent"): return
		boss.hit_invulnerability_left = 0.0
		boss.health = int(boss.maximum_health/2)+1
		boss.receive_hit(2,Vector2.RIGHT,boss.global_position)
		fx._process(0.016)
		if not check(fx.counts.boss_phase == 1, "Real boss phase increase creates one phase cue"): return
		boss.hit_invulnerability_left = 0.0
		boss.health = 1
		boss.receive_hit(3,Vector2.RIGHT,boss.global_position)
		fx._process(0.016)
		if not check(fx.counts.boss_defeat == 1, "Lethal damage/defeat signal/polling cannot duplicate victory VFX"): return
		boss.queue_free()
	await process_frame
	await process_frame
	gm.defeated_bosses.erase("r03_htc_one_m7")
	var m7 = load("res://scenes/levels/hanoi_research/r03_htc_boss_room.tscn").instantiate()
	world.add_child(m7)
	m7.set_physics_process(false)
	m7.set_process(false)
	m7._boss_active = true
	var observer = m7.get_node("BossVFX")
	m7._elapsed = 0.3
	m7._hits_left = 2
	m7.receive_hit(1,Vector2.RIGHT,Vector2(2080,500))
	observer._process(0.016)
	if not check(observer.counts.boss_hit == 1, "M7 controller without public damage signal is observed"): return
	if not check(observer.last_position.distance_to(m7.get_node("Boss").global_position) < 180.0, "Controller boss cue anchors to its body, not room origin"): return
	m7.health = 1
	m7._hits_left = 2
	if not check(not m7.receive_hit(2,Vector2.RIGHT,Vector2(2080,500)), "M7 V1.9 HIT_IFRAME rejects immediate overlapping hit"): return
	m7._iframe_timer = 0.0
	m7.receive_hit(2,Vector2.RIGHT,Vector2(2080,500))
	observer._process(0.016)
	if not check(observer.counts.boss_defeat == 1, "M7 controller defeat is finite and deduplicated"): return
	gm.defeated_bosses.erase("r03_htc_one_m7")
	m7._reset_encounter()
	m7._boss_active = true
	observer._process(0.016)
	m7._elapsed = 0.3
	m7._hits_left = 2
	m7.receive_hit(1,Vector2.RIGHT,Vector2(2080,500))
	observer._process(0.016)
	if not check(observer.counts.boss_hit == 2, "Boss respawn re-arms feedback"): return
	m7.queue_free()
	await process_frame
	await process_frame
	gm.defeated_bosses["mini_boss_1"] = true
	var mini = load("res://scenes/levels/mini_boss_1/mini_boss_1.tscn").instantiate()
	world.add_child(mini)
	mini.set_physics_process(false)
	mini.set_process(false)
	var mini_fx = mini.get_node("BossVFX")
	if not check(mini_fx.counts.boss_defeat == 0, "Loading a defeated mini-boss does not replay victory"): return
	for drone in mini.drones: drone.health = 3
	mini_fx._process(0.016)
	mini.drones[0].health = 2
	mini_fx._process(0.016)
	if not check(mini_fx.counts.boss_hit == 1 and mini_fx.last_position.length() > 100.0, "Mini-boss controller resolves a drone body anchor"): return
	for fx in get_nodes_in_group("interaction_vfx"): fx._process(2.0)
	await process_frame
	await process_frame
	if not check(get_nodes_in_group("interaction_vfx").is_empty(), "Boss accents release their resources"): return
	print("PASS: common actor/controller bosses, real damage/phase/defeat, anchors, saved state, respawn and cleanup")
	world.queue_free()
	await process_frame
	await process_frame
	await preload("res://tests/vfx_test_cleanup.gd").finish(self, 0)

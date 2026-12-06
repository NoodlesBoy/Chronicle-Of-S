extends SceneTree

func _initialize() -> void:
	run_checks.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func frames(n: int) -> void:
	for i in n: await physics_frame

func run_checks() -> void:
	var manager = root.get_node("GameManager")
	var game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(45)
	var p = game.player
	var adapter = game.get_node("ParticlePrototype")
	if not check(root.has_node("MetSys") and game.current_room_id == "Hanoi_R01", "PIC main entry, starting room and MetSys preserved"): return
	if not check(adapter.actor == p and adapter.ambient.is_inside_tree() and adapter.dash.is_inside_tree(), "P1/P5 connected to actual Sam"): return
	if not check(game.find_children("AmbientMotes", "GPUParticles2D", true, false).size() == 1, "Only one ambient emitter"): return
	manager.has_crowbar = true
	game.current_room.queue_free()
	game.current_room = null
	await process_frame
	for modal in get_nodes_in_group("gameplay_modal"):
		if modal.name != "SettingsMenu":
			if modal.has_method("close"): modal.close()
			modal.queue_free()
	paused = false
	p.menu_input_lock = 0.0
	if p.has_method("set_opening_slow_walk_mode"):
		p.set_opening_slow_walk_mode(false)
	# Exercise existing combat against a harmless real PIC monster on a controlled floor.
	var floor_body := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(2000, 40)
	col.shape = rect
	floor_body.add_child(col)
	floor_body.position = Vector2(100000, 100100)
	game.add_child(floor_body)
	p.global_position = Vector2(100000, 100024.375)
	p.fall_reset_y = 200000
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	await frames(20)
	paused = false
	p.menu_input_lock = 0.0
	if not check(p.is_on_floor(), "Physics fixture settled at %s, velocity %s" % [p.global_position, p.velocity]): return
	var c = p.combat
	var enemy = load("res://scenes/monster/patrol_bot.tscn").instantiate()
	enemy.contact_damage = 0
	game.add_child(enemy)
	enemy.set_physics_process(false)
	enemy._hits_remaining = 100
	c.reset_combat()
	for expected in [1, 2, 3]:
		p.facing = 1.0
		p.velocity = Vector2.ZERO
		enemy.global_position = p.global_position + Vector2(45, 0)
		c.start_attack()
		var wanted: String = ["clean_first", "clean_second", "clean_third"][expected-1]
		if not check(c.slash._active_stroke.variant_name == wanted, "Actual combo selects the clean profile: " + wanted): return
		var damage_before: int = enemy._hits_remaining
		# Wait real time so inherited wall-clock hit-stop can release normally.
		await create_timer(0.24 if expected < 3 else 0.45, true, false, true).timeout
		var fx = c.get_node("HitFeedback")._impact_pool
		var seen := false
		for burst in fx:
			if burst.get_parent() != null and burst.ray_count == expected:
				seen = true
		if not check(seen and enemy._hits_remaining == damage_before - 1, "Hit %d: seen=%s health=%d->%d state=%s age=%.3f paused=%s" % [expected, seen, damage_before, enemy._hits_remaining, c.current_state_name, c.attack_age, paused]): return
		await create_timer(0.16, true, false, true).timeout
	c.reset_combat()
	c._start_charged_attack()
	if not check(c.current_state_name == "CHARGED_ATTACK" and c.slash._active_stroke.live and c.slash._active_stroke.variant_name == "clean_charged", "PIC charge selects clean charge profile"): return
	c.reset_combat()
	var dust_before: int = adapter.dust_events
	Input.action_press("jump")
	await frames(3)
	Input.action_release("jump")
	await create_timer(0.75, true, false, true).timeout
	if not check(adapter.dust_events > dust_before, "P4 responds to real jump/landing"): return
	for _wait in range(60):
		if p.is_on_floor():
			break
		await frames(1)
	p.cooldown = 0.0
	manager.unlock_skill("dash")
	Input.action_press("dash")
	await frames(2)
	Input.action_release("dash")
	if not check(p.dash_left > 0.0 and adapter.dash.emitting, "P5 follows the actual dash state"): return
	await create_timer(0.40, true, false, true).timeout
	# Checkpoint P2; no new cooldown or question changes.
	var cp = load("res://scenes/progression/checkpoint/checkpoint.tscn").instantiate()
	game.add_child(cp)
	cp.activate(p)
	await process_frame
	await process_frame
	if not check(game.find_children("InteractSparkle*", "GPUParticles2D", true, false).size() == 1, "Checkpoint P2 linked"): return
	# P3 is an accepted-interaction cue, not a repeated emission while standing nearby.
	var station = load("res://scenes/progression/upgrades/upgrade_station.tscn").instantiate()
	game.add_child(station)
	manager.unlocked_skills.erase(station.skill)
	station.nearby = p
	station.request_quiz()
	station.request_quiz()
	await process_frame
	if not check(game.find_children("SmokePuff*", "GPUParticles2D", true, false).size() == 1, "Skill station P3 deduplicates"): return
	await create_timer(0.42, true, false, true).timeout
	if not check(paused and has_group("gameplay_modal"), "Existing skill quiz opens"): return
	var panel = get_first_node_in_group("gameplay_modal")
	panel.can_close = true
	panel.close()
	await process_frame
	game.load_room("Hanoi_R02")
	await frames(12)
	game.load_room("Hanoi_R01")
	await frames(12)
	if not check(adapter.actor == game.player and game.find_children("AmbientMotes", "GPUParticles2D", true, false).size() == 1, "Room changes keep one persistent VFX adapter"): return
	print("PASS: v1.3 actual F5/MetSys, P1-P5, real monster hits 1/2/3, charge, PIC damage, jump/dash and room changes")
	game.queue_free()
	await process_frame
	await process_frame
	await preload("res://tests/vfx_test_cleanup.gd").finish(self, 0)

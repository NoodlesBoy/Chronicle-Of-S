extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func clear_cues() -> void:
	for node in get_nodes_in_group("interaction_vfx"): node.free()
func run() -> void:
	if not ResourceLoader.exists("res://scenes/vfx/combat_actor_vfx.gd"):
		check(false,"Enemy attack / accepted-hit observer is not implemented")
		await preload("res://tests/vfx_test_cleanup.gd").finish(self,1); return
	var world := Node2D.new(); root.add_child(world); current_scene = world
	# V1.9 active roster replaces removed V1.5 scrap_mite/patrol_eye/security_crawler scenes.
	var roster := [
		{"name": "patrol_bot", "hits": 3},
		{"name": "volt_mantis", "hits": 3},
		{"name": "phantom_moth", "hits": 1},
		{"name": "watcher_turret", "hits": 3},
	]
	var actor_vfx_script := preload("res://scenes/vfx/combat_actor_vfx.gd")
	for entry in roster:
		var role: String = entry["name"]
		var enemy = load("res://scenes/monster/" + role + ".tscn").instantiate()
		world.add_child(enemy); enemy.set_physics_process(false)
		enemy.global_position = Vector2(15000, 27000)
		check(not enemy.receive_hit(0, Vector2.RIGHT, Vector2.ZERO), role + ": rejected zero damage stays silent")
		if role == "volt_mantis":
			# volt_mantis extends security_crawler.gd (PATROL/WINDUP/DASH/RECOVER); test CombatVFX observer on it.
			var observer = actor_vfx_script.attach(enemy, "security_crawler")
			check(observer != null, "volt_mantis attaches CombatVFX observer")
			if observer != null:
				check(enemy.receive_hit(1, Vector2.RIGHT, Vector2.ZERO), "Real hit accepted")
				observer.accepted_hit(Vector2.RIGHT, Vector2.ZERO, false)
				check(observer.counts.hit == 1, "One accepted nonlethal hit, even far from map origin")
				var cue = get_nodes_in_group("interaction_vfx").back()
				check(cue.global_position.distance_to(observer.anchor()) < 1.0, "Invalid distant contact point falls back to hurtbox")
				enemy._state = enemy.State.WINDUP
				enemy._state_time_left = enemy.windup_duration
				observer._process(0.016)
				check(observer.windup and observer.progress < 0.01, "Telegraph follows real windup")
				enemy._state = enemy.State.DASH
				observer._process(0.016); observer._process(0.016)
				check(observer.active and observer.counts.attack == 1, "Active entry produces one release accent")
				enemy.global_position.x += 30; observer._process(0.016)
				check(observer._trail.size() == 2, "Trail samples real movement")
				enemy.global_position.x += 1000; observer._process(0.016)
				check(observer._trail.size() == 1, "Teleport never leaves a cross-room streak")
				enemy._state = enemy.State.PATROL; observer._process(0.016)
				check(not observer.active and observer._trail.is_empty(), "Recovery cancels the trail")
				enemy.health = 1
				observer.accepted_hit(Vector2.LEFT, observer.anchor(), true)
				enemy.receive_hit(999, Vector2.LEFT, observer.anchor())
				check(enemy.is_queued_for_deletion(), "Original lethal hit-count semantics retained")
				check(observer.counts.defeat == 1, "Shutdown dispatched before actor is freed")
				var death = get_nodes_in_group("interaction_vfx").back()
				check(death.get_parent() == world and death.kind == "enemy_defeat", "Finite shutdown survives enemy deletion, remains in room")
		else:
			var hits_needed: int = int(entry["hits"])
			for h in range(hits_needed - 1):
				check(enemy.receive_hit(1, Vector2.RIGHT, enemy.global_position), role + ": nonlethal hit accepted")
				check(not enemy.is_queued_for_deletion(), role + ": survives nonlethal hit")
			check(enemy.receive_hit(1, Vector2.LEFT, enemy.global_position), role + ": lethal hit accepted")
			check(enemy.is_queued_for_deletion(), role + ": lethal hit queues deletion")
		await process_frame
		clear_cues()
	var profile = load("res://assets/vfx/world/polished_world.tres")
	var old_gain: float = profile.enemy_hit_gain; profile.enemy_hit_gain = 0
	check(load("res://scenes/vfx/event_vfx.gd").spawn(world,Vector2.ZERO,"enemy_hit") == null,"Inspector zero disables contact accents")
	profile.enemy_hit_gain = old_gain
	for i in 30: load("res://scenes/vfx/event_vfx.gd").spawn(world,Vector2.ZERO,"enemy_hit")
	check(get_nodes_in_group("interaction_vfx").size() == 24,"Shared finite effect budget is bounded")
	var held = get_nodes_in_group("interaction_vfx")[0]
	var age: float = held.age; paused = true
	for i in 4: await process_frame
	check(is_equal_approx(held.age,age),"Tree pause freezes contact animation")
	paused = false
	for cue in get_nodes_in_group("interaction_vfx"): cue._process(2.0)
	await process_frame
	check(get_nodes_in_group("interaction_vfx").is_empty(),"All effects expire")
	load("res://scenes/vfx/event_vfx.gd").spawn(world,Vector2.ZERO,"enemy_defeat")
	world.queue_free(); await process_frame
	check(get_nodes_in_group("interaction_vfx").is_empty(),"Room deletion owns and removes unfinished shutdowns")
	if failures == 0: print("PASS: three real enemies, accepted hits/deaths, attack states, teleport, mute and finite budgets")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,0 if failures == 0 else 1)

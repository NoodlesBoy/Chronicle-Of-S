extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func run_checks() -> void:
	if not check(ResourceLoader.exists("res://assets/vfx/world/polished_world.tres"), "World polish must have a persistent Inspector preset"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/actors/sam/sam.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	p.combat.set_physics_process(false)
	var adapter := Node.new()
	adapter.set_script(load("res://scenes/vfx/particles/movement_particles.gd"))
	adapter.actor_path = p.get_path()
	world.add_child(adapter)
	adapter.set_physics_process(false)
	if not check(adapter.ambient_far != null and adapter._ghost_pool.size() == 7, "Sparse depth layer and bounded long dash ghosts initialized"): return
	adapter._spawn_pooled_dust(Vector2.ZERO, 0.6)
	var soft: float = adapter._dust_pool[0].process_material.scale_max
	adapter._spawn_pooled_dust(Vector2.ZERO, 1.3)
	if not check(adapter._dust_pool[1].process_material.scale_max > soft, "Landing strength changes dust size"): return
	adapter._ghost_ages[0] = 0.0
	adapter._ghost_pool[0].visible = true
	p.global_position += Vector2(500, 0)
	adapter.set_physics_process(true)
	for i in 3: await physics_frame
	adapter.set_physics_process(false)
	if not check(not adapter._ghost_pool[0].visible, "Teleport clears ghosts permanently, not only for one frame"): return
	var feedback = p.combat.get_node("HitFeedback")
	var enemy = load("res://scenes/monster/security_crawler.tscn").instantiate()
	world.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.health = 1
	enemy.receive_hit(5, Vector2.RIGHT, Vector2.ZERO)
	feedback._on_hit_confirmed(enemy.get_node("Hurtbox"), Vector2.RIGHT)
	feedback._on_hit_confirmed(enemy.get_node("Hurtbox"), Vector2.RIGHT)
	feedback._release()
	if not check(get_nodes_in_group("cyborg_shutdowns").size() == 1, "One lethal enemy creates one shutdown cue"): return
	# The cue ages in scaled _process time; use the same clock for its deadline.
	await create_timer(0.8, true, false, false).timeout
	if not check(get_nodes_in_group("cyborg_shutdowns").is_empty(), "Death cue cleans itself"): return
	adapter.queue_free()
	await process_frame
	await process_frame
	if not check(world.find_children("DashGhost*", "Sprite2D", true, false).is_empty() and p.get_node_or_null("AmbientMotesFar") == null, "Removing observer releases depth and ghost layers"): return
	print("PASS: world profile, sparse depth, bounded ghosts, dust strength, cyborg shutdown dedup/lifetime and cleanup")
	world.queue_free()
	await process_frame
	await process_frame
	await preload("res://tests/vfx_test_cleanup.gd").finish(self)

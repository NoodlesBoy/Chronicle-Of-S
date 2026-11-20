extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func run_checks() -> void:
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
	adapter.ambient_enabled = false
	world.add_child(adapter)
	adapter.set_physics_process(false)
	if not check(adapter._ghost_pool.size() >= 6 and adapter._ghost_pool.size() <= 10, "Long dash needs a larger bounded world-space ghost pool"): return
	adapter._update_ghosts(0.1,false)
	for i in 14:
		p.global_position.x += 20.0
		adapter._update_ghosts(1.0/60.0,true)
	if not check(adapter._ghost_pool.filter(func(g): return g.visible).size() >= 6, "Ghost spacing retains elapsed time at 60fps instead of dropping interval remainder"): return
	p.global_position += Vector2(500,0)
	adapter._physics_process(0.0)
	for i in 7:
		p.global_position.x += 35.0
		adapter._update_ghosts(0.04,true)
	var positions: Array[Vector2] = []
	for ghost in adapter._ghost_pool:
		if ghost.visible: positions.append(ghost.global_position)
	if not check(positions.size() >= 6 and positions.back().distance_to(positions.front()) > 140.0, "Ghosts record an extended world-space path"): return
	adapter._update_ghosts(0.20,false)
	var remaining := 0
	for ghost in adapter._ghost_pool:
		if ghost.visible: remaining += 1
	if not check(remaining > 0, "Dash tail lasts longer after the active dash ends"): return
	p.dash_left = 0.0
	p.is_dead = true
	adapter._physics_process(0.016)
	if not check(adapter._ghost_pool.all(func(g): return not g.visible), "Death clears the whole dash trail"): return
	p.is_dead = false
	adapter._update_ghosts(0.04,true)
	p.global_position += Vector2(500,0)
	adapter._physics_process(0.016)
	if not check(adapter._ghost_pool.all(func(g): return not g.visible), "Teleport cannot bridge a long ghost trail"): return
	adapter._update_ghosts(0.04,true)
	var gm = root.get_node("GameManager")
	var old_room: String = gm.current_room_id
	gm.current_room_id = "VFX_TEST_ROOM"
	adapter._physics_process(0.016)
	gm.current_room_id = old_room
	if not check(adapter._ghost_pool.all(func(g): return not g.visible), "Room change clears a trail even at similar coordinates"): return
	adapter._update_ghosts(0.04,true)
	adapter._update_ghosts(1.0,false)
	if not check(adapter._ghost_pool.all(func(g): return not g.visible), "Long ghosts still expire"): return
	print("PASS: bounded longer dash, world anchoring, expiry, death/teleport/room cleanup")
	world.queue_free()
	await process_frame
	await process_frame
	quit()

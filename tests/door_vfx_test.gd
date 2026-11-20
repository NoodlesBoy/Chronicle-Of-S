extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func count_door() -> int:
	var count := 0
	for fx in get_nodes_in_group("interaction_vfx"):
		if fx.kind == "door": count += 1
	return count
func run_checks() -> void:
	if not check(ResourceLoader.exists("res://scenes/vfx/event_vfx.gd"), "Door unlock needs a finite detached native effect"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var gate = load("res://scenes/world/prefabs/boss_gate.tscn").instantiate()
	world.add_child(gate)
	gate._open(true)
	if not check(count_door() == 1 and gate.opened and not gate.visible, "Real boss gate opening creates a visible detached cue"): return
	gate._open(true)
	if not check(count_door() == 1, "Repeated open cannot duplicate the unlock cue"): return
	var saved = load("res://scenes/world/prefabs/boss_gate.tscn").instantiate()
	world.add_child(saved)
	saved._open(false)
	if not check(count_door() == 1, "Restoring an already-open door must be silent"): return
	var data_gate := StaticBody2D.new()
	data_gate.set_script(load("res://scenes/levels/hanoi_research/r03_data_gate.gd"))
	world.add_child(data_gate)
	var player := Node2D.new()
	world.add_child(player)
	data_gate._start_insert_animation(player)
	data_gate._update_fragments(2.0)
	if not check(data_gate._anim_state == 2 and count_door() == 2, "Keycard door cue starts when the real sliding animation starts"): return
	var secret := StaticBody2D.new()
	secret.set_script(load("res://scenes/levels/hanoi_research/r03_secret_side_door.gd"))
	world.add_child(secret)
	secret._set_state(2,true)
	if not check(count_door() == 3, "Secret door uses the same restrained unlock cue"): return
	secret._set_state(2,true)
	if not check(count_door() == 3, "Secret door state is idempotent"): return
	for fx in get_nodes_in_group("interaction_vfx"): fx._process(2.0)
	await process_frame
	await process_frame
	if not check(count_door() == 0 and gate.get_node("CollisionShape2D").disabled, "Effects expire without delaying existing collision removal"): return
	print("PASS: real door transitions, saved restore, deduplication, detached cue and finite cleanup")
	world.queue_free()
	await process_frame
	await process_frame
	quit()

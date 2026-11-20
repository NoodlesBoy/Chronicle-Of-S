extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func run() -> void:
	var path := "res://scenes/vfx/environment/room_response_vfx.gd"
	if not ResourceLoader.exists(path):
		push_error("Need render-only moving-platform and accepted-keycard response")
		quit(1); return
	var gm = root.get_node("GameManager")
	for i in range(1,4): gm.set_meta("r03_term_%d"%i,false)
	gm.set_meta("r03_data_gate_opened",false)
	var world := Node2D.new(); root.add_child(world); current_scene = world
	var platform = load("res://scenes/levels/hanoi_research/moving_platform.tscn").instantiate()
	world.add_child(platform); platform.set_physics_process(false)
	var gate = load("res://scenes/levels/hanoi_research/r03_data_gate.gd").new()
	gate.name = "R03_LockedGate_ToR04"; gate.position = Vector2(600,-80)
	world.add_child(gate); gate.set_process(false)
	var card = load("res://scenes/levels/hanoi_research/data_terminal.tscn").instantiate()
	card.terminal_index = 1; world.add_child(card); card.set_process(false)
	gm.set_meta("r03_term_2",true)
	var restored = load("res://scenes/levels/hanoi_research/data_terminal.tscn").instantiate()
	restored.terminal_index = 2; restored.position = Vector2(300,0)
	world.add_child(restored); restored.set_process(false)
	var field = load(path).new(); world.add_child(field)
	field.bind_room(world); field.set_physics_process(false); field.set_process(false)
	field.observe_platforms(); field._process(0.016)
	check(field.platform_events == 0 and field.data_events == 0,"First bind and restored keycard are silent")
	for i in 240:
		platform._physics_process(0.025)
		field.observe_platforms(); field._process(0.025)
	check(field.platform_events == 4,"Actual sine platform emits once for each of four reversals")
	check(field.events.size() <= 6,"Room cues have a hard cap")
	card.activate_terminal()
	check(paused and card._activated and bool(gm.get_meta("r03_term_1")),"Original keycard pickup and popup still run")
	field.set_process(true)
	await process_frame; await process_frame
	check(field.data_events == 0,"World packet waits while pickup presentation pauses game")
	for modal in get_nodes_in_group("gameplay_modal"):
		if modal.has_method("close"): modal.close()
	for i in 3: await process_frame
	field.set_process(false)
	check(field.data_events == 1,"Accepted keycard sends exactly one packet after resume")
	check(not gate.opened,"VFX never unlocks a gameplay gate")
	field._process(5.0)
	check(field.events.is_empty(),"All platform/data response expires")
	field.bind_room(world); field._process(0.1)
	check(field.data_events == 1,"Rebind of collected keys cannot replay acceptance")
	platform.position += Vector2(900,0); field.observe_platforms()
	check(field.platform_events == 4,"Teleport/rebind cannot fake a platform reversal")
	world.queue_free(); await process_frame; await process_frame
	gm.has_crowbar = true; gm.set_meta("s1_color_unlocked",true); gm.set_meta("s1_intro_shown",true); gm.set_meta("r02_checkpoint_intro_shown",true)
	set_meta("opening_start_room","Hanoi_R01")
	var game = load("res://scenes/main/main.tscn").instantiate(); root.add_child(game); current_scene = game
	for i in 3: await process_frame
	game.player.set_physics_process(false)
	var adapter = game.get_node("ParticlePrototype/EnvironmentOverlays")
	for id in ["Hanoi_R01","Hanoi_R02","Hanoi_R03"]:
		game.load_room(id); adapter.sync_room(); await process_frame; await process_frame
		check(game.current_room.has_node("RoomResponse"),"Runtime response attached to actual "+id)
	adapter.enabled = false; adapter.sync_room(); adapter.enabled = true; adapter.sync_room()
	await process_frame; await process_frame
	check(game.current_room.has_node("RoomResponse"),"Same-frame toggle preserves stable response name")
	game.load_room("Hanoi_R04"); adapter.sync_room(); await process_frame; await process_frame
	check(not game.current_room.has_node("RoomResponse"),"Fourth map unchanged")
	game.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: actual platform reversals, keycard popup/resume, restore/dedup, finite caps, no gate writes and three-room lifecycle")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

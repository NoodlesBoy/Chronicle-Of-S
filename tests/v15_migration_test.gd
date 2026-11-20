extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func settle() -> void:
	for i in 4:
		await process_frame
		for modal in get_nodes_in_group("gameplay_modal"):
			if modal.has_method("close"): modal.close()
func run() -> void:
	var gm = root.get_node("GameManager"); gm.has_crowbar = true
	for key in ["s1_color_unlocked","s1_intro_shown","r02_checkpoint_intro_shown","r03_entry_intro_shown"]: gm.set_meta(key,true)
	check(gm.has_method("fill_ultimate_full") and "has_ultimate_core" in gm,"Preserve V1.5's existing Ultimate data without implementing new Ultimate VFX")
	set_meta("opening_start_room","Hanoi_R01")
	var game = load("res://scenes/main/main.tscn").instantiate(); root.add_child(game); current_scene = game
	await settle(); game.player.set_physics_process(false)
	check(game.camera.has_method("set_cinematic_focus") and game.camera.has_method("clear_cinematic_focus"),"V1.5 cinematic camera support remains")
	check("unarmed_mode" in game.player.combat,"V1.5 unarmed support remains")
	var adapter = game.get_node("ParticlePrototype/EnvironmentOverlays")
	for id in ["Danang_R06","Danang_R07","Danang_R08","Danang_R09","Danang_R10","Danang_Secret"]:
		game.load_room(id); adapter.sync_room(); await settle()
		check(game.current_room_id == id and is_instance_valid(game.current_room),"Load actual V1.5 room: "+id)
		check(not game.current_room.has_node("EnvironmentOverlays") and not game.current_room.has_node("LabAtmosphere"),"Old lab/environment is not injected into new coastal maps: "+id)
		check(game.player.has_node("JumpFeedback") and game.player.has_node("DashTrail"),"Shared movement VFX follows Sam into "+id)
	gm.set_meta("hanoi_r02_memory_chip_collected",false)
	game.load_room("Hanoi_R02_Secret"); await settle()
	var chip = game.current_room.find_child("Secret_MemoryChip",true,false)
	check(chip != null,"Use V1.5's real new memory chip")
	chip._on_body_entered(game.player)
	var cues: int = game.player.get_child_count()
	check(chip._collected and game.player.get_node_or_null("PickupReceipt") != null,"Accepted new chip receives the shared receipt")
	chip._on_body_entered(game.player)
	check(game.player.get_child_count() == cues,"Repeated chip contact does not duplicate feedback")
	await settle(); game.load_room("Hanoi_R02_Secret"); await settle()
	check(game.current_room.find_child("Secret_MemoryChip",true,false) == null,"Collected chip stays removed on room restore")
	game.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: V1.5 cinematic/unarmed/Ultimate data, six coastal rooms, movement coverage, no lab decoration, real new chip acceptance/repeat/restore")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

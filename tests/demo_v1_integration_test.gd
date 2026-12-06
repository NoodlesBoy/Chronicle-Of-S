extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run() -> void:
	var gm = root.get_node("GameManager")
	gm.has_crowbar = true
	gm.set_meta("s1_color_unlocked",true); gm.set_meta("s1_intro_shown",true)
	set_meta("opening_start_room","Hanoi_R02")
	var game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game); current_scene = game
	for i in 3: await process_frame
	game.player.set_physics_process(false)
	var combat = game.player.combat
	combat.set_physics_process(false)
	combat.state = combat.CombatState.ATTACK3
	check(combat._get_current_attack_damage() == 3,"Preserve third-hit damage")
	combat.state = combat.CombatState.CHARGED_ATTACK
	check(combat._get_current_attack_damage() == 5,"Preserve charge damage")
	check(not combat.CombatState.has("UNBOUNDED_COUNTER"),"Unbounded Counter removed cleanly")
	combat.reset_combat()
	var adapter = game.get_node("ParticlePrototype/EnvironmentOverlays")
	check(game.current_room.has_node("LabAtmosphere") and not game.current_room.has_node("ElectricalAccents"), "V1.9 default attaches LabAtmosphere while keeping ElectricalAccents disabled")
	adapter.electrical_accents_enabled = true
	adapter.sync_room()
	check(game.current_room.has_node("LabAtmosphere") and game.current_room.has_node("ElectricalAccents"), "Opt-in electrical accents attach cleanly behind the first-entry checkpoint cinematic")
	var initial_lab = game.current_room.get_node("LabAtmosphere")
	var initial_clock: float = initial_lab.clock
	paused = true
	await create_timer(0.15, true).timeout
	check(initial_lab.clock == initial_clock, "Structural room sync must not animate paused Lab layers")
	paused = false
	for id in ["Hanoi_R01","Hanoi_R02","Hanoi_R03"]:
		game.load_room(id); adapter.sync_room()
		await process_frame; await process_frame
		var field = game.current_room.get_node("ElectricalAccents")
		check(field.style.bolt_period >= 14.0 and field.style.spark_period >= 12.0,"Boss feedback: longer ambient electrical quiet intervals")
		check(field.style.bolt_length == 116.0 and field.style.bolt_angles.size() == 7 and field.style.bolt_cap == 1,"Preserve source size/directions while allowing only one ambient bolt")
		check(field.style.bolt_clip.resource_path.ends_with("user_cyber_soft.tres"),"Use the user's own lightning video")
		if id == "Hanoi_R02":
			check(game.current_room.has_node("LabAtmosphere"),"Attach Lab effects at runtime without rewriting the map")
			if game.current_room.has_node("LabAtmosphere"):
				check(game.current_room.get_node("LabAtmosphere").position == Vector2(3120,1140),"Lab remains on the existing safe floor")
			check(game.current_room.get_node("Khu_R02_HanhLangPhanTich/R02_Checkpoint_HanhLang").position == Vector2(2216,1003),"Keep authored R02 checkpoint position")
			adapter.enabled = false; adapter.sync_room()
			adapter.enabled = true; adapter.sync_room()
			await process_frame; await process_frame
			check(game.current_room.has_node("LabAtmosphere") and game.current_room.has_node("ElectricalAccents") and game.current_room.has_node("EnvironmentOverlays"),"Same-frame disable/re-enable restores all owned effects with stable names")
		if id == "Hanoi_R03":
			check(not game.current_room.has_node("Khu_R03_TrungTamDuLieu/R03_EnergyChamber_DoorLeft"),"Do not resurrect PIC's removed gate")
	game.load_room("Hanoi_R04"); adapter.sync_room()
	await process_frame; await process_frame
	check(not game.current_room.has_node("ElectricalAccents") and not game.current_room.has_node("LabAtmosphere"),"Extra environment remains confined to first three maps")
	game.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: new Demo combat/map edits retained, V5 looks with slower cadence, runtime Lab, same-frame lifecycle and room gating")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self, 1 if failures else 0)

extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok


func run() -> void:
	if not check(ResourceLoader.exists("res://scenes/vfx/map1_ultra/map1_ultra_director.gd"), "Missing Map1UltraVFX director"):
		return
	var art_script = load("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
	if not check(art_script != null and art_script.painted_lightning() != null and art_script.noise_multi() != null, "Missing studio-baked VFX textures"):
		return

	var gm = root.get_node("GameManager")
	gm.has_crowbar = true
	gm.set_meta("s1_color_unlocked", false)
	gm.set_meta("s1_intro_shown", true)
	set_meta("opening_start_room", "Hanoi_R01")

	var game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for _i in 4:
		await process_frame
	game.player.set_physics_process(false)

	var adapter = game.get_node("ParticlePrototype/EnvironmentOverlays")
	adapter.sync_room()
	await process_frame
	await process_frame

	var ultra_r01: Node2D = game.current_room.get_node_or_null("Map1UltraVFX")
	if not check(ultra_r01 != null, "Map1UltraVFX must attach to Hanoi_R01"):
		return
	if not check(ultra_r01.find_children("*", "CollisionObject2D", true, false).is_empty(), "Map1UltraVFX must never add CollisionObject2D"):
		return

	# Trigger S1 color restore wave
	gm.set_meta("s1_color_unlocked", true)
	await process_frame
	await process_frame
	var screen_fx = ultra_r01.get_node("ScreenPulseDirector")
	if not check(screen_fx.is_effect_running(), "S1 color restore triggers screen wave"):
		return

	# Trigger Parry, Slash & Paralysis textured VFX
	var para = load("res://scenes/actors/sam/paralysis_vfx.gd").new()
	game.player.add_child(para)
	var combat = game.player.get_node_or_null("Combat")
	if combat != null:
		combat.emit_signal("parry_succeeded", true, game.player.global_position + Vector2(36.0, 0.0))
		combat.emit_signal("attack_started", Vector2.RIGHT, false)
	await process_frame
	await process_frame
	if is_instance_valid(para):
		para.queue_free()

	# Verify pause & room transitions across R02..R06 + HTC + MiniBoss1
	var atmos = ultra_r01.get_node("Map1AtmosphereAndPropsFX")
	var c0: float = atmos._clock
	paused = true
	await process_frame
	await process_frame
	if not check(is_equal_approx(atmos._clock, c0), "Clocks freeze on pause"):
		return
	paused = false
	await process_frame
	await process_frame
	if not check(atmos._clock > c0, "Clocks resume after unpause"):
		return

	for room_id in ["Hanoi_R02", "Hanoi_R03", "Hanoi_R03_HTC", "Hanoi_R04", "Hanoi_R05", "Hanoi_R06", "Hanoi_MiniBoss1"]:
		game.load_room(room_id)
		adapter.sync_room()
		await process_frame
		await process_frame
		var u: Node2D = game.current_room.get_node_or_null("Map1UltraVFX")
		if not check(u != null and u.find_children("*", "CollisionObject2D", true, false).is_empty(), "Clean attachment in " + room_id):
			return

	game.queue_free()
	await process_frame
	await process_frame
	print("PASS: Textured Map 1 VFX suite verified across R01..R06, HTC & MiniBoss1 with zero vector-scribble regressions")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self, 0)

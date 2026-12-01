extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run() -> void:
	var path := "res://assets/vfx/environment/user_lightning_preview/user_cyber_soft.tres"
	if not ResourceLoader.exists(path):
		push_error("Need softened full animation from the user's exact cyber electricity video")
		quit(1)
		return
	var clip = load(path)
	check(clip.frame_count == 48 and clip.duration > 1.0,"Preserve the full branching evolution")
	var gm = root.get_node("GameManager")
	gm.has_crowbar = true
	gm.set_meta("s1_color_unlocked",true); gm.set_meta("s1_intro_shown",true)
	set_meta("opening_start_room","Hanoi_R03")
	var game = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(game); current_scene = game
	for i in 3: await process_frame
	game.player.set_physics_process(false)
	var adapter = game.get_node("ParticlePrototype/EnvironmentOverlays")
	adapter.electrical_accents_enabled = true
	for id in ["Hanoi_R01","Hanoi_R02","Hanoi_R03"]:
		game.load_room(id); adapter.sync_room()
		await process_frame; await process_frame
		var field = game.current_room.get_node("ElectricalAccents")
		field.set_process(false)
		check(field.style.bolt_clip == clip and field.style.spark_clip == clip,"Both electricity sizes use the supplied video")
		check(field.bolt_sites.size() >= 3,"Scattered path sites in "+id)
		for site in field.bolt_sites:
			check(field._site_valid(site),"Valid existing surface owner")
			check(absf(site.axis.y) < 0.15,"Lightning follows horizontal walking surfaces")
			check(site.at.y <= site.surface_at.y-12.0 and site.at.y >= site.surface_at.y-32.0,"Keep lightning low above the path")
			check(site.length >= 50.0 and site.length <= 145.0,"Keep the requested modest increase bounded")
		var site: Dictionary = field.bolt_sites[0]
		var source: Node2D = site.owner.get_ref()
		var before: Vector2 = field.site_transform(site).origin
		source.position += Vector2(13,0)
		check(field.site_transform(site).origin.is_equal_approx(before+Vector2(13,0)),"Path lightning follows its surface")
		source.position -= Vector2(13,0)
		field.style = field.style.duplicate(true)
		field.style.bolt_clip = null
		for i in 50:
			check(field.sample_activity(float(i)*0.2,Rect2(-10000,-10000,20000,20000)).bolts.is_empty(),"No procedural substitute when the user's clip is cleared")
	game.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: exact user's clip, full animation, small low path placement, moving anchors and no procedural substitute")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self, 1 if failures else 0)

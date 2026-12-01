extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run() -> void:
	if not ResourceLoader.exists("res://scenes/vfx/environment/room_electrical_field.gd"):
		push_error("Need bounded, surface-anchored electrical coverage")
		quit(1)
		return
	var gm = root.get_node("GameManager")
	gm.has_crowbar = true
	gm.set_meta("s1_color_unlocked",true)
	gm.set_meta("s1_intro_shown",true)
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
		check(game.current_room.has_node("ElectricalAccents"),"Electrical field in "+id)
		var field = game.current_room.get_node("ElectricalAccents")
		field.set_process(false)
		check(field.led_sites.size() >= 10 and field.led_sites.size() <= 72,"Distributed bounded LED coverage")
		check(field.spark_sites.size() >= 3 and field.bolt_sites.size() >= 3,"Distributed sparks and background bolts")
		check(field.find_children("*","CollisionObject2D",true,false).is_empty() and field.find_children("*","Light2D",true,false).is_empty(),"No props, collision or extra realtime lights")
		check(field.get_child_count() == 1 and field.get_node("BackgroundDischarges").z_index < 0,"One background canvas behind actors/terrain")
		var view := Rect2(-10000,-10000,20000,20000)
		var saw_spark := false
		var saw_bolt := false
		for i in 1500:
			var sample: Dictionary = field.sample_activity(float(i)*0.04,view)
			check(sample.sparks.size() <= 2 and sample.bolts.size() <= 3,"Hard pulse budget")
			saw_spark = saw_spark or not sample.sparks.is_empty()
			saw_bolt = saw_bolt or not sample.bolts.is_empty()
		check(saw_spark and saw_bolt,"Both pulse types actually fire over normal timing")
		check(field.sample_activity(1.0,Rect2(90000,90000,1,1)).sparks.is_empty(),"Offscreen sites do not use visible pulse budget")
		var site: Dictionary = field.led_sites[0]
		var owner: Node2D = site.owner.get_ref()
		var before: Vector2 = field.site_transform(site).origin
		owner.position += Vector2(17,0)
		check(field.site_transform(site).origin.is_equal_approx(before+Vector2(17,0)),"LED follows actual platform transform")
		owner.position -= Vector2(17,0)
		field.enabled = false
		var clock: float = field.clock
		field._process(1.0)
		check(not field.visible and field.clock == clock,"Master disables and freezes electrical field")
		field.enabled = true; field.set_process(true)
		paused = true; await process_frame; await process_frame
		check(field.clock == clock,"Electrical clock follows game pause")
		paused = false; await process_frame; await process_frame
		check(field.clock > clock,"Electrical field resumes")
		check(get_nodes_in_group("room_electrical_fields").size() == 1,"Room transition cleans old electrical fields")
	game.load_room("Hanoi_R04"); adapter.sync_room()
	await process_frame; await process_frame
	check(not game.current_room.has_node("ElectricalAccents") and get_nodes_in_group("room_electrical_fields").is_empty(),"Fourth map untouched")
	game.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: three-room surface coverage, moving anchors, 2/3 pulse caps, no props/lights/collisions, offscreen filtering, pause, master and cleanup")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self, 1 if failures else 0)

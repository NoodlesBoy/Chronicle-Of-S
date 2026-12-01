extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run() -> void:
	var probe := Node2D.new()
	probe.set_script(load("res://scenes/vfx/environment/room_electrical_field.gd"))
	var supported := probe.has_method("bolt_pose")
	probe.free()
	if not supported:
		push_error("Need directional, surface-cleared lightning variants on every jump platform")
		quit(1)
		return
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
		var owners := {}
		var clearance_ok := true
		var angles := {}
		var mirrors := {}
		for site in field.bolt_sites:
			var source: Node2D = site.owner.get_ref()
			owners[source.get_instance_id()] = true
			for cycle in 7:
				var pose: Dictionary = field.bolt_pose(site,cycle)
				angles[roundi(pose.angle_degrees)] = true
				mirrors[pose.mirrored] = true
				var relative: Transform2D = source.global_transform.affine_inverse()*field.global_transform*pose.transform
				var left: float = -pose.length*0.5
				var top: float = -pose.height*field.style.bolt_clip.pivot_y
				for corner in [Vector2(left,top),Vector2(-left,top),Vector2(-left,top+pose.height),Vector2(left,top+pose.height)]:
					clearance_ok = clearance_ok and (relative*corner).y <= site.surface_at.y-6.0
				check(pose.length >= 45.0 and pose.length <= 145.0,"Bounded modest size across orientations")
		var platforms := 0
		for body in game.current_room.find_children("*","StaticBody2D",true,false):
			if body.has_method("can_drop_through") and body.is_visible_in_tree() and body.size.x >= 72.0 and body.size.y <= 60.0:
				platforms += 1
				check(owners.has(body.get_instance_id()),"Each jump platform has a lightning anchor: "+String(body.name))
		check(platforms > 0 and angles.size() >= 5 and mirrors.size() == 2,"Horizontal, diagonal, vertical and mirrored variants")
		check(clearance_ok,"Rotated lightning stays above its actual platform")
		var caps_ok := true
		var spacing_ok := true
		var most := 0
		for i in 600:
			var sample: Dictionary = field.sample_activity(float(i)*0.04,Rect2(-10000,-10000,20000,20000))
			most = maxi(most,sample.bolts.size())
			caps_ok = caps_ok and sample.bolts.size() <= 1 and sample.sparks.size() <= 1
			for a in sample.bolts.size():
				for b in range(a+1,sample.bolts.size()):
					spacing_ok = spacing_ok and sample.bolts[a].pose.transform.origin.distance_to(sample.bolts[b].pose.transform.origin) >= field.style.bolt_min_distance-0.1
		check(caps_ok and most == 1,"Restrained environment: hard cap one, keep all surface anchors")
		check(spacing_ok,"No stacked lightning pile-up")
		print(id," jump_platforms=",platforms," path_sites=",field.bolt_sites.size()," variants=",angles.size()," visible_cap=",most)
	game.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: every jump platform, multiple directions/mirrors, rotated clearance, quiet density, cap1 and spatial separation")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self, 1 if failures else 0)

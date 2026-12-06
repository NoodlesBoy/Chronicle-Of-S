extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func run() -> void:
	var path := "res://scenes/vfx/environment/map_atmosphere.gd"
	if not ResourceLoader.exists(path):
		push_error("Need art-aligned map atmosphere without editing existing map/props")
		quit(1); return
	var gm = root.get_node("GameManager")
	gm.has_crowbar = true; gm.set_meta("s1_color_unlocked",true); gm.set_meta("s1_intro_shown",true); gm.set_meta("r02_checkpoint_intro_shown",true)
	set_meta("opening_start_room","Hanoi_R01")
	var game = load("res://scenes/main/main.tscn").instantiate();root.add_child(game);current_scene = game
	for i in 3: await process_frame
	game.player.set_physics_process(false)
	var adapter = game.get_node("ParticlePrototype/EnvironmentOverlays")
	for id in ["Hanoi_R01","Hanoi_R02","Hanoi_R03"]:
		game.load_room(id);adapter.sync_room();await process_frame;await process_frame
		var room: Node2D = game.current_room
		check(room.has_node("MapAtmosphere"),"Runtime map atmosphere in "+id)
		if not room.has_node("MapAtmosphere"): continue
		var fx = room.get_node("MapAtmosphere")
		check(fx.find_children("*","CollisionObject2D",true,false).is_empty() and fx.find_children("*","Light2D",true,false).is_empty(),"No collision/physical props or realtime lights")
		var bg = room.find_child(id.trim_prefix("Hanoi_")+"_CustomBackdrop",true,false)
		# V1.9 hides legacy CustomBackdrop in favor of LabPanorama; hidden backdrop must not spawn a floating mask.
		if is_instance_valid(bg) and not bg.visible:
			check(not is_instance_valid(fx.layer), "Hidden CustomBackdrop in %s avoids floating surface mask" % id)
			bg.visible = true
			fx._process(0.01)
		if id == "Hanoi_R01":
			var podium = room.find_child("R01_Reactor_CapacitorPodium",true,false)
			if is_instance_valid(podium) and podium is Polygon2D:
				var polygon: PackedVector2Array = podium.polygon.duplicate()
				fx._process(0.1)
				check(podium.polygon == polygon,"Existing podium geometry is read only")
			else:
				fx._process(0.1)
			var plane := bg.get_node_or_null("Near_Laboratory") as ColorRect if is_instance_valid(bg) else null
			if plane != null:
				check(is_instance_valid(fx.layer) and fx.layer.get_parent() == plane and fx.layer.material != plane.material,"Cryo masks follow real near-plane; original material stays independent")
				var original = plane.material.get_shader_parameter("camera_shift")
				plane.material.set_shader_parameter("camera_shift",Vector2(0.23,-0.04))
				paused = true
				var clock: float = fx.clock
				fx._process(0.2)
				check(fx.clock == clock and fx.layer.material.get_shader_parameter("camera_shift") == Vector2(0.23,-0.04),"Paused intro freezes motion while aligning to moving camera")
				plane.material.set_shader_parameter("camera_shift",original)
				paused = false
			else:
				# R01 uses ZoneBackdropArt / LabPanorama without Near_Laboratory; MapAtmosphere stays safely inactive.
				check(not is_instance_valid(fx.layer),"R01 without Near_Laboratory avoids stale floating mask")
		else:
			check(is_instance_valid(fx.layer) and fx.layer.material is ShaderMaterial,"One owned masked surface layer in "+id)
			if is_instance_valid(fx.layer):
				check(fx.layer.get_parent() == bg and fx.layer.position == bg.zone_rect.position and fx.layer.size == bg.zone_rect.size,"Static mask follows exact existing background region")
				paused = true
				var paused_clock: float = fx.clock
				fx._process(0.2)
				check(fx.clock == paused_clock,"Paused tree freezes atmosphere clock in "+id)
				paused = false
				bg.use_new_concept_bg = false;fx._process(0.1)
				check(not is_instance_valid(fx.layer) or not fx.layer.visible,"Legacy background cannot show a floating art mask")
				bg.use_new_concept_bg = true;fx._process(0.1)
				fx.enabled = false
				var clock: float = fx.clock;fx._process(1.0)
				check((not is_instance_valid(fx.layer) or not fx.layer.visible) and fx.clock == clock,"Master stops external overlay and animation")
				fx.enabled = true;fx._process(0.01)
				check(is_instance_valid(fx.layer) and fx.layer.visible,"Master restores supported art")
		if id == "Hanoi_R03":
			check(fx.style.background_arc_gain == 0.0, "Live room profile has no background discharge")
			for i in 60:
				check(fx.sample_leak(float(i), Rect2(-10000, -10000, 20000, 20000)).is_empty(),
					"R03 background remains quiet across multiple old discharge periods")
		var old_layer = fx.layer
		adapter.enabled = false;adapter.sync_room();adapter.enabled = true;adapter.sync_room()
		await process_frame;await process_frame
		check(not is_instance_valid(old_layer) and room.has_node("MapAtmosphere"),"Same-frame toggle releases external children and keeps stable root name")
	game.load_room("Hanoi_R04");adapter.sync_room();await process_frame;await process_frame
	check(not game.current_room.has_node("MapAtmosphere"),"Fourth map is unaffected")
	game.queue_free();await process_frame;await process_frame
	if failures == 0: print("PASS: real3-map art alignment, paused camera, rebuilt parallax, legacy/master, external cleanup, read-only podium and no decorative discharge")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

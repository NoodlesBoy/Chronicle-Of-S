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
		check(is_instance_valid(fx.layer) and fx.layer.material is ShaderMaterial,"One owned masked surface layer")
		check(fx.find_children("*","CollisionObject2D",true,false).is_empty() and fx.find_children("*","Light2D",true,false).is_empty(),"No collision/physical props or realtime lights")
		var bg = room.find_child(id.trim_prefix("Hanoi_")+"_CustomBackdrop",true,false)
		if id == "Hanoi_R01":
			var plane: ColorRect = bg.get_node("Near_Laboratory")
			check(fx.layer.get_parent() == plane and fx.layer.material != plane.material,"Cryo masks follow real near-plane; original material stays independent")
			var original = plane.material.get_shader_parameter("camera_shift")
			plane.material.set_shader_parameter("camera_shift",Vector2(0.23,-0.04))
			paused = true
			var clock: float = fx.clock
			fx._process(0.2)
			check(fx.clock == clock and fx.layer.material.get_shader_parameter("camera_shift") == Vector2(0.23,-0.04),"Paused intro freezes motion while aligning to moving camera")
			plane.material.set_shader_parameter("camera_shift",original)
			paused = false
			var podium = room.find_child("R01_Reactor_CapacitorPodium",true,false)
			var polygon: PackedVector2Array = podium.polygon.duplicate()
			fx._process(0.1)
			check(podium.polygon == polygon,"Existing podium geometry is read only")
			bg._build_planes();fx._process(0.01)
			check(fx.layer.get_parent() == bg.get_node("Near_Laboratory"),"Rebuilt parallax plane gets exactly one fresh overlay")
			plane = bg.get_node("Near_Laboratory")
			var original_ink: Material = plane.material
			plane.material = CanvasItemMaterial.new();fx._process(0.01)
			check(not fx.layer.visible,"Incompatible artist material cannot leave a stale floating glass mask")
			plane.material = original_ink;fx._process(0.01)
			check(fx.layer.visible,"Restored source material rebinds safely")
		else:
			check(fx.layer.get_parent() == bg and fx.layer.position == bg.zone_rect.position and fx.layer.size == bg.zone_rect.size,"Static mask follows exact existing background region")
		bg.use_new_concept_bg = false;fx._process(0.1)
		check(not fx.layer.visible,"Legacy background cannot show a floating art mask")
		bg.use_new_concept_bg = true;fx._process(0.1)
		fx.enabled = false
		var clock: float = fx.clock;fx._process(1.0)
		check(not fx.layer.visible and fx.clock == clock,"Master stops external overlay and animation")
		fx.enabled = true;fx._process(0.01)
		check(fx.layer.visible,"Master restores supported art")
		if id == "Hanoi_R03":
			check(fx.leak_clip.resource_path.ends_with("user_cyber_soft.tres"),"Background leak uses exact approved user clip")
			var saw := false;var quiet := false
			for i in 600:
				var sample: Dictionary = fx.sample_leak(float(i)*0.1,Rect2(-10000,-10000,20000,20000))
				saw = saw or not sample.is_empty();quiet = quiet or sample.is_empty()
			check(saw and quiet,"Small discharge has finite visible and quiet phases")
			check(fx.sample_leak(1.4,Rect2(90000,90000,10,10)).is_empty(),"Offscreen discharge does not draw")
		var old_layer = fx.layer
		adapter.enabled = false;adapter.sync_room();adapter.enabled = true;adapter.sync_room()
		await process_frame;await process_frame
		check(not is_instance_valid(old_layer) and room.has_node("MapAtmosphere"),"Same-frame toggle releases external children and keeps stable root name")
	game.load_room("Hanoi_R04");adapter.sync_room();await process_frame;await process_frame
	check(not game.current_room.has_node("MapAtmosphere"),"Fourth map is unaffected")
	game.queue_free();await process_frame;await process_frame
	if failures == 0: print("PASS: real3-map art alignment, paused camera, rebuilt parallax, legacy/master, external cleanup, read-only podium and sparse exact-clip leak")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

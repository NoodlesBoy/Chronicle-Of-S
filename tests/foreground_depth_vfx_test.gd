extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, text: String) -> void:
	if not ok: failures += 1; push_error(text)
func run() -> void:
	var path := "res://scenes/vfx/environment/foreground_depth.gd"
	if not ResourceLoader.exists(path):
		push_error("Need bounded room-owned foreground flakes with open-space rejection"); quit(1); return
	var gm = root.get_node("GameManager")
	gm.has_crowbar = true
	for key in ["s1_color_unlocked","s1_intro_shown","r02_checkpoint_intro_shown","r03_entry_intro_shown"]: gm.set_meta(key,true)
	set_meta("opening_start_room","Hanoi_R01")
	var game = load("res://scenes/main/main.tscn").instantiate(); root.add_child(game); current_scene = game
	for i in 4: await process_frame
	game.player.set_physics_process(false)
	var adapter = game.get_node("ParticlePrototype/EnvironmentOverlays")
	for id in ["Hanoi_R01","Hanoi_R02","Hanoi_R03"]:
		game.load_room(id); adapter.sync_room(); await process_frame; await physics_frame; await process_frame
		var field = game.current_room.get_node_or_null("ForegroundDepth")
		check(field != null,"Owned foreground exists in "+id)
		if field == null: continue
		field.style = field.style.duplicate(); field.style.foreground_count = 12
		field.set_process(false); field.set_physics_process(false)
		for i in 60: field._physics_process(0.05)
		check(field.flakes.size() > 0 and field.flakes.size() <= 12,"Open air admits particles with hard cap")
		for flake in field.flakes: check(field.is_open(flake.pos),"Rendered flakes reject solid terrain and Sam exclusion area")
		var clock: float = field.clock; var count: int = field.flakes.size()
		paused = true; field._physics_process(0.5); field._process(0.5)
		check(field.clock == clock and field.flakes.size() == count,"Pause freezes age and emission")
		paused = false
		var original: Vector2 = field.flakes[0].pos
		field.shift_camera(Vector2(30,0))
		check(field.flakes[0].pos.is_equal_approx(original+Vector2(30,0)*field.style.foreground_parallax),"Camera parallax moves particle anchors by configured ratio")
		var obstacle := StaticBody2D.new(); obstacle.collision_layer = 1
		var shape := CollisionShape2D.new(); var box := RectangleShape2D.new(); box.size = Vector2(12,12); shape.shape = box
		obstacle.add_child(shape); obstacle.global_position = field.flakes[0].pos+Vector2(350,0)*field.style.foreground_parallax; game.current_room.add_child(obstacle)
		await physics_frame; await process_frame
		paused = true; field.shift_camera(Vector2(350,0)); field._physics_process(0.1)
		for flake in field.flakes: check(field.is_open(flake.pos),"Paused anchors still reject newly intersecting solid geometry")
		paused = false; obstacle.queue_free()
		game.player.position += Vector2(1000,0); field._physics_process(0.01)
		check(field.flakes.is_empty(),"Teleport clears old foreground immediately")
		field._physics_process(0.5); field.enabled = false; field._physics_process(0.01)
		check(field.flakes.is_empty(),"Master disable leaves no stale flakes")
		field.enabled = true; field._physics_process(0.5)
		game.player.respawned.emit(); check(field.flakes.is_empty(),"Respawn at the same location resets field")
	adapter.enabled = false; adapter.sync_room(); adapter.enabled = true; adapter.sync_room()
	await process_frame; await process_frame
	check(game.current_room.get_node_or_null("ForegroundDepth") != null,"Same-frame re-enable retains one stable owner")
	game.load_room("Hanoi_R04"); adapter.sync_room(); await process_frame
	check(not game.current_room.has_node("ForegroundDepth"),"Foreground remains limited to first three maps")
	game.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: actual three-room ownership, open-air rejection, bounded count, pause, parallax, teleport, respawn, disable and R04 exclusion")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

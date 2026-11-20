extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	if not ResourceLoader.exists("res://scenes/vfx/jump_feedback.gd"):
		push_error("Need accepted jump feedback and sparse grounded running dust"); quit(1); return
	var gm = root.get_node("GameManager"); gm.has_crowbar = true
	gm.unlocked_skills["double_jump"] = true
	for key in ["s1_color_unlocked","s1_intro_shown","r02_checkpoint_intro_shown"]: gm.set_meta(key,true)
	set_meta("opening_start_room","Hanoi_R01")
	var game = load("res://scenes/main/main.tscn").instantiate(); root.add_child(game); current_scene = game
	for i in 4: await process_frame
	game.current_room.queue_free(); game.current_room = null; await process_frame
	var p = game.player; var movement = game.get_node("ParticlePrototype")
	var floor_body := StaticBody2D.new(); var collision := CollisionShape2D.new(); var shape := RectangleShape2D.new()
	shape.size = Vector2(20000,40); collision.shape = shape; floor_body.add_child(collision); floor_body.position = Vector2(100000,100100); game.add_child(floor_body)
	p.global_position = Vector2(100000,100024.375); p.fall_reset_y = 200000; p.velocity = Vector2.ZERO; p.reset_physics_interpolation()
	await frames(20)
	check(p.is_on_floor(),"Actual actor is grounded on fixture")
	var jump = p.get_node("JumpFeedback")
	var count: int = jump.launches
	var dust_before: int = movement.dust_events
	Input.action_press("jump"); await frames(2); Input.action_release("jump")
	check(jump.launches == count+1 and not jump.last_air,"Actual accepted ground jump creates one launch cue")
	check(movement.dust_events == dust_before+1 and absf(movement.last_dust_position.y-100080.0)<1.0,"Takeoff dust remains on the last real floor, not under the airborne feet")
	await frames(7)
	dust_before = movement.dust_events
	Input.action_press("jump"); await frames(2); Input.action_release("jump")
	check(jump.launches == count+2 and jump.last_air,"Accepted double jump uses the distinct air cue")
	check(movement.dust_events == dust_before,"Double jump cannot create floor dust in midair")
	await frames(4)
	Input.action_press("jump"); await frames(2); Input.action_release("jump")
	check(jump.launches == count+2,"Rejected extra air-jump input cannot replay launch feedback")
	await frames(100)
	check(p.is_on_floor() and jump.events.is_empty(),"Landing and finite launch cue return to a clear screen")
	var run_before: int = movement.run_dust_events
	Input.action_press("right"); await frames(45); Input.action_release("right"); await frames(12)
	check(movement.run_dust_events > run_before,"Actual grounded running creates sparse foot dust")
	check(absf(movement.last_run_position.y-100080.0)<1.0,"Run dust anchors to the actual ground surface")
	var resting: int = movement.run_dust_events
	await frames(30)
	check(movement.run_dust_events == resting,"Standing still cannot continue running dust")
	var nodes: int = game.get_child_count()
	Input.action_press("right"); await frames(120); Input.action_release("right")
	check(game.get_child_count() == nodes,"Repeated run bursts reuse a bounded pool instead of growing the scene")
	jump.play_jump(false)
	paused = true; var age: float = jump.events[0].age
	for i in 3: await process_frame
	check(jump.events[0].age == age,"Pause freezes jump cue lifetime")
	paused = false
	p.respawn_position = p.get_parent().to_local(p.global_position); p.respawn(false)
	check(jump.events.is_empty() and movement._run_distance == 0.0,"Respawn clears launch cues and stride history")
	game.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: actual jump/double/rejected air input, last-floor takeoff, landing, running/idle, finite pools, pause and respawn")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

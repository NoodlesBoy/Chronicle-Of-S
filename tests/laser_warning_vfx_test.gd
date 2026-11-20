extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func run() -> void:
	var path := "res://scenes/vfx/environment/laser_warning_vfx.gd"
	if not ResourceLoader.exists(path):
		push_error("Need clean warning artwork synchronized to the existing laser timer")
		quit(1); return
	var warning = load(path)
	check(warning.progress(1.0,2.0,2.0,0.5) == 0.0,"Active phase has no warning")
	check(warning.progress(3.4,2.0,2.0,0.5) == 0.0,"Idle stays quiet before actual warning window")
	check(is_equal_approx(warning.progress(3.75,2.0,2.0,0.5),0.5),"Charge follows real half-second window")
	check(warning.progress(3.99,2.0,2.0,0.5) > 0.97 and warning.progress(4.0,2.0,2.0,0.5) == 0.0,"Warning reaches peak then clears exactly when active beam starts")
	check(warning.progress(3.9,2.0,2.0,0.0) == 0.0,"Zero warning duration is safe")
	var world := Node2D.new(); root.add_child(world); current_scene = world
	for size in [Vector2(20,260),Vector2(300,18)]:
		var laser = load("res://scenes/levels/hanoi_research/timed_laser.tscn").instantiate()
		laser.size = size; laser.on_duration = 0.9; laser.off_duration = 1.3; laser.warning_duration = 0.4
		world.add_child(laser); laser.set_physics_process(false)
		laser._timer = 0.0
		for i in 225:
			laser._physics_process(0.02)
			var at: float = fposmod(laser._timer,2.2)
			check(laser._active == (at < 0.9),"Existing active/collision phase remains unchanged")
			check(laser._in_warning == (at >= 1.8 and at >= 0.9),"Existing warning state remains unchanged in both orientations")
		laser.queue_free()
	world.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: real warning boundaries, cycle wrap, zero duration, horizontal/vertical gameplay timing unchanged")
	quit(1 if failures else 0)

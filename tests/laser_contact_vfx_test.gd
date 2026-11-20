extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, text: String) -> void:
	if not ok: failures += 1; push_error(text)
func run() -> void:
	var path := "res://scenes/vfx/environment/laser_contact_vfx.gd"
	if not ResourceLoader.exists(path):
		push_error("Need compact contact filaments instead of rotating endpoint stars"); quit(1); return
	var contact = load(path)
	var world := Node2D.new(); root.add_child(world); current_scene = world
	for size in [Vector2(20,260),Vector2(300,18),Vector2(8,8)]:
		var laser = load("res://scenes/levels/hanoi_research/timed_laser.tscn").instantiate()
		laser.size = size; world.add_child(laser); laser.set_physics_process(false)
		laser._timer = 0.0
		for i in 210:
			laser._physics_process(0.02)
			var t: float = fposmod(laser._timer,4.0)
			check(laser._active == (t < 2.0),"Active contact follows original on/off timer")
			var paths: Array = contact.filaments(size,laser._timer)
			check(paths.size() == 6,"Bounded three asymmetric contact filaments per endpoint")
			for pts in paths:
				check(pts.size() == 4,"Contact is a tapered curve, never a spinning radial star")
		laser.queue_free()
	world.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: original active timing, both orientations/tiny size, bounded nonradial endpoint curves")
	quit(1 if failures else 0)

extends SceneTree
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok: push_error(message); quit(1)
	return ok
func run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var fx = load("res://scenes/vfx/environment/environment_overlay.tscn").instantiate()
	fx.style = load("res://assets/vfx/world/r01_environment_overlay.tres").duplicate(true)
	fx.style.approved_arc_clip = null
	fx.style.approved_dust_clip = null
	world.add_child(fx)
	fx.set_process(false)
	fx.clock = 0.14
	if not check(fx.arc_active(),"Stronger discharge must retain a readable tail beyond the old 0.1-second blink"):return
	fx.clock = 1.0
	if not check(not fx.arc_active(),"Local electrical bursts retain a quiet interval"):return
	fx.clock = fx.style.dust_period-1.6
	fx._process(0.0)
	if not check(fx.get_node("CeilingDust").emitting,"Native dust emits during its scheduled burst"):return
	var count: int = fx.get_child_count()
	for i in 180: fx._process(1.0/60.0)
	if not check(fx.get_child_count() == count and fx.get_node("AirDraft").amount <= 24,"Stronger motion must not spawn extra objects or unbounded particles"):return
	fx.enabled = false
	var clock: float = fx.clock
	fx._process(0.5)
	if not check(not fx.visible and is_equal_approx(fx.clock,clock),"Master stop also stops stronger pulses"):return
	world.queue_free()
	await process_frame
	await process_frame
	print("PASS: readable discharge tail/quiet time, longer dust burst, bounded motion, master stop")
	quit()

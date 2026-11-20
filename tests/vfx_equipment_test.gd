extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func run_checks() -> void:
	if not check(ResourceLoader.exists("res://scenes/vfx/environment/cyber_led.tscn") and ResourceLoader.exists("res://scenes/vfx/environment/cyber_arc.tscn"), "LED and endpoint arc must be placeable scenes"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var led = load("res://scenes/vfx/environment/cyber_led.tscn").instantiate()
	world.add_child(led)
	var arc = load("res://scenes/vfx/environment/cyber_arc.tscn").instantiate()
	world.add_child(arc)
	world.process_mode = Node.PROCESS_MODE_ALWAYS
	var fixture_age: float = arc._age
	paused = true
	await process_frame
	await process_frame
	if not check(arc._age == fixture_age, "Equipment arcs pause even under the Demo's always-running room"): return
	paused = false
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	if not check(led.has_node("SurfaceLight") and arc.endpoint != Vector2.ZERO, "Editable fixture has actual surface light and arc endpoints"): return
	var p = load("res://scenes/actors/sam/sam.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	p.combat.set_physics_process(false)
	var cp = load("res://scenes/progression/checkpoint/checkpoint.tscn").instantiate()
	world.add_child(cp)
	cp.activate(p)
	await process_frame
	await process_frame
	if not check(world.find_children("VFX_checkpoint", "Node2D", true, false).size() == 1, "Checkpoint has an upward accent"): return
	if not check(cp.has_node("EquipmentLED"), "Existing equipment receives restrained lighting"): return
	var station = load("res://scenes/progression/upgrades/upgrade_station.tscn").instantiate()
	world.add_child(station)
	var manager = root.get_node("GameManager")
	manager.unlocked_skills.erase(station.skill)
	station.nearby = p
	station.request_quiz()
	station.request_quiz()
	if not check(world.find_children("VFX_skill", "Node2D", true, false).size() == 1, "Skill energy accent uses existing dedup guard"): return
	station.queue_free()
	await process_frame
	await create_timer(0.4, true, false, true).timeout
	var studio = load("res://scenes/vfx/vfx_studio.tscn").instantiate()
	world.add_child(studio)
	await process_frame
	await process_frame
	if not check(studio.combat_style != null and studio.world_style != null, "Studio exposes both shared Inspector resources"): return
	print("PASS: placeable LED/arc, real surface light, checkpoint rise and deduplicated skill pulse")
	world.queue_free()
	await process_frame
	await process_frame
	quit()

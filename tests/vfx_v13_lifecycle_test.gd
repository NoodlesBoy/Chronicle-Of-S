extends SceneTree

func _initialize() -> void:
	run_checks.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func run_checks() -> void:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/actors/sam/sam.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	p.combat.set_physics_process(false)
	# Keep the PIC's pooling, but removing its owner must remove all attached pool nodes.
	var feedback = p.combat.get_node("HitFeedback")
	feedback._spawn_impact(Vector2.ZERO, Vector2.RIGHT, 72, 1, false, 0)
	var owned = feedback._impact_pool[0]
	feedback.queue_free()
	await process_frame
	await process_frame
	if not check(not is_instance_valid(owned), "Removing HitFeedback must free attached pooled impacts"): return
	var adapter := Node.new()
	adapter.set_script(load("res://scenes/vfx/particles/movement_particles.gd"))
	adapter.actor_path = p.get_path()
	world.add_child(adapter)
	await process_frame
	adapter.set_physics_process(false)
	adapter._spawn_pooled_dust(Vector2.ZERO)
	var dust = adapter._dust_pool[0]
	var ambient = adapter.ambient
	var dash = adapter.dash
	adapter.queue_free()
	await process_frame
	await process_frame
	if not check(not is_instance_valid(dust) and not is_instance_valid(ambient) and not is_instance_valid(dash), "Removing movement VFX must release owned dust, ambient and dash"): return
	# A new normal attack after cancellation cannot inherit the third-hit brush variant.
	var slash = p.combat.slash
	for i in 3:
		slash.play_slash(Vector2.RIGHT, false, "NORMAL")
		slash.stop()
	if not check(slash._horizontal_pool[2].variant_name == "standard", "Normal slash variant is explicit; only THIRD selects torn brush"): return
	var manager = root.get_node("GameManager")
	manager.unlocked_skills.erase("dash")
	var station = load("res://scenes/progression/upgrades/upgrade_station.tscn").instantiate()
	world.add_child(station)
	station.nearby = p
	station.request_quiz()
	if not check(p.menu_input_lock >= 0.35, "Skill-station VFX cue must isolate input for its entire delay"): return
	station.queue_free()
	await process_frame
	await create_timer(0.45, true, false, true).timeout
	if not check(not manager.upgrade_dialog_open and not has_group("gameplay_modal"), "Removing a pending station releases input and cannot open a late quiz"): return
	var dying_station = load("res://scenes/progression/upgrades/upgrade_station.tscn").instantiate()
	world.add_child(dying_station)
	dying_station.nearby = p
	dying_station.request_quiz()
	p.is_dead = true
	await create_timer(0.45, true, false, true).timeout
	if not check(not manager.upgrade_dialog_open and not has_group("gameplay_modal"), "Death during the cue cancels the pending question"): return
	print("PASS: v1.3 owned impact/dust/emitter cleanup, explicit slash variant, station cue lock/removal/death")
	world.queue_free()
	await process_frame
	await process_frame
	quit()

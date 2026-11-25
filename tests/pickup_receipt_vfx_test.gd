extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, text: String) -> void:
	if not ok: failures += 1; push_error(text)
func run() -> void:
	var path := "res://scenes/vfx/environment/pickup_receipt.gd"
	if not ResourceLoader.exists(path):
		push_error("Need finite clean receipt replacing the old expanding aura"); quit(1); return
	var probe = load(path).new()
	if not probe.has_method("fragment_progress"):
		probe.free()
		push_error("Pickup fragments need staggered arrival instead of all reaching Sam together")
		quit(1); return
	check(probe.fragment_progress(0,0.65) == 1.0 and probe.fragment_progress(6,0.65) < 1.0,"First fragment arrives while the last is still travelling")
	check(probe.fragment_progress(6,0.95) == 1.0,"All fragments settle before the receipt expires")
	check(probe.fragment_progress(6,0.0) == 0.0,"Delayed fragments stay at their source until launch")
	if not probe.has_method("fragment_tip_points"):
		probe.free(); push_error("Pickup tips must skip collapsed and subpixel travel")
		quit(1); return
	check(probe.fragment_tip_points(Vector2(14.8601904,-17),Vector2(14.8601904,-17),1.0).is_empty(),"Coincident eased head/tail cannot produce a shard polygon")
	check(probe.fragment_tip_points(Vector2(0.000001,0),Vector2.ZERO,1.0).is_empty(),"Subpixel travel stays silent instead of normalizing an unstable direction")
	check(probe.fragment_tip_points(Vector2(5,0),Vector2.ZERO,1.0).size() == 4,"Visible moving fragments still have a four-point tip")
	probe.free()
	var gm = root.get_node("GameManager")
	var world := Node2D.new(); root.add_child(world); current_scene = world
	var actor := Node2D.new(); actor.add_to_group("player"); actor.position = Vector2(120,40); world.add_child(actor)
	# Eased launch may still round to the exact source at this positive phase.
	var original_position := actor.position
	actor.position = Vector2(20,0)
	var edge_cue = load(path).new(); actor.add_child(edge_cue)
	edge_cue.set_process(false); edge_cue.age = 0.036008; edge_cue.queue_redraw()
	await process_frame; await process_frame
	edge_cue.free(); actor.position = original_position
	var original_gold: int = gm.gold
	var pickups: Array[Node] = []
	for kind in ["research_data", "experimental_gloves", "ultimate_core", "gold_chest"]:
		var item = load("res://scenes/levels/hanoi_research/research_data.tscn").instantiate()
		item.data_id = "vfx_test_"+kind; item.reward_type = kind; item.gold_reward = 11
		gm.set_meta("collected_"+item.data_id,false)
		world.add_child(item); item.set_process(false); pickups.append(item)
		check(actor.get_child_count() == 0,"Unaccepted pickup is silent")
		item._start_open_sequence(actor)
		check(item._collected and gm.gold == original_gold+11,"Original accepted reward remains immediate and unchanged")
		original_gold = gm.gold
		var cue = actor.get_node_or_null("PickupReceipt")
		check(cue != null and paused,"Receipt exists while original popup pauses gameplay")
		if cue == null: continue
		var age: float = cue.age
		for i in 4: await process_frame
		check(cue.age == age,"Pause freezes receipt despite ancestor processing mode")
		item._start_open_sequence(actor)
		check(gm.gold == original_gold and actor.get_child_count() == 1,"Repeated open cannot replay receipt or grant gold twice")
		for modal in get_nodes_in_group("gameplay_modal"):
			if modal.has_method("close"): modal.close()
		cue.set_process(false); cue._process(0.25)
		check(cue.age > age,"Receipt advances after presentation closes")
		cue._process(5.0); await process_frame
		check(actor.get_child_count() == 0,"Receipt is finite and self-cleans")
		var restored = load("res://scenes/levels/hanoi_research/research_data.tscn").instantiate()
		restored.data_id = item.data_id; restored.reward_type = kind; world.add_child(restored)
		check(restored._collected and actor.get_child_count() == 0 and gm.gold == original_gold,"Loading a collected relic has no acceptance replay or reward duplication")
	var cue = load(path).new(); cue.source_position = Vector2.ZERO; actor.add_child(cue)
	cue.set_process(false); actor.position += Vector2(600,0); cue._process(0.02); await process_frame
	check(not is_instance_valid(cue),"Teleport cancels the receipt instead of dragging a long trail")
	cue = load(path).new(); actor.add_child(cue); actor.queue_free(); await process_frame
	check(not is_instance_valid(cue),"Receipt ownership follows removed target")
	world.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: all four real pickup rewards, popup pause, repeat/restore silence, finite lifetime, teleport and target removal")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _bench_room(room_id: String, frames_count: int = 120) -> Dictionary:
	set_meta("opening_start_room", room_id)
	var packed := load("res://scenes/main/main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	for i in range(4):
		await process_frame

	var t0 := Time.get_ticks_usec()
	for i in range(frames_count):
		await physics_frame
	var elapsed_us := Time.get_ticks_usec() - t0
	var avg_ms := float(elapsed_us) / (float(frames_count) * 1000.0)
	var objs := Performance.get_monitor(Performance.OBJECT_COUNT)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var mem_static := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)

	main.queue_free()
	await process_frame
	await process_frame
	return {
		"room": room_id,
		"avg_ms": avg_ms,
		"objs": objs,
		"orphans": orphans,
		"mem_mb": mem_static,
	}


func _run() -> void:
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.set_meta("s1_color_unlocked", true)
		gm.set_meta("s1_intro_shown", true)
		gm.set_meta("r02_checkpoint_intro_shown", true)
		gm.set_meta("r03_entry_intro_shown", true)

	var r06 := await _bench_room("Danang_R06", 120)
	var r03 := await _bench_room("Hanoi_R03", 120)
	print("BENCH_R06: avg_ms=%.3f objs=%d orphans=%d mem_mb=%.2f" % [r06["avg_ms"], r06["objs"], r06["orphans"], r06["mem_mb"]])
	print("BENCH_R03: avg_ms=%.3f objs=%d orphans=%d mem_mb=%.2f" % [r03["avg_ms"], r03["objs"], r03["orphans"], r03["mem_mb"]])
	quit(0)

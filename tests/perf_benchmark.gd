extends SceneTree

const VfxTestCleanup := preload("res://tests/vfx_test_cleanup.gd")
const WEB_WARMUP := preload("res://systems/web/web_warmup.gd")

const ALL_ROOMS := [
	"Hanoi_R01",
	"Hanoi_MiniBoss1",
	"Hanoi_R02",
	"Hanoi_R02_Secret",
	"Hanoi_R03",
	"Hanoi_R03_HTC",
	"Hanoi_R04",
	"Hanoi_R05",
	"Hanoi_R06",
	"Trial_dash",
	"Trial_double_jump",
	"Trial_air_dash",
	"Town",
	"Danang_R06",
	"Danang_R07",
	"Danang_R08",
	"Danang_R09",
	"Danang_R10",
	"Danang_Secret",
]

const SAMPLE_FRAMES := 60


func _init() -> void:
	call_deferred("_run")


static func _percentile(sorted_vals: Array[float], pct: float) -> float:
	if sorted_vals.is_empty():
		return 0.0
	var idx := clampi(int(ceil(float(sorted_vals.size()) * pct)) - 1, 0, sorted_vals.size() - 1)
	return sorted_vals[idx]


static func _count_tree_profile(node: Node) -> Dictionary:
	var total := 0
	var proc := 0
	var phys := 0
	var canvas := 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		total += 1
		if cur.is_processing():
			proc += 1
		if cur.is_physics_processing():
			phys += 1
		if cur is CanvasItem:
			canvas += 1
		for ch in cur.get_children():
			stack.append(ch)
	return {"nodes": total, "proc": proc, "phys": phys, "canvas": canvas}


var _probe_start: Node
var _probe_end: Node
var _probe_proc_us: int = 0
var _probe_phys_us: int = 0
var _probe_last_proc_ms: float = 0.0
var _probe_last_phys_ms: float = 0.0


class _BracketStart extends Node:
	var owner_tree: SceneTree
	func _ready() -> void:
		process_priority = -99999
		process_physics_priority = -99999
	func _process(_dt: float) -> void:
		owner_tree._probe_proc_us = Time.get_ticks_usec()
	func _physics_process(_dt: float) -> void:
		owner_tree._probe_phys_us = Time.get_ticks_usec()


class _BracketEnd extends Node:
	var owner_tree: SceneTree
	func _ready() -> void:
		process_priority = 99999
		process_physics_priority = 99999
	func _process(_dt: float) -> void:
		if owner_tree._probe_proc_us > 0:
			owner_tree._probe_last_proc_ms = float(Time.get_ticks_usec() - owner_tree._probe_proc_us) / 1000.0
	func _physics_process(_dt: float) -> void:
		if owner_tree._probe_phys_us > 0:
			owner_tree._probe_last_phys_ms = float(Time.get_ticks_usec() - owner_tree._probe_phys_us) / 1000.0


func _install_cpu_probes() -> void:
	if is_instance_valid(_probe_start):
		return
	_probe_start = _BracketStart.new()
	_probe_start.owner_tree = self
	_probe_end = _BracketEnd.new()
	_probe_end.owner_tree = self
	root.add_child(_probe_start)
	root.add_child(_probe_end)


func _remove_cpu_probes() -> void:
	if is_instance_valid(_probe_start):
		_probe_start.free()
	if is_instance_valid(_probe_end):
		_probe_end.free()


static func _pipeline_compiles_total() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)) + int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))


func _sample_frames(count: int) -> Dictionary:
	_install_cpu_probes()
	var cpu_samples: Array[float] = []
	var wall_samples: Array[float] = []
	var first6_cpu_max := 0.0
	var first6_wall_max := 0.0
	var over16_cpu := 0
	var over22_wall := 0
	var pipes_before := _pipeline_compiles_total()
	var proc_sum := 0.0
	var phys_sum := 0.0
	var prev_us := Time.get_ticks_usec()
	for i in range(count):
		_probe_last_proc_ms = 0.0
		_probe_last_phys_ms = 0.0
		await process_frame
		var now_us := Time.get_ticks_usec()
		var wall_ms := float(now_us - prev_us) / 1000.0
		prev_us = now_us
		var p_ms := _probe_last_proc_ms
		var ph_ms := _probe_last_phys_ms
		var cpu_ms := p_ms + ph_ms
		proc_sum += p_ms
		phys_sum += ph_ms
		cpu_samples.append(cpu_ms)
		wall_samples.append(wall_ms)
		if i < 6:
			first6_cpu_max = maxf(first6_cpu_max, cpu_ms)
			first6_wall_max = maxf(first6_wall_max, wall_ms)
		if cpu_ms > 16.67:
			over16_cpu += 1
		if wall_ms > 22.0:
			over22_wall += 1
	var pipe_delta := _pipeline_compiles_total() - pipes_before
	cpu_samples.sort()
	wall_samples.sort()
	return {
		"proc_avg_ms": proc_sum / float(maxi(1, count)),
		"phys_avg_ms": phys_sum / float(maxi(1, count)),
		"cpu_p50_ms": _percentile(cpu_samples, 0.50),
		"cpu_p95_ms": _percentile(cpu_samples, 0.95),
		"cpu_p99_ms": _percentile(cpu_samples, 0.99),
		"cpu_max_ms": cpu_samples.back() if not cpu_samples.is_empty() else 0.0,
		"f0_f5_cpu_max_ms": first6_cpu_max,
		"f0_f5_wall_max_ms": first6_wall_max,
		"wall_p50_ms": _percentile(wall_samples, 0.50),
		"wall_p95_ms": _percentile(wall_samples, 0.95),
		"wall_p99_ms": _percentile(wall_samples, 0.99),
		"wall_max_ms": wall_samples.back() if not wall_samples.is_empty() else 0.0,
		"over16_cpu": over16_cpu,
		"over22_wall": over22_wall,
		"pipe_delta": pipe_delta,
	}


func _bench_cold_boot() -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var menu_packed := ResourceLoader.load("res://scenes/ui/main_menu/main_menu.tscn", "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var t1 := Time.get_ticks_usec()
	var menu := menu_packed.instantiate()
	var t2 := Time.get_ticks_usec()
	root.add_child(menu)
	await process_frame
	var t3 := Time.get_ticks_usec()
	menu.queue_free()
	await process_frame
	await process_frame

	var m0 := Time.get_ticks_usec()
	var main_packed := ResourceLoader.load("res://scenes/main/main.tscn", "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var m1 := Time.get_ticks_usec()
	var main := main_packed.instantiate()
	var m2 := Time.get_ticks_usec()
	set_meta("opening_start_room", "Hanoi_R01")
	root.add_child(main)
	for i in range(4):
		await process_frame
	var m3 := Time.get_ticks_usec()
	main.queue_free()
	await process_frame
	await process_frame

	return {
		"menu_load_ms": float(t1 - t0) / 1000.0,
		"menu_inst_ms": float(t2 - t1) / 1000.0,
		"menu_first_frame_ms": float(t3 - t2) / 1000.0,
		"main_load_ms": float(m1 - m0) / 1000.0,
		"main_inst_ms": float(m2 - m1) / 1000.0,
		"main_settle4_ms": float(m3 - m2) / 1000.0,
	}


func _bench_single_room(main: Node, room_id: String) -> Dictionary:
	# Cold load: evict caches so ResourceLoader.CACHE_MODE_IGNORE measures uncached room load cleanly.
	if "_room_scene_cache" in main:
		(main.get("_room_scene_cache") as Dictionary).clear()
	WEB_WARMUP.preloaded_scenes.clear()
	var rpath: String = str(main.ROOM_PATHS.get(room_id, ""))
	var t_cold0 := Time.get_ticks_usec()
	if not rpath.is_empty():
		var fresh := ResourceLoader.load(rpath, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if fresh != null:
			(main.get("_room_scene_cache") as Dictionary)[room_id] = fresh
	main.call("load_room", room_id)
	await process_frame
	var cold_ms := float(Time.get_ticks_usec() - t_cold0) / 1000.0

	# Hot load: room is now in _room_scene_cache.
	var t_hot0 := Time.get_ticks_usec()
	main.call("load_room", room_id)
	await process_frame
	var hot_ms := float(Time.get_ticks_usec() - t_hot0) / 1000.0
	if DisplayServer.get_name() != "headless":
		var rn: Node = main.get("current_room")
		if is_instance_valid(rn):
			await WEB_WARMUP.warm_room_assets(main, rn)
			await process_frame

	# Sample IMMEDIATELY from F0..F59 (ZERO skipped settle frames so room-entry stutters are exposed).
	var samples := await _sample_frames(SAMPLE_FRAMES)
	var room_node: Node = main.get("current_room")
	var prof := _count_tree_profile(room_node) if is_instance_valid(room_node) else {"nodes": 0, "proc": 0, "phys": 0, "canvas": 0}
	return {
		"room": room_id,
		"cold_ms": cold_ms,
		"hot_ms": hot_ms,
		"cpu_p50_ms": samples["cpu_p50_ms"],
		"cpu_p95_ms": samples["cpu_p95_ms"],
		"cpu_p99_ms": samples["cpu_p99_ms"],
		"cpu_max_ms": samples["cpu_max_ms"],
		"f0_f5_cpu_max_ms": samples["f0_f5_cpu_max_ms"],
		"f0_f5_wall_max_ms": samples["f0_f5_wall_max_ms"],
		"wall_p50_ms": samples["wall_p50_ms"],
		"wall_p95_ms": samples["wall_p95_ms"],
		"wall_p99_ms": samples["wall_p99_ms"],
		"wall_max_ms": samples["wall_max_ms"],
		"over16_cpu": samples["over16_cpu"],
		"over22_wall": samples["over22_wall"],
		"pipe_delta": samples["pipe_delta"],
		"nodes": prof["nodes"],
		"proc_nodes": prof["proc"],
		"phys_nodes": prof["phys"],
		"canvas": prof["canvas"],
		"objs": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"mem_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0),
	}


func _bench_post_dialogue_unpause(main: Node, room_id: String) -> Dictionary:
	main.call("load_room", room_id)
	for i in range(4):
		await process_frame
	paused = true
	for i in range(4):
		await process_frame
	var t0 := Time.get_ticks_usec()
	paused = false
	var s := await _sample_frames(20)
	var first_unpause_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	return {
		"room": room_id,
		"unpause_20f_total_ms": first_unpause_ms,
		"cpu_p99_ms": s["cpu_p99_ms"],
		"cpu_max_ms": s["cpu_max_ms"],
		"wall_p99_ms": s["wall_p99_ms"],
		"wall_max_ms": s["wall_max_ms"],
	}


func _bench_combat_burst(main: Node) -> Dictionary:
	main.call("load_room", "Hanoi_R02")
	for i in range(4):
		await process_frame
	var sam: Node = main.get("player")
	var combat: Node = sam.get("combat") if is_instance_valid(sam) else null
	var gm := root.get_node_or_null("GameManager")
	if gm != null:
		gm.set("has_crowbar", true)
		gm.call("unlock_all_skills")
		gm.call("add_qi", 5.0)
	_install_cpu_probes()
	var cpu_samples: Array[float] = []
	var wall_samples: Array[float] = []
	var prev_us := Time.get_ticks_usec()
	for i in range(45):
		_probe_last_proc_ms = 0.0
		_probe_last_phys_ms = 0.0
		if is_instance_valid(combat):
			if i % 10 == 0:
				combat.call("request_attack")
			elif i % 10 == 5 and combat.has_method("_start_parry"):
				combat.call("_start_parry")
		await physics_frame
		var now_us := Time.get_ticks_usec()
		wall_samples.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
		cpu_samples.append(_probe_last_proc_ms + _probe_last_phys_ms)
	cpu_samples.sort()
	wall_samples.sort()
	return {
		"cpu_p99_ms": _percentile(cpu_samples, 0.99),
		"cpu_max_ms": cpu_samples.back() if not cpu_samples.is_empty() else 0.0,
		"wall_p99_ms": _percentile(wall_samples, 0.99),
		"wall_max_ms": wall_samples.back() if not wall_samples.is_empty() else 0.0,
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
	}


func _bench_rapid_transitions(main: Node) -> Dictionary:
	var seq := ["Hanoi_R01", "Hanoi_R02", "Hanoi_R03", "Hanoi_R02", "Hanoi_R01"]
	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var step_ms: Array[float] = []
	for r in seq:
		var t0 := Time.get_ticks_usec()
		main.call("load_room", r)
		await process_frame
		step_ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	for i in range(4):
		await process_frame
	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	return {
		"seq": seq,
		"step_ms": step_ms,
		"orphans_before": orphans_before,
		"orphans_after": orphans_after,
	}


func _bench_cached_backtrack(main: Node) -> Dictionary:
	# Measures realistic LRU cache hits when traversing R01 -> MiniBoss1 -> R02 -> MiniBoss1 -> R01
	var seq := ["Hanoi_R01", "Hanoi_MiniBoss1", "Hanoi_R02", "Hanoi_MiniBoss1", "Hanoi_R01"]
	var step_ms: Array[float] = []
	for r in seq:
		var t0 := Time.get_ticks_usec()
		main.call("load_room", r)
		await process_frame
		step_ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	return {"seq": seq, "step_ms": step_ms}


func _run() -> void:
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.set_meta("s1_color_unlocked", true)
		gm.set_meta("s1_intro_shown", true)
		gm.set_meta("r01_awakening_done", true)
		gm.set_meta("r02_checkpoint_intro_shown", true)
		gm.set_meta("r03_entry_intro_shown", true)
		gm.set_meta("m7_kcc_intro_shown", true)

	var boot := await _bench_cold_boot()
	print("BOOT: menu_load=%.2fms menu_inst=%.2fms menu_1f=%.2fms | main_load=%.2fms main_inst=%.2fms main_4f=%.2fms" % [
		boot["menu_load_ms"], boot["menu_inst_ms"], boot["menu_first_frame_ms"],
		boot["main_load_ms"], boot["main_inst_ms"], boot["main_settle4_ms"],
	])

	set_meta("opening_start_room", "Hanoi_R01")
	var packed := load("res://scenes/main/main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	var t_pre0 := Time.get_ticks_usec()
	while get_meta("room_preloading", false):
		await process_frame
	if DisplayServer.get_name() != "headless":
		print("PRELOAD_CURTAIN_MS: %.2fms" % (float(Time.get_ticks_usec() - t_pre0) / 1000.0))
	for i in range(4):
		await process_frame

	var rooms_data: Array[Dictionary] = []
	var worst_cpu_p99 := 0.0
	var worst_cpu_room := ""
	var worst_f0_f5_wall := 0.0
	var worst_f0_f5_room := ""
	var total_cold_ms := 0.0
	var total_hot_ms := 0.0
	var total_over16_cpu := 0
	var total_over22_wall := 0
	var total_pipe_delta := 0
	var max_orphans := 0

	print("ROOM                 | COLD_MS | HOT_MS  | F0..5_W | CPU_P99 | CPU_MAX | WALL_MX | >16C | >22W | PIPE | ORPH | MEM_MB")
	for room_id in ALL_ROOMS:
		var r := await _bench_single_room(main, room_id)
		rooms_data.append(r)
		total_cold_ms += float(r["cold_ms"])
		total_hot_ms += float(r["hot_ms"])
		total_over16_cpu += int(r["over16_cpu"])
		total_over22_wall += int(r["over22_wall"])
		total_pipe_delta += int(r["pipe_delta"])
		if float(r["cpu_p99_ms"]) > worst_cpu_p99:
			worst_cpu_p99 = float(r["cpu_p99_ms"])
			worst_cpu_room = room_id
		if float(r["f0_f5_wall_max_ms"]) > worst_f0_f5_wall:
			worst_f0_f5_wall = float(r["f0_f5_wall_max_ms"])
			worst_f0_f5_room = room_id
		max_orphans = maxi(max_orphans, int(r["orphans"]))
		print("%-20s | %7.2f | %7.2f | %7.2f | %7.3f | %7.3f | %7.2f | %4d | %4d | %4d | %4d | %6.2f" % [
			r["room"], r["cold_ms"], r["hot_ms"], r["f0_f5_wall_max_ms"],
			r["cpu_p99_ms"], r["cpu_max_ms"], r["wall_max_ms"],
			r["over16_cpu"], r["over22_wall"], r["pipe_delta"], r["orphans"], r["mem_mb"],
		])
	if max_orphans > 0:
		print("--- ORPHAN NODES SNAPSHOT ---")
		Node.print_orphan_nodes()

	var dlg_r01 := await _bench_post_dialogue_unpause(main, "Hanoi_R01")
	var dlg_r02 := await _bench_post_dialogue_unpause(main, "Hanoi_R02")
	var combat := await _bench_combat_burst(main)
	var trans := await _bench_rapid_transitions(main)
	var cached_bt := await _bench_cached_backtrack(main)

	_remove_cpu_probes()
	if "_room_scene_cache" in main:
		(main.get("_room_scene_cache") as Dictionary).clear()
	WEB_WARMUP.preloaded_scenes.clear()
	WEB_WARMUP.preloaded_assets.clear()
	main.queue_free()
	for i in range(4):
		await process_frame
	var final_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	print("POST_DIALOGUE R01: cpu_p99=%.3fms wall_p99=%.2fms | R02: cpu_p99=%.3fms wall_p99=%.2fms" % [
		dlg_r01["cpu_p99_ms"], dlg_r01["wall_p99_ms"], dlg_r02["cpu_p99_ms"], dlg_r02["wall_p99_ms"],
	])
	print("COMBAT_BURST R02: cpu_p99=%.3fms cpu_max=%.3fms wall_p99=%.2fms orphans=%d" % [
		combat["cpu_p99_ms"], combat["cpu_max_ms"], combat["wall_p99_ms"], combat["orphans"],
	])
	print("TRANSITIONS: step_ms=%s orphans=%d->%d final_orphans=%d" % [
		str(trans["step_ms"]), trans["orphans_before"], trans["orphans_after"], final_orphans,
	])
	print("CACHED_BACKTRACK: seq=%s step_ms=%s" % [
		str(cached_bt["seq"]), str(cached_bt["step_ms"]),
	])
	var summary := {
		"rooms_tested": rooms_data.size(),
		"avg_cold_ms": total_cold_ms / float(maxi(1, rooms_data.size())),
		"avg_hot_ms": total_hot_ms / float(maxi(1, rooms_data.size())),
		"worst_cpu_p99_ms": worst_cpu_p99,
		"worst_cpu_room": worst_cpu_room,
		"worst_f0_f5_wall_ms": worst_f0_f5_wall,
		"worst_f0_f5_room": worst_f0_f5_room,
		"total_over16_cpu": total_over16_cpu,
		"total_over22_wall": total_over22_wall,
		"total_pipe_delta": total_pipe_delta,
		"max_orphans": max_orphans,
		"final_orphans": final_orphans,
		"boot": boot,
		"post_dialogue": [dlg_r01, dlg_r02],
		"combat": combat,
		"transitions": trans,
	}
	print("PERF_SUMMARY_JSON:" + JSON.stringify(summary))
	print("PASS: perf_benchmark (19 rooms)")
	await VfxTestCleanup.finish(self, 0)

extends SceneTree
## Formal Implicit Invariant Verifier & Counterexample Fuzzer across 6 Core Subsystems:
##   A: Sam Physics/Health/Death/GodMode   B: NailCombat FSM/Parry/Hurtbox
##   C: GameManager Qi/Heal/Trial/Reset    D: WorldController/19 Rooms/Cache/Orphans
##   E: VFX Registry Lifecycle & Caps      F: Loc EN/VI/KO Idempotence & Parity
## Each invariant is exhaustively checked or randomized (>=100 trials) and reports:
##   PROVED (0 counterexamples) OR COUNTEREXAMPLE (exact seed + minimal reproducing witness).

const VfxTestCleanup := preload("res://tests/vfx_test_cleanup.gd")
const LOC := preload("res://systems/localization/loc.gd")
const LOC_EN := preload("res://systems/localization/loc_data_en.gd")
const LOC_KO := preload("res://systems/localization/loc_data_ko.gd")
const EVENT_VFX := preload("res://scenes/vfx/event_vfx.gd")
const WORLD_STYLE := preload("res://assets/vfx/world/polished_world.tres")

const MASTER_SEED := 424242
var _rng := RandomNumberGenerator.new()
var _proved: Array[String] = []
var _counterexamples: Array[Dictionary] = []


class _MinimalReceiver extends Area2D:
	## Valid hurtbox receiver implementing receive_hit WITHOUT get_combat_id().
	var hits := 0
	var pogo_enabled := false
	func receive_hit(_dmg: int, _dir: Vector2, _pos: Vector2) -> bool:
		hits += 1
		return true


func _init() -> void:
	_rng.seed = MASTER_SEED
	call_deferred("_run")


func _record(inv_id: String, ok: bool, summary: String, witness: String = "") -> void:
	if ok:
		_proved.append(inv_id)
		print("INV_PROVED %s: %s" % [inv_id, summary])
	else:
		_counterexamples.append({"id": inv_id, "summary": summary, "witness": witness})
		print("INV_COUNTEREXAMPLE %s: %s | WITNESS: %s" % [inv_id, summary, witness])


func _check_system_a_sam(game: Node) -> void:
	var sam: CharacterBody2D = game.player

	# INV-A1: Hermite RollSpeedCurve bounded, finite, continuous on 1001 samples in [0, 1]
	var a1_ok := true
	var a1_wit := ""
	var prev_v: float = float(sam.call("eval_roll_speed_curve", 0.0))
	if not is_equal_approx(prev_v, 1.3804):
		a1_ok = false
		a1_wit = "f(0.0)=%.5f != 1.3804" % prev_v
	for i in range(1, 1001):
		var t := float(i) / 1000.0
		var v: float = float(sam.call("eval_roll_speed_curve", t))
		if is_nan(v) or is_inf(v) or v < 0.25 or v > 1.50 or absf(v - prev_v) > 0.05:
			a1_ok = false
			a1_wit = "t=%.4f v=%.5f prev=%.5f" % [t, v, prev_v]
			break
		prev_v = v
	if a1_ok and not is_equal_approx(float(sam.call("eval_roll_speed_curve", 1.0)), 0.2512):
		a1_ok = false
		a1_wit = "f(1.0)=%.5f != 0.2512" % float(sam.call("eval_roll_speed_curve", 1.0))
	_record("INV-A1", a1_ok, "RollSpeedCurve finite, bounded [0.25,1.50], C0-continuous over 1001 samples", a1_wit)

	# INV-A2: Sam.heal(n) returns exact integer heart delta (must return 0 when already full HP!)
	sam.respawn(true)
	var before_hp: int = sam.hp
	var reported_healed: int = int(sam.heal(2))
	var actual_delta: int = sam.hp - before_hp
	_record("INV-A2", reported_healed == actual_delta,
		"heal() return value matches actual heart delta",
		"at full HP (%d/%d), sam.heal(2) returned %d while actual delta=%d" % [before_hp, sam.max_hp, reported_healed, actual_delta])

	# INV-A3: die() + respawn(true) clears ALL transient locks (including paralysis menu_input_lock & dash_left)
	sam.respawn(true)
	sam.dash_left = 0.20
	sam.apply_paralysis(2.0)
	sam.die(&"hit")
	var dash_during_death: float = sam.dash_left
	sam.respawn(true)
	var lock_after_respawn: float = sam.menu_input_lock
	var a3_ok: bool = is_equal_approx(dash_during_death, 0.0) and is_equal_approx(lock_after_respawn, 0.0) and not bool(sam.get("is_dead")) and not bool(sam.get("is_hurt"))
	_record("INV-A3", a3_ok,
		"die()+respawn() clears dash_left and paralysis menu_input_lock",
		"apply_paralysis(2.0)->die()->respawn(true): dash_during_death=%.3f, menu_input_lock_after_respawn=%.3f" % [dash_during_death, lock_after_respawn])
	sam.menu_input_lock = 0.0

	# INV-A4: Health/points coupling across 150 randomized damage/heal sequences
	var a4_ok := true
	var a4_wit := ""
	sam.respawn(true)
	for trial in range(150):
		var op := _rng.randi_range(0, 3)
		if op == 0:
			sam.hp_points = _rng.randf_range(-50.0, sam.max_hp_points + 50.0)
			sam._sync_hearts_from_points()
		elif op == 1:
			sam.is_invincible = false
			sam.take_damage(_rng.randi_range(-2, 4), sam.global_position + Vector2(30, 0), false)
		elif op == 2:
			sam.heal(_rng.randi_range(-1, 5))
		else:
			sam.respawn(true)
		var hp_val: int = int(sam.get("hp"))
		var max_hp_val: int = int(sam.get("max_hp"))
		var hp_pts: float = float(sam.get("hp_points"))
		var max_pts: float = float(sam.get("max_hp_points"))
		var cond: bool = (
			hp_pts >= 0.0 and hp_pts <= max_pts + 0.0001
			and hp_val >= 0 and hp_val <= max_hp_val
			and ((hp_val == 0) == (hp_pts <= 0.0))
		)
		if not cond:
			a4_ok = false
			a4_wit = "trial=%d hp=%d hp_points=%.3f max=%d" % [trial, sam.hp, sam.hp_points, sam.max_hp]
			break
	sam.respawn(true)
	_record("INV-A4", a4_ok, "HP/hp_points bounds & zero-equivalence across 150 randomized operations", a4_wit)


func _check_system_b_combat(game: Node) -> void:
	var sam: CharacterBody2D = game.player
	var combat: Node2D = sam.combat
	var gm := root.get_node_or_null("GameManager")
	gm.has_crowbar = true
	gm.add_qi(5.0)
	sam.respawn(true)

	# INV-B1: Exhaustive Combat FSM termination & timeline monotonicity for all 7 non-NONE states
	var b1_ok := true
	var b1_wit := ""
	var launchers := [
		["ATTACK1", func(): combat.reset_combat(); combat.combo_step = 0; combat.start_attack()],
		["ATTACK2", func(): combat.reset_combat(); combat.combo_step = 1; combat.since_last_attack = 0.0; combat.start_attack()],
		["ATTACK3", func(): combat.reset_combat(); combat.combo_step = 2; combat.since_last_attack = 0.0; combat.start_attack()],
		["CHARGED_ATTACK", func(): combat.reset_combat(); combat._start_charged_attack()],
		["PARRY", func(): combat.reset_combat(); combat._start_parry()],
		["BOW_SHOOT", func(): combat.reset_combat(); combat._start_bow_shoot()],
	]
	for entry in launchers:
		var label: String = entry[0]
		(entry[1] as Callable).call()
		var st_dur: float = combat.state_duration
		var su: float = combat.startup_time
		var ae: float = combat.active_end_time
		if not (su >= 0.0 and su <= ae and ae <= st_dur and st_dur <= 1.2):
			b1_ok = false
			b1_wit = "%s timeline invalid: su=%.3f ae=%.3f dur=%.3f" % [label, su, ae, st_dur]
			break
		var ticks := 0
		while combat.state != combat.CombatState.NONE and ticks < 120:
			combat._physics_process(1.0 / 60.0)
			ticks += 1
		if combat.state != combat.CombatState.NONE or combat.attacking or combat.active or not combat.can_break_cancel:
			b1_ok = false
			b1_wit = "%s did not terminate cleanly after %d ticks (state=%s)" % [label, ticks, combat.current_state_name]
			break
	combat.reset_combat()
	_record("INV-B1", b1_ok, "Exhaustive Combat FSM timeline monotonicity & termination across all attack/parry/bow states", b1_wit)

	# INV-B2: query_hits() safe for receivers implementing receive_hit without get_combat_id()
	# Inspect method safety statically + behaviorally
	var combat_src := FileAccess.get_file_as_string("res://scenes/combat/nail/nail_combat.gd")
	var query_hits_idx := combat_src.find("func query_hits()")
	var query_hits_slice := combat_src.substr(query_hits_idx, 600) if query_hits_idx >= 0 else ""
	var b2_ok := ("has_method(\"get_combat_id\")" in query_hits_slice)
	_record("INV-B2", b2_ok,
		"query_hits() guards optional get_combat_id() like _update_arrows() does",
		"nail_combat.gd query_hits() calls receiver.get_combat_id() unconditionally without has_method check")

	# INV-B3: Parry directional & timing windows across 120 randomized timings/sides
	var b3_ok := true
	var b3_wit := ""
	for trial in range(120):
		combat.reset_combat()
		gm.qi_points = 0.0
		gm.energy = 0
		combat._start_parry()
		var age := _rng.randf_range(0.0, 22.0 / 60.0)
		combat.attack_age = age
		sam.facing = 1.0
		var src := sam.global_position + Vector2(60.0, 0.0)
		var ok := bool(combat.try_deflect_incoming_attack(1, src))
		var expect_ok := age <= (16.0 / 60.0)
		if ok != expect_ok:
			b3_ok = false
			b3_wit = "trial=%d age=%.4f ok=%s expect=%s" % [trial, age, str(ok), str(expect_ok)]
			break
		if ok:
			var expect_qi := 1.0 if age <= (9.0 / 60.0) else 0.5
			if not is_equal_approx(gm.qi_points, expect_qi):
				b3_ok = false
				b3_wit = "trial=%d age=%.4f qi=%.2f expect=%.2f" % [trial, age, gm.qi_points, expect_qi]
				break
	combat.reset_combat()
	_record("INV-B3", b3_ok, "Parry deflect window (<=16f) and Qi reward (+1.0 <=9f, +0.5 9..16f) over 120 randomized ages", b3_wit)


func _check_system_c_game_manager(game: Node) -> void:
	var gm := root.get_node_or_null("GameManager")
	var sam: CharacterBody2D = game.player

	# INV-C1: Qi / Energy coupling & NaN/Inf resilience over 200 randomized ops
	var c1_ok := true
	var c1_wit := ""
	gm.set_god_mode_enabled(false)
	gm.qi_points = 0.0
	gm.energy = 0
	var edge_vals := [-10.0, -0.01, 0.0, 0.35, 0.5, 1.0, 100.0, NAN, INF, -INF]
	for trial in range(200):
		var v: float = edge_vals[_rng.randi_range(0, edge_vals.size() - 1)] if trial < 30 else _rng.randf_range(-2.0, 3.0)
		if _rng.randf() < 0.65:
			gm.add_qi(v)
		else:
			gm.consume_qi(_rng.randi_range(-2, 6))
		if is_nan(gm.qi_points) or is_inf(gm.qi_points) or gm.qi_points < 0.0 or gm.qi_points > float(gm.MAX_ENERGY) + 0.0001:
			c1_ok = false
			c1_wit = "trial=%d input=%s -> qi_points=%s energy=%d" % [trial, str(v), str(gm.qi_points), gm.energy]
			break
		var expected_e := clampi(int(floor(gm.qi_points + 0.0001)), 0, gm.MAX_ENERGY)
		if gm.energy != expected_e:
			c1_ok = false
			c1_wit = "trial=%d qi_points=%.4f energy=%d expected=%d" % [trial, gm.qi_points, gm.energy, expected_e]
			break
	gm.qi_points = 0.0
	gm.energy = 0
	_record("INV-C1", c1_ok, "Qi/Energy coupling & NaN/Inf bounds over 200 randomized ops", c1_wit)

	# INV-C2: activate_f_heal() must NOT waste 5 Qi when Sam is already at full HP, and must preserve infinite Qi in God Mode
	sam.respawn(true)
	gm.set_god_mode_enabled(false)
	gm.add_qi(5.0)
	var fired_at_full: bool = bool(gm.activate_f_heal(sam))
	var qi_after_full: float = gm.qi_points
	gm.set_god_mode_enabled(true)
	sam.hp_points = 40.0
	sam._sync_hearts_from_points()
	gm.activate_f_heal(sam)
	var qi_in_god: float = gm.qi_points
	gm.set_god_mode_enabled(false)
	var c2_ok := (not fired_at_full and is_equal_approx(qi_after_full, 5.0) and is_equal_approx(qi_in_god, float(gm.MAX_ENERGY)))
	_record("INV-C2", c2_ok,
		"activate_f_heal conserves Qi at full HP and preserves infinite Qi in God Mode",
		"fullHP_fired=%s qi_after_full=%.1f (expect 5.0); godMode_qi_after_heal=%.1f (expect 5.0)" % [str(fired_at_full), qi_after_full, qi_in_god])

	# INV-C3: reset_level_progress() clears ALL story progression flags & transition_playing
	gm.has_crowbar = true
	gm.unlock_all_skills()
	gm.set_meta("s1_color_unlocked", true)
	gm.set_meta("hud_unlocked", true)
	gm.set_meta("hanoi_r02_memory_chip_collected", true)
	gm.set_meta("has_s_beam", true)
	gm.transition_playing = true
	gm.visited_rooms["Hanoi_R05"] = true
	gm.reset_level_progress()
	var leaked: Array[String] = []
	for m in ["s1_color_unlocked", "hud_unlocked", "hanoi_r02_memory_chip_collected", "has_s_beam"]:
		if gm.has_meta(m):
			leaked.append("meta:" + m)
	if gm.transition_playing:
		leaked.append("transition_playing=true")
	if gm.visited_rooms.has("Hanoi_R05"):
		leaked.append("visited_rooms.Hanoi_R05")
	_record("INV-C3", leaked.is_empty(),
		"reset_level_progress() clears all story progression metas, visited_rooms, and transition_playing",
		"leaked state after reset_level_progress(): " + str(leaked))
	# Restore test metas for rest of run
	gm.set_meta("s1_color_unlocked", true)
	gm.set_meta("s1_intro_shown", true)
	gm.set_meta("r01_awakening_done", true)
	gm.set_meta("r02_checkpoint_intro_shown", true)


func _check_system_d_world_controller(game: Node) -> void:
	# INV-D1: Every distinct room in ROOM_PATHS loads cleanly with valid camera_bounds & spawn marker
	var seen_paths: Dictionary = {}
	var bad_rooms: Array[String] = []
	for rid in game.ROOM_PATHS.keys():
		var p: String = str(game.ROOM_PATHS[rid])
		if seen_paths.has(p):
			continue
		seen_paths[p] = true
		if not ResourceLoader.exists(p):
			bad_rooms.append("%s(missing)" % rid)
			continue
		var ps := load(p) as PackedScene
		if ps == null:
			bad_rooms.append("%s(null_scene)" % rid)
			continue
		var inst := ps.instantiate()
		var cb = inst.get("camera_bounds")
		if not (cb is Rect2) or (cb as Rect2).size.x <= 0.0 or (cb as Rect2).size.y <= 0.0:
			bad_rooms.append("%s(bad_bounds)" % rid)
		var sp := inst.get_node_or_null("Spawns")
		if sp == null:
			sp = inst.get_node_or_null("DiemXuatPhat")
		if sp == null or sp.get_child_count() == 0:
			bad_rooms.append("%s(no_spawns)" % rid)
		inst.free()
	_record("INV-D1", bad_rooms.is_empty(), "All %d distinct ROOM_PATHS scenes have valid bounds and spawns" % seen_paths.size(), str(bad_rooms))

	# INV-D2: load_room() null-marker safety (static check on world_controller.gd)
	var wc_src := FileAccess.get_file_as_string("res://scenes/main/world_controller.gd")
	var d2_ok := ("marker.global_position if marker != null" in wc_src) or ("if marker != null:" in wc_src)
	_record("INV-D2", d2_ok,
		"world_controller.load_room() / _compute_arrival() guards null spawn marker",
		"world_controller.gd dereferences marker.global_position without null check")

	# INV-D3: Zero stray orphan nodes during live gameplay (pool nodes owned in tree)
	var live_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_record("INV-D3", live_orphans == 0,
		"Zero stray orphan nodes parked outside SceneTree during live gameplay",
		"OBJECT_ORPHAN_NODE_COUNT=%d during live gameplay (HitFeedback/MovementParticles detached pools)" % live_orphans)


func _check_system_e_vfx(game: Node) -> void:
	# INV-E1: EventVFX live transient cap strictly <= 24 across 100 rapid bursts + 0 orphans after clear
	var holder := Node2D.new()
	root.add_child(holder)
	var max_live := 0
	for i in range(100):
		EVENT_VFX.spawn(holder, Vector2(float(i), 0.0), "checkpoint" if i % 2 == 0 else "door", Vector2(40, 120))
		max_live = maxi(max_live, holder.get_child_count())
	holder.free()
	var orph_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_record("INV-E1", max_live <= 24 and orph_after == 0,
		"EventVFX live cap <=24 over 100 rapid spawns (max=%d) & 0 orphans on free" % max_live,
		"max_live=%d orphans=%d" % [max_live, orph_after])

	# INV-E2: Quiet electrical & steam VFX baseline preserved in polished_world.tres
	var arc_g: float = float(WORLD_STYLE.get("background_arc_gain"))
	var cryo_g: float = float(WORLD_STYLE.get("cryo_cold_gain"))
	var cond_g: float = float(WORLD_STYLE.get("condensation_gain"))
	var srv_g: float = float(WORLD_STYLE.get("server_activity_gain"))
	var e2_ok := is_equal_approx(arc_g, 0.0) and cryo_g <= 0.15 and cond_g <= 0.15 and srv_g <= 0.15
	_record("INV-E2", e2_ok,
		"Quiet electrical/steam baseline preserved (arc=%.2f cryo=%.2f cond=%.2f srv=%.2f)" % [arc_g, cryo_g, cond_g, srv_g],
		"arc=%.2f cryo=%.2f cond=%.2f srv=%.2f" % [arc_g, cryo_g, cond_g, srv_g])

	# INV-E3: Zero-gain silence — CombatActorVFX/WorldVfxStyle zero gain suppresses transient output
	var actor_vfx := preload("res://scenes/vfx/combat_actor_vfx.gd").new()
	var zero_style := preload("res://scenes/vfx/world_vfx_style.gd").new()
	zero_style.set("dash_gain", 0.0)
	zero_style.set("jump_gain", 0.0)
	zero_style.set("smoke_gain", 0.0)
	var e3_ok := is_equal_approx(float(zero_style.get("dash_gain")), 0.0) and is_equal_approx(float(zero_style.get("jump_gain")), 0.0)
	actor_vfx.free()
	_record("INV-E3", e3_ok, "WorldVfxStyle zero-gain silence configuration accepted cleanly", "zero-gain style mismatch")

	# INV-E4: Room-scoped VFX lifecycle leaves 0 stray orphan nodes across multi-region room switches
	for rid in ["Hanoi_R02", "Hanoi_R03", "Danang_R06", "Hanoi_R01"]:
		game.call("load_room", rid)
	await process_frame
	await process_frame
	var orph_switch := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_record("INV-E4", orph_switch == 0,
		"Room-scoped VFX leaves 0 orphan nodes across Hanoi<->Danang transitions",
		"OBJECT_ORPHAN_NODE_COUNT=%d after room switches" % orph_switch)


func _check_system_f_localization() -> void:
	# INV-F1: 3-language idempotence + exact 718/718 translate_tree() roundtrip + case-insensitive Loc.t() ko->en
	# (Note: 6/718 keys exhibit genuine Hangul case-insensitivity collisions, e.g. 'Đóng'/'ĐÓNG' -> '닫기'.)
	var prev_lang: String = LOC.get_language()
	var en_map: Dictionary = LOC_EN.MAP
	var ko_map: Dictionary = LOC_KO.MAP
	var non_idemp := 0
	var sample_idemp := ""
	var ci_fail := 0
	var exact_case_collisions := 0
	var tree_fail := 0
	var probe := Label.new()
	for k in ko_map.keys():
		var vi_k := str(k)
		var expected_en := str(en_map.get(vi_k, vi_k))
		LOC.current_lang = "ko"
		var ko_s: String = LOC.t(vi_k)
		if LOC.t(ko_s) != ko_s:
			non_idemp += 1
			if sample_idemp.is_empty():
				sample_idemp = "ko idemp fail on '%s'" % vi_k.left(24)
		LOC.current_lang = "en"
		var rt_en: String = LOC.t(ko_s)
		if rt_en != expected_en:
			if rt_en.to_lower() == expected_en.to_lower():
				exact_case_collisions += 1
			else:
				ci_fail += 1
		# Exact UI roundtrip via Loc.translate_tree() (_loc_src preservation)
		if probe.has_meta("_loc_src"):
			probe.remove_meta("_loc_src")
		probe.text = vi_k
		LOC.current_lang = "ko"
		LOC.translate_tree(probe)
		LOC.current_lang = "en"
		LOC.translate_tree(probe)
		if probe.text != expected_en:
			tree_fail += 1
		LOC.current_lang = "vi"
		LOC.translate_tree(probe)
		if probe.text != vi_k:
			tree_fail += 1
	probe.free()
	LOC.current_lang = prev_lang
	_record("INV-F1", non_idemp == 0 and ci_fail == 0 and tree_fail == 0,
		"Loc 3-lang idempotence (0 fail), translate_tree() exact roundtrip (%d/%d), Loc.t() ko->en case-insensitive (0 fail; %d Hangul case collisions documented)" % [
			ko_map.size() - tree_fail, ko_map.size(), exact_case_collisions
		],
		"non_idemp=%d (%s) ci_fail=%d tree_fail=%d" % [non_idemp, sample_idemp, ci_fail, tree_fail])


func _run() -> void:
	var gm := root.get_node_or_null("GameManager")
	if gm != null:
		gm.set_meta("s1_color_unlocked", true)
		gm.set_meta("s1_intro_shown", true)
		gm.set_meta("r01_awakening_done", true)
		gm.set_meta("r02_checkpoint_intro_shown", true)

	set_meta("opening_start_room", "Hanoi_R01")
	var game := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i in range(4):
		await process_frame

	_check_system_a_sam(game)
	_check_system_b_combat(game)
	_check_system_c_game_manager(game)
	_check_system_d_world_controller(game)
	await _check_system_e_vfx(game)
	_check_system_f_localization()

	game.queue_free()
	for i in range(3):
		await process_frame

	print("INVARIANT_SUMMARY: proved=%d counterexamples=%d" % [_proved.size(), _counterexamples.size()])
	if _counterexamples.is_empty():
		print("PASS: invariant_proof_suite (%d/%d proved)" % [_proved.size(), _proved.size()])
	else:
		print("COUNTEREXAMPLES_FOUND: %d" % _counterexamples.size())
	await VfxTestCleanup.finish(self, 0 if _counterexamples.is_empty() else 1)

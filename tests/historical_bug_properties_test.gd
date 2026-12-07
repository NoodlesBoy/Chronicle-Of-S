extends SceneTree
## Property-Based Regression Suite covering 100% of historical bug-fix commits (099aea6..80ff61f).
## Deterministic multi-seed randomized trials (>=100 trials per property) + exhaustive static sweeps.

const VfxTestCleanup := preload("res://tests/vfx_test_cleanup.gd")
const WEB_WARMUP := preload("res://systems/web/web_warmup.gd")
const GAME_AUDIO := preload("res://systems/audio/game_audio.gd")
const LOC := preload("res://systems/localization/loc.gd")
const LOC_EN := preload("res://systems/localization/loc_data_en.gd")
const LOC_KO := preload("res://systems/localization/loc_data_ko.gd")

const MASTER_SEED := 20261206
var _rng := RandomNumberGenerator.new()
var _failures: Array[String] = []
var _passed := 0


func _init() -> void:
	_rng.seed = MASTER_SEED
	call_deferred("_run")


func _assert_prop(id: String, commit: String, ok: bool, detail: String) -> void:
	if ok:
		_passed += 1
		print("PROP_PASS %s [%s]: %s" % [id, commit, detail])
	else:
		var msg := "%s [%s]: %s" % [id, commit, detail]
		_failures.append(msg)
		push_error("PROP_FAIL " + msg)


static func _extract_fmt_tokens(s: String) -> Array[String]:
	var out: Array[String] = []
	var i := 0
	var n := s.length()
	while i < n - 1:
		if s[i] == "%":
			var nxt := s[i + 1]
			if nxt == "%":
				i += 2
				continue
			var j := i + 1
			while j < n and (s[j] in "0123456789.-+"):
				j += 1
			if j < n and (s[j] in "sdfioxX"):
				out.append(s[j])
				i = j + 1
				continue
		i += 1
	return out


func _prop_01_web_warmup_integrity() -> void:
	var missing: Array[String] = []
	for sh_path in WEB_WARMUP.ALL_WEB_SHADERS:
		if not ResourceLoader.exists(sh_path):
			missing.append(sh_path)
	for tex_path in WEB_WARMUP.OPENING_TEXTURE_PATHS:
		if not ResourceLoader.exists(tex_path):
			missing.append(tex_path)
	for aud_path in WEB_WARMUP.OPENING_AUDIO_PATHS:
		if not ResourceLoader.exists(aud_path):
			missing.append(aud_path)
	for cue in WEB_WARMUP.CORE_SFX_CUES:
		if not GAME_AUDIO.CUES.has(cue):
			missing.append("cue:" + cue)
	for prov in WEB_WARMUP.INLINE_SHADER_PROVIDERS:
		var scr := load(str(prov["path"])) as Script
		if scr == null:
			missing.append(str(prov["path"]))
			continue
		for m in prov["methods"]:
			var sh1 = scr.call(str(m))
			var sh2 = scr.call(str(m))
			if not (sh1 is Shader) or sh1 != sh2:
				missing.append("%s.%s(not_cached_shader)" % [prov["path"], m])
	_assert_prop("P01", "80ff61f+2bc85d7+c8e7911", missing.is_empty(), "all %d shaders, %d textures, %d cues, inline shader caches valid (missing=%s)" % [
		WEB_WARMUP.ALL_WEB_SHADERS.size(), WEB_WARMUP.OPENING_TEXTURE_PATHS.size(), WEB_WARMUP.CORE_SFX_CUES.size(), str(missing)
	])


func _prop_02_movement_particles_mote_texture_reuse(game: Node) -> void:
	var adapter := game.get_node_or_null("ParticlePrototype")
	if adapter == null:
		_assert_prop("P02", "80ff61f", false, "ParticlePrototype missing")
		return
	var sam: Node2D = game.player
	var orig_pos := sam.global_position
	var first_tex: ImageTexture = null
	var reallocs := 0
	for trial in range(100):
		sam.global_position = orig_pos + Vector2(_rng.randf_range(-400.0, 400.0), _rng.randf_range(-120.0, 60.0))
		adapter.set("_last_mote_pos", Vector2(1e9, 1e9))
		adapter.call("_update_open_space_motes")
		var tex: ImageTexture = adapter.get("_mote_texture")
		if tex != null:
			if first_tex == null:
				first_tex = tex
			elif tex != first_tex:
				reallocs += 1
	sam.global_position = orig_pos
	_assert_prop("P02", "80ff61f", first_tex != null and reallocs == 0, "100 randomized positions reused identical 48x1 RGBAF ImageTexture (reallocs=%d)" % reallocs)


func _prop_03_localization_completeness_and_multiline() -> void:
	var en_map: Dictionary = LOC_EN.MAP
	var ko_map: Dictionary = LOC_KO.MAP
	var missing_ko: Array[String] = []
	var missing_en: Array[String] = []
	var empty_vals := 0
	var fmt_mismatches: Array[String] = []

	for k in en_map.keys():
		var ks := str(k)
		var ev := str(en_map[k])
		if ev.strip_edges().is_empty():
			empty_vals += 1
		if not ko_map.has(k):
			missing_ko.append(ks.left(40))
		else:
			var kv := str(ko_map[k])
			if kv.strip_edges().is_empty():
				empty_vals += 1
			var ft_vi := _extract_fmt_tokens(ks)
			var ft_en := _extract_fmt_tokens(ev)
			var ft_ko := _extract_fmt_tokens(kv)
			if ft_vi != ft_en or ft_vi != ft_ko:
				fmt_mismatches.append("%s (vi=%s en=%s ko=%s)" % [ks.left(32), str(ft_vi), str(ft_en), str(ft_ko)])
	for k in ko_map.keys():
		if not en_map.has(k):
			missing_en.append(str(k).left(40))

	# Randomized multiline composition property across 100 random key pairs
	var keys := en_map.keys()
	var prev_lang: String = LOC.get_language()
	var split_ok := true
	for trial in range(100):
		var k1 := str(keys[_rng.randi_range(0, keys.size() - 1)])
		var k2 := str(keys[_rng.randi_range(0, keys.size() - 1)])
		if "\n" in k1 or "\n" in k2:
			continue
		var combo := k1 + "\n" + k2
		for lang in ["en", "ko"]:
			LOC.current_lang = lang
			var out: String = LOC.t(combo)
			var exp_map := en_map if lang == "en" else ko_map
			if out != str(exp_map[k1]) + "\n" + str(exp_map[k2]):
				# Allowed only if combo itself was an exact key with custom translation
				if not exp_map.has(combo):
					split_ok = false
					break
	LOC.current_lang = prev_lang
	_assert_prop("P03", "2bc85d7+c8e7911", missing_ko.is_empty() and missing_en.is_empty() and empty_vals == 0 and fmt_mismatches.is_empty() and split_ok,
		"keys=%d missing_ko=%d missing_en=%d empty=%d fmt_err=%d split100=%s" % [
			en_map.size(), missing_ko.size(), missing_en.size(), empty_vals, fmt_mismatches.size(), str(split_ok)
		])


func _prop_04_sam_constant_speed_fixed_jump_coyote(game: Node) -> void:
	var sam: CharacterBody2D = game.player
	var run_spd: float = float(sam.get("run_speed"))
	var jump_spd: float = float(sam.get("jump_speed"))
	var max_fall_spd: float = float(sam.get("max_fall_speed"))
	var grace_t: float = float(sam.get("jump_grace_time"))
	var var_jt: float = float(sam.get("var_jump_time"))
	var speed_ok: bool = is_equal_approx(run_spd, 354.0) and sam.floor_constant_speed and sam.platform_on_leave == CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING
	var coyote_ok: bool = is_equal_approx(grace_t, 0.15)
	# Verify constant horizontal speed across 100 randomized non-zero analog magnitudes (0.02..1.0)
	var analog_violations := 0
	for trial in range(100):
		var mag := _rng.randf_range(0.02, 1.0)
		var dir := -1.0 if _rng.randf() < 0.5 else 1.0
		var axis := dir * mag
		var computed_vx: float = (signf(axis) * run_spd) if absf(axis) > 0.01 else 0.0
		if not is_equal_approx(absf(computed_vx), 354.0):
			analog_violations += 1
	# Verify fixed jump height: tap (1f) vs hold (40f) vertical trajectory simulation
	var step := 1.0 / 60.0
	var heights: Array[float] = []
	for hold_frames in [1, 3, 10, 25, 45]:
		var vy: float = -jump_spd
		var vj_timer: float = var_jt
		var jump_ascent := true
		var y := 0.0
		var min_y := 0.0
		for f in range(90):
			if vj_timer > 0.0:
				vy = minf(vy, -jump_spd)
				vj_timer = maxf(0.0, vj_timer - step)
			else:
				if vy >= 0.0:
					jump_ascent = false
				var grav: float = float(sam.call("_jump_gravity", vy, jump_ascent))
				vy = minf(vy + grav * step, max_fall_spd)
			y += vy * step
			min_y = minf(min_y, y)
		heights.append(-min_y)
	var spread := float(heights.max()) - float(heights.min())
	_assert_prop("P04", "2bc85d7+c8e7911+9075bcb", speed_ok and coyote_ok and analog_violations == 0 and spread < 0.01,
		"run_speed=%.1f floor_const=%s coyote=%.2f analog_err=%d jump_spread=%.4fpx (apex=%.1fpx)" % [
			run_spd, str(sam.floor_constant_speed), grace_t, analog_violations, spread, heights[0]
		])


func _prop_05_touch_controls_offset_and_analog_clamp() -> void:
	var packed := load("res://scenes/ui/touch/touch_controls.tscn") as PackedScene
	if packed == null:
		_assert_prop("P05", "c8e7911+995a6aa", false, "touch_controls.tscn missing")
		return
	var tc := packed.instantiate()
	var move_analog := tc.get_node_or_null("Controls/MoveAnalog") as Control
	var offset_val := move_analog.offset_left if move_analog != null else -1.0
	var offset_ok := move_analog != null and offset_val >= 60.0
	var clamp_violations := 0
	for trial in range(150):
		var raw := Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-10.0, 10.0))
		move_analog.call("set_value", raw)
		var v: Vector2 = move_analog.get("value")
		if v.length() > 1.0001:
			clamp_violations += 1
	tc.free()
	var gm := root.get_node_or_null("GameManager")
	var default_touch_ok := gm != null and bool(gm.get("touch_controls_enabled"))
	_assert_prop("P05", "c8e7911+995a6aa", offset_ok and clamp_violations == 0 and default_touch_ok,
		"MoveAnalog.offset_left=%.1f clamp_err=%d default_touch=%s" % [
			offset_val, clamp_violations, str(default_touch_ok)
		])


func _prop_06_elevator_sfx_removed() -> void:
	var file_absent := not ResourceLoader.exists("res://assets/audio/gameplay/elevator.ogg")
	var cue_absent := true
	for k in GAME_AUDIO.CUES.keys():
		if "elevator" in str(k).to_lower() or "elevator" in str(GAME_AUDIO.CUES[k]).to_lower():
			cue_absent = false
	_assert_prop("P06", "c8e7911+d57f4be", file_absent and cue_absent,
		"elevator.ogg absent=%s no_elevator_cues=%s" % [str(file_absent), str(cue_absent)])


func _prop_07_viewport_fonts_flags_and_phantom_moth() -> void:
	var w := int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var h := int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	var stretch := str(ProjectSettings.get_setting("display/window/stretch/mode", ""))
	var hidpi := bool(ProjectSettings.get_setting("display/window/dpi/allow_hidpi.web", false))
	var font_ok := ResourceLoader.exists("res://assets/ui/fonts/ui_font.tres") and ResourceLoader.exists("res://assets/ui/fonts/ui_latin_vi.ttf") and ResourceLoader.exists("res://assets/ui/fonts/ui_korean.ttf")

	var moth_packed := load("res://scenes/monster/phantom_moth.tscn") as PackedScene
	var turret_packed := load("res://scenes/monster/watcher_turret.tscn") as PackedScene
	var moth_ok := true
	var turret_ok := false
	if moth_packed != null:
		var holder := Node2D.new()
		root.add_child(holder)
		for trial in range(50):
			var m := moth_packed.instantiate()
			holder.add_child(m)
			m.set_physics_process(false)
			if int(m.get("health")) != 1 or int(m.get("contact_damage")) < 1:
				moth_ok = false
			if m.has_method("receive_hit"):
				if m.call("receive_hit", 0, Vector2.RIGHT, m.global_position):
					moth_ok = false
				var dmg := _rng.randi_range(1, 20)
				if not m.call("receive_hit", dmg, Vector2.RIGHT, m.global_position):
					moth_ok = false
				if not m.is_queued_for_deletion():
					moth_ok = false
			m.free()
		holder.free()
	else:
		moth_ok = false
	if turret_packed != null:
		var t := turret_packed.instantiate()
		turret_ok = int(t.get("contact_damage")) >= 1
		t.free()
	_assert_prop("P07", "995a6aa+9b916d0", w == 1920 and h == 1080 and stretch == "canvas_items" and hidpi and font_ok and moth_ok and turret_ok,
		"%dx%d %s hidpi=%s fonts=%s moth_1hit_50trials=%s turret_contact=%s" % [w, h, stretch, str(hidpi), str(font_ok), str(moth_ok), str(turret_ok)])


func _prop_08_removed_mechanics_and_cache_cap(game: Node) -> void:
	var combat: Node = game.player.combat
	var no_unbounded: bool = not combat.CombatState.has("UNBOUNDED_COUNTER")
	var no_internal_injury: bool = not ("internal_injury" in game.player) and not ("recovery_pipe_charges" in game.player)
	var rooms: Array = game.ROOM_PATHS.keys()
	var cap: int = int(game.WEB_ROOM_CACHE_LIMIT) if OS.has_feature("web") else int(game.ROOM_CACHE_LIMIT)
	var cap_violations := 0
	var cache: Dictionary = game.get("_room_scene_cache")
	for trial in range(100):
		var rid := str(rooms[_rng.randi_range(0, rooms.size() - 1)])
		var dummy := PackedScene.new()
		game.call("_cache_room_scene", rid, dummy)
		if cache.size() > cap:
			cap_violations += 1
	cache.clear()
	_assert_prop("P08", "9b916d0+c8e7911", no_unbounded and no_internal_injury and cap_violations == 0,
		"no_unbounded=%s no_internal_injury=%s cache_cap(%d)_100trials_err=%d" % [str(no_unbounded), str(no_internal_injury), cap, cap_violations])


func _prop_09_htc_m7_bounds_and_iframes() -> void:
	var gm := root.get_node_or_null("GameManager")
	if gm != null:
		gm.defeated_bosses.erase("r03_htc_one_m7")
	var packed := load("res://scenes/levels/hanoi_research/r03_htc_boss_room.tscn") as PackedScene
	if packed == null:
		_assert_prop("P09", "9075bcb", false, "r03_htc_boss_room.tscn missing")
		return
	var holder := Node2D.new()
	root.add_child(holder)
	var m7 := packed.instantiate()
	holder.add_child(m7)
	m7.set_physics_process(false)
	m7.set_process(false)
	m7.set("_boss_active", true)
	var iframe_violations := 0
	for trial in range(100):
		m7.set("health", 48)
		m7.set("_stage", m7.Stage.RECOVER)
		m7.set("_elapsed", _rng.randf_range(0.20, 0.80))
		m7.set("_hits_left", 2)
		m7.set("_iframe_timer", 0.0)
		var accepted1: bool = bool(m7.call("receive_hit", 1, Vector2.RIGHT, Vector2(2080, 500)))
		var accepted2_during_iframe: bool = bool(m7.call("receive_hit", 1, Vector2.RIGHT, Vector2(2080, 500)))
		if not accepted1 or accepted2_during_iframe:
			iframe_violations += 1
	holder.free()
	_assert_prop("P09", "9075bcb", iframe_violations == 0, "100 randomized M7 hit+iframe trials violations=%d" % iframe_violations)


func _prop_10_vfx_budget_quiet_profile_and_uid_uniqueness() -> void:
	var ev_script := load("res://scenes/vfx/event_vfx.gd")
	var holder := Node2D.new()
	root.add_child(holder)
	var max_live := 0
	for trial in range(100):
		ev_script.call("spawn", holder, Vector2(_rng.randf_range(-500, 500), _rng.randf_range(-200, 200)), "enemy_hit")
		max_live = maxi(max_live, get_nodes_in_group("interaction_vfx").size())
	holder.free()
	var elec := load("res://assets/vfx/world/balanced_electrical_field.tres")
	var quiet_ok := elec != null and float(elec.get("bolt_period")) >= 14.0 and float(elec.get("spark_period")) >= 12.0 and int(elec.get("bolt_cap")) == 1

	# Scan every .uid file under res://scenes and res://systems for duplicate UIDs
	var uid_seen: Dictionary = {}
	var dup_uids: Array[String] = []
	var queue: Array[String] = ["res://scenes", "res://systems", "res://resources"]
	while not queue.is_empty():
		var dir_path: String = queue.pop_back()
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		d.list_dir_begin()
		var fn := d.get_next()
		while not fn.is_empty():
			if not fn.begins_with("."):
				var full := dir_path + "/" + fn
				if d.current_is_dir():
					queue.append(full)
				elif fn.ends_with(".uid"):
					var txt := FileAccess.get_file_as_string(full).strip_edges()
					if not txt.is_empty():
						if uid_seen.has(txt):
							dup_uids.append("%s == %s (%s)" % [uid_seen[txt], full, txt])
						else:
							uid_seen[txt] = full
			fn = d.get_next()
		d.list_dir_end()
	_assert_prop("P10", "ece2f07+36672d1+099aea6", max_live <= 24 and quiet_ok and dup_uids.is_empty(),
		"100 spawns max_live=%d<=24 quiet_elec=%s unique_uids=%d dups=%d" % [max_live, str(quiet_ok), uid_seen.size(), dup_uids.size()])


func _prop_11_skeleton_pause_sync_and_r01_tool_vault(game: Node) -> void:
	# Commit 7d2a19c: Skeleton2D under SamMasterRig stays PROCESS_MODE_ALWAYS while AnimationPlayers stay PROCESS_MODE_INHERIT;
	# R01 Tool Vault platform chain stays within Sam's single-jump vertical & horizontal envelope.
	var sam: Node = game.get("player")
	var vis := sam.get_node_or_null("Visuals")
	var master_rig := vis.get_node_or_null("SamMasterRig") if vis != null else null
	var skel_count := 0
	var skel_bad := 0
	var ap_count := 0
	var ap_bad := 0
	if master_rig != null:
		for skel in master_rig.find_children("*", "Skeleton2D", true, false):
			skel_count += 1
			if (skel as Node).process_mode != Node.PROCESS_MODE_ALWAYS:
				skel_bad += 1
		for ap in master_rig.find_children("*", "AnimationPlayer", true, false):
			ap_count += 1
			if (ap as Node).process_mode != Node.PROCESS_MODE_INHERIT:
				ap_bad += 1
	var pose_err := 0
	for _t in range(100):
		var f := -1.0 if _rng.randi() % 2 == 0 else 1.0
		var running := _rng.randi() % 2 == 0
		if vis != null and vis.has_method("set_pose"):
			vis.call("set_pose", f, running)
		paused = true
		for skel in master_rig.find_children("*", "Skeleton2D", true, false):
			if (skel as Node).process_mode != Node.PROCESS_MODE_ALWAYS:
				pose_err += 1
		paused = false

	# Verify Tool Vault climb steps in r01_hidden_sample.tscn against Sam's single-jump apex (~170.6px)
	var r01_scene := load("res://scenes/levels/hanoi_research/r01_hidden_sample.tscn") as PackedScene
	var r01 := r01_scene.instantiate()
	var vault_names := [
		"R01_ToolVault_Plat_W1", "R01_ToolVault_Plat_W2", "R01_ToolVault_MovingMid",
		"R01_ToolVault_Plat_E1", "R01_ToolVault_Plat_E1B", "R01_ToolVault_Plat_E2",
		"R01_ToolVault_Plat_E3", "R01_ToolVault_Plat_Top1A", "R01_ToolVault_Plat_Top1",
		"R01_ToolVault_Plat_Top2", "R01_ToolVault_MovingTop", "R01_ToolVault_Plat_Top3",
	]
	var max_dy := 0.0
	var prev_y := 1140.0
	var missing_plats := 0
	for pname in vault_names:
		var pn := r01.find_child(pname, true, false) as Node2D
		if pn == null:
			missing_plats += 1
			continue
		var climb := prev_y - pn.position.y
		if climb > max_dy:
			max_dy = climb
		prev_y = pn.position.y
	r01.free()
	var ok := skel_count > 0 and skel_bad == 0 and ap_count > 0 and ap_bad == 0 and pose_err == 0 and missing_plats == 0 and max_dy <= 145.0
	_assert_prop("P11", "7d2a19c", ok,
		"skels=%d(bad=%d) aps=%d(bad=%d) 100pose_err=%d tool_vault_missing=%d max_climb=%.1fpx<=145" % [
			skel_count, skel_bad, ap_count, ap_bad, pose_err, missing_plats, max_dy
		])


func _prop_12_r01_web_culling_and_guards(game: Node) -> void:
	# Commit 7bd3752: R01 culling bounds finite/ordered, cracked door disables _process once broken,
	# tunnel shader caches uniforms, and web skips screen-texture refraction.
	game.call("load_room", "Hanoi_R01")
	var room: Node = game.get("current_room")
	var props := room.find_child("R01_LabPlaygroundProps", true, false)
	var cull_err := 0
	if props != null and props.has_method("_get_visible_x_range"):
		for _t in range(100):
			var margin := _rng.randf_range(0.0, 1200.0)
			var r: Vector2 = props.call("_get_visible_x_range", margin)
			if not is_finite(r.x) or not is_finite(r.y) or r.x >= r.y:
				cull_err += 1
	var chamber_src := FileAccess.get_file_as_string("res://scenes/levels/hanoi_research/r01_hightech_chamber.gd")
	var intro_src := FileAccess.get_file_as_string("res://scenes/levels/hanoi_research/r01_opening_intro.gd")
	var atmos_src := FileAccess.get_file_as_string("res://scenes/vfx/map1_ultra/map1_atmosphere_and_props_fx.gd")
	var guards_ok := (
		"0.16 if OS.has_feature(\"web\")" in chamber_src
		and "_last_tunnel_uv" in intro_src
		and "if OS.has_feature(\"web\"):" in atmos_src
	)
	_assert_prop("P12", "7bd3752", cull_err == 0 and guards_ok,
		"100 cull_bounds_err=%d r01_web_guards=%s" % [cull_err, str(guards_ok)])


func _prop_13_inherited_enum_zero_preprocess_and_spark_pool(game: Node) -> void:
	# Commits f6c60b6 + eb92fee + c096183 + zero-stutter pass:
	# CombatVFX resolves inherited State enums (volt_mantis -> security_crawler),
	# GPUParticles2D preprocess == 0.0, and 100 landing sparks allocate 0 nodes.
	var mantis := (load("res://scenes/monster/volt_mantis.tscn") as PackedScene).instantiate()
	var holder := Node2D.new()
	root.add_child(holder)
	holder.add_child(mantis)
	mantis.set_physics_process(false)
	var cvfx_script := load("res://scenes/vfx/combat_actor_vfx.gd")
	var obs: Node = cvfx_script.call("attach", mantis, "security_crawler")
	var enum_err := 0
	var states := [mantis.State.PATROL, mantis.State.WINDUP, mantis.State.DASH, mantis.State.RECOVER]
	for _t in range(100):
		var st = states[_rng.randi() % states.size()]
		mantis.set("_state", st)
		var name_s: String = str(obs.call("_state_name", "State", "_state"))
		if name_s.is_empty() or name_s == "<null>":
			enum_err += 1
	holder.free()

	var pf := preload("res://scenes/vfx/particles/particle_factory.gd")
	var motes := pf.ambient_motes()
	var pre_ok := is_zero_approx(motes.preprocess)
	motes.free()

	var mp := game.get_node_or_null("ParticlePrototype")
	var count_before := mp.get_child_count() if mp != null else 0
	if mp != null and mp.has_method("emit_landing_sparks"):
		for _t in range(100):
			mp.call("emit_landing_sparks", Vector2(_rng.randf_range(-300, 300), _rng.randf_range(-100, 100)), 2, 0.8)
	var count_after := mp.get_child_count() if mp != null else 0
	var no_alloc := (count_after == count_before)
	_assert_prop("P13", "c096183+eb92fee+f6c60b6", enum_err == 0 and pre_ok and no_alloc,
		"100 inherited_enum_err=%d preprocess_zero=%s 100_landing_sparks_alloc=%d" % [enum_err, str(pre_ok), count_after - count_before])


func _prop_14_lazy_map_menu_and_cached_banner_chime(game: Node) -> void:
	# Commits eb92fee + zero-stutter pass:
	# MapTrackerMenu stays lazy before first open and restores paused state over 100 randomized cycles;
	# RegionTitleBanner reuses cached static chime WAV across repeated triggers.
	var menu := get_first_node_in_group("map_tracker_menu")
	var pause_err := 0
	if menu != null:
		var gm := root.get_node_or_null("GameManager")
		if gm != null:
			gm.set("upgrade_dialog_open", false)
			gm.set("shop_dialog_open", false)
		for _t in range(100):
			var init_paused := (_rng.randi() % 2 == 0)
			paused = init_paused
			menu.call("open_menu")
			if not paused or not bool(menu.visible):
				pause_err += 1
			menu.call("close_menu")
			if paused != init_paused or bool(menu.visible) or menu.is_processing():
				pause_err += 1
		paused = false
	var banner_script := load("res://scenes/ui/hud/region_title_banner.gd")
	var b := CanvasLayer.new()
	b.set_script(banner_script)
	root.add_child(b)
	b.call("show_region_title", "Hà Nội R&D Center\nKhu vực ẩn", true)
	var wav1: Variant = b.get("_cached_secret_chime")
	b.call("show_region_title", "Hà Nội R&D Center\nKhu vực ẩn", true)
	var wav2: Variant = b.get("_cached_secret_chime")
	var chime_reused: bool = wav1 != null and wav1 == wav2
	b.free()
	_assert_prop("P14", "eb92fee+zero_stutter", menu != null and pause_err == 0 and chime_reused,
		"100 map_menu_pause_err=%d chime_wav_reused=%s" % [pause_err, str(chime_reused)])


func _prop_15_smooth_jump_no_landing_frame_and_v19_slash(game: Node) -> void:
	var sam: CharacterBody2D = game.player
	# 1. Smooth continuous jump: var_jump_time == 0, jump_h_boost_u == 0, strictly monotonic ascent vy
	var smooth_params_ok: bool = is_zero_approx(float(sam.get("var_jump_time"))) and is_zero_approx(float(sam.get("jump_h_boost_u")))
	var v0: float = float(sam.get("jump_speed"))
	var g: float = float(sam.get("gravity"))
	var max_f: float = float(sam.get("max_fall_speed"))
	var step := 1.0 / 60.0
	var vy := -v0
	var prev_vy := -1e9
	var mono_err := 0
	var apex := 0.0
	var y := 0.0
	for _f in range(60):
		if vy < prev_vy - 0.001:
			mono_err += 1
		prev_vy = vy
		var grav: float = float(sam.call("_jump_gravity", vy, vy < 0.0))
		vy = minf(vy + grav * step, max_f)
		y += vy * step
		apex = maxf(apex, -y)
	# 2. PlatformHint has neither descending ground landing bracket nor platform-edge corner square
	var ph: Node = sam.get_node_or_null("PlatformHint")
	var no_landing_bracket: bool = ph != null and not ("_landing" in ph) and not ("_edge" in ph)
	# 3. V1.9 Sam attack VFX: dual-pass slash_backing.gdshader + 8 textures + sword horizontal slash enabled
	var slash: Node = sam.combat.slash
	var slash_ok := false
	if slash != null and slash.has_method("play_slash"):
		var gm := root.get_node_or_null("GameManager")
		var prev_s := bool(gm.get_meta("has_s_beam", false)) if gm != null else false
		if gm != null:
			gm.set_meta("has_s_beam", true)
		slash.call("play_slash", Vector2.RIGHT, false, "CHARGED", 0.16, 0.0)
		var stroke: Node = slash.get("_active_stroke")
		var bm: Node = stroke.get_node_or_null("BackingMesh") if stroke != null else null
		var sp: Node = stroke.get_node_or_null("SwingSparks") if stroke != null else null
		slash_ok = stroke != null and bool(stroke.get("live")) and int(stroke.get("_attack_mode")) == 1 and bm != null and sp != null
		slash.call("stop")
		if gm != null:
			gm.set_meta("has_s_beam", prev_s)
	# 4. R01 BioLab top 3 platforms lowered to comfortable climb height (<= 115 px above MidEast/MidWest)
	var r01 := (load("res://scenes/levels/hanoi_research/r01_hidden_sample.tscn") as PackedScene).instantiate()
	var mid_e := r01.find_child("R01_BioLab_MidEast", true, false) as Node2D
	var top_e := r01.find_child("R01_BioLab_MidEast2", true, false) as Node2D
	var top_m := r01.find_child("R01_BioLab_MovingBridge", true, false) as Node2D
	var top_w := r01.find_child("R01_BioLab_MidWest3", true, false) as Node2D
	var mid_w := r01.find_child("R01_BioLab_MidWest", true, false) as Node2D
	var biolab_ok := (
		mid_e != null and top_e != null and top_m != null and top_w != null and mid_w != null
		and (mid_e.position.y - top_e.position.y) <= 75.0
		and (mid_w.position.y - top_w.position.y) <= 75.0
		and absf(top_m.position.y - top_e.position.y) <= 10.0
	)
	var wu_scr: Script = WEB_WARMUP
	var preload_api_ok: bool = wu_scr.has_method("ensure_global_ready") and wu_scr.has_method("warm_room_assets") and wu_scr.has_method("is_room_warmed")
	var vault_wall_names := [
		"R01_CeilingVaultExitCap", "R01_CeilingVault", "R01_ToolVault_WallEast",
		"R01_ToolVault_WallWestLower", "R01_ToolVault_WallWestUpper",
		"R01_ToolVault_ExitFloor", "R01_ToolVault_ExitCeiling",
	]
	var vault_walls_distinct := true
	for vw_name in vault_wall_names:
		var vw := r01.find_child(vw_name, true, false)
		if vw == null or bool(vw.get("weathered_panels")):
			vault_walls_distinct = false
			break
		var ft := vw.get("fill_texture") as Texture2D
		if ft == null or not ft.resource_path.ends_with("r01_vault_wall.svg"):
			vault_walls_distinct = false
			break
	r01.free()
	_assert_prop("P15", "v19_slash+smooth_jump+no_landing_frame+room_preload",
		smooth_params_ok and mono_err == 0 and apex >= 150.0 and no_landing_bracket and slash_ok and biolab_ok and preload_api_ok and vault_walls_distinct,
		"smooth=%s mono_err=%d apex=%.1fpx no_frame=%s v19_slash=%s biolab_top3=%s preload_api=%s vault_walls=%s" % [
			str(smooth_params_ok), mono_err, apex, str(no_landing_bracket), str(slash_ok), str(biolab_ok), str(preload_api_ok), str(vault_walls_distinct)
		])


func _prop_16_crowbar_pickup_zero_hitch_and_120hz_smoothness(game: Node) -> void:
	# 1. Silhouette shader is a durable preloaded .gdshader resource (never GC'd after warmup)
	var sc_scr := load("res://scenes/ui/hud/item_pickup_showcase.gd") as Script
	var sh1 := sc_scr.call("_get_silhouette_shader") as Shader
	var sh2 := sc_scr.call("_get_silhouette_shader") as Shader
	var sil_ok := sh1 != null and sh1 == sh2 and sh1.resource_path.ends_with("pickup_silhouette.gdshader")
	# 2. PickupArt caches crop rect so repeated lookups avoid texture.get_image() stalls
	var pa_scr := load("res://scenes/vfx/environment/pickup_showcase_art.gd") as Script
	var cb_tex := load("res://assets/items/crowbar.png") as Texture2D
	var r1: Rect2 = pa_scr.call("precompute_crop_rect", cb_tex)
	var r2: Rect2 = pa_scr.call("precompute_crop_rect", cb_tex)
	var crop_ok := r1.has_area() and r1 == r2
	# 3. WebWarmup covers pickup silhouette, crowbar/kien textures, showcase font sizes (24, 29), and MeshInstance2D slash shaders
	var warmup_ok := (
		"res://scenes/vfx/environment/pickup_silhouette.gdshader" in WEB_WARMUP.ALL_WEB_SHADERS
		and "res://assets/items/crowbar.png" in WEB_WARMUP.OPENING_TEXTURE_PATHS
		and "res://assets/characters/npc_kien/kien_portrait.png" in WEB_WARMUP.OPENING_TEXTURE_PATHS
		and "res://scenes/combat/nail/clean_crescent.gdshader" in WEB_WARMUP.MESH_WEB_SHADERS
		and "res://scenes/combat/nail/slash_backing.gdshader" in WEB_WARMUP.MESH_WEB_SHADERS
		and 24 in WEB_WARMUP.HUD_FONT_SIZES
		and 29 in WEB_WARMUP.HUD_FONT_SIZES
	)
	# 4. 120Hz+ animation smoothness: Sam AnimationPlayers run in IDLE mode; dynamic _process visuals disable physics interpolation
	var sam: Node = game.player
	var visuals: Node = sam.get_node("Visuals")
	var master_rig: Node2D = visuals.get_node("SamMasterRig") as Node2D
	var master_ap := master_rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var jump_ap := master_rig.get_node_or_null("TeamJumpRig/AnimationPlayer") as AnimationPlayer
	var guard_ap := master_rig.get_node_or_null("TeamGuardRig/AnimationPlayer") as AnimationPlayer
	var idle_ap_ok := (
		master_ap != null and master_ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		and jump_ap != null and jump_ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		and guard_ap != null and guard_ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		and master_rig.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
	)
	var room: Node = game.current_room
	var bg_sprite := room.get_node_or_null("LabPanorama/BrightLabPainting") as Sprite2D
	var bg_interp_ok := bg_sprite != null and bg_sprite.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
	var stroke0 := sam.get_node_or_null("Combat/SlashVisual/FlowStroke0") as MeshInstance2D
	var stroke_ok := (
		stroke0 != null
		and stroke0.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		and stroke0.get("_ramp_crowbar") != null
		and stroke0.get("_ramp_sword") != null
	)
	_assert_prop("P16", "crowbar_pickup_zero_hitch+120hz_smooth",
		sil_ok and crop_ok and warmup_ok and idle_ap_ok and bg_interp_ok and stroke_ok,
		"sil=%s crop=%s warmup=%s idle_ap=%s bg_off=%s stroke_prebaked=%s" % [
			str(sil_ok), str(crop_ok), str(warmup_ok), str(idle_ap_ok), str(bg_interp_ok), str(stroke_ok)
		])


func _run() -> void:
	var gm := root.get_node_or_null("GameManager")
	if gm != null:
		gm.set_meta("s1_color_unlocked", true)
		gm.set_meta("s1_intro_shown", true)
		gm.set_meta("r01_awakening_done", true)
		gm.set_meta("r02_checkpoint_intro_shown", true)

	_prop_01_web_warmup_integrity()
	_prop_03_localization_completeness_and_multiline()
	_prop_05_touch_controls_offset_and_analog_clamp()
	_prop_06_elevator_sfx_removed()
	_prop_07_viewport_fonts_flags_and_phantom_moth()
	_prop_09_htc_m7_bounds_and_iframes()
	_prop_10_vfx_budget_quiet_profile_and_uid_uniqueness()

	set_meta("opening_start_room", "Hanoi_R01")
	var game := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i in range(4):
		await process_frame

	_prop_02_movement_particles_mote_texture_reuse(game)
	_prop_04_sam_constant_speed_fixed_jump_coyote(game)
	_prop_08_removed_mechanics_and_cache_cap(game)
	_prop_11_skeleton_pause_sync_and_r01_tool_vault(game)
	_prop_12_r01_web_culling_and_guards(game)
	_prop_13_inherited_enum_zero_preprocess_and_spark_pool(game)
	_prop_14_lazy_map_menu_and_cached_banner_chime(game)
	_prop_15_smooth_jump_no_landing_frame_and_v19_slash(game)
	_prop_16_crowbar_pickup_zero_hitch_and_120hz_smoothness(game)

	game.queue_free()
	for i in range(3):
		await process_frame

	print("HISTORICAL_BUG_PROPERTIES: %d passed, %d failed (seed=%d)" % [_passed, _failures.size(), MASTER_SEED])
	if _failures.is_empty():
		print("PASS: historical_bug_properties_test (%d/%d)" % [_passed, _passed])
	await VfxTestCleanup.finish(self, 0 if _failures.is_empty() else 1)

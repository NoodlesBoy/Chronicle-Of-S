extends Node

const SAM_HEAL_VFX = preload("res://systems/progression/sam_heal_vfx.gd")
const VORTEX_TRANSITION = preload("res://systems/progression/vortex_transition.gd")
const HANOI_R01_R06_BGM_PATH := "res://assets/audio/bgm/hanoi_r01_r06_bgm.wav"

signal settings_changed
var hud_text_enabled := false
var audio_enabled := true
var touch_controls_enabled := false
var god_mode_enabled := false

var _bgm_player: AudioStreamPlayer
var _hanoi_bgm_stream: AudioStream
var _current_bgm_key := ""

signal skills_changed
signal gold_changed(total: int)
signal energy_changed(current: int, maximum: int)
signal qi_changed(current_qi: float, max_qi: int)
signal ultimate_changed(charge: float, max_cells: int, has_core: bool)
signal checkpoint_changed
signal notice(message: String)

const MAX_ENERGY: int = 5
var energy: int = 0
var qi_points: float = 0.0
var has_ultimate_core := false
var max_ultimate_cells := 1
var ultimate_charge := 0.0
var bonus_max_hp: int = 0

var unlocked_skills: Dictionary = {}
var upgrade_dialog_open := false:
	set(value):
		if upgrade_dialog_open == value:
			return
		upgrade_dialog_open = value
		settings_changed.emit()
var shop_dialog_open := false
var gold := 0
var current_room_id := "Hanoi_R01"
var has_crowbar := false
var checkpoint_room := ""
var has_checkpoint := false
var checkpoint_position := Vector2.ZERO
var checkpoint_id := ""
var checkpoint_cooldowns: Dictionary = {}
var defeated_bosses: Dictionary = {}
var htc_memory_collected := false
var in_skill_trial := false
var met_npc_kien := false
var trial_skill := ""
var trial_return_room_id := ""
var trial_return_scene := ""
var trial_return_position := Vector2.ZERO
var trial_return_has_checkpoint := false
var trial_return_checkpoint_room := ""
var trial_return_checkpoint_id := ""
var trial_return_checkpoint_position := Vector2.ZERO
var trial_return_unlocked_skills: Dictionary = {}
var trial_temp_skills: Dictionary = {}
var transition_playing := false

func has_skill(skill: String) -> bool:
	if god_mode_enabled and skill in ["dash", "double_jump", "air_dash"]:
		return true
	if not trial_temp_skills.is_empty():
		return bool(trial_temp_skills.get(skill, false))
	return unlocked_skills.get(skill, false)

func set_trial_temp_skills(skills: Dictionary) -> void:
	trial_temp_skills = skills.duplicate()
	skills_changed.emit()

func clear_trial_temp_skills() -> void:
	if trial_temp_skills.is_empty():
		return
	trial_temp_skills.clear()
	skills_changed.emit()

func all_skills_unlocked() -> bool:
	return has_skill("dash") and has_skill("double_jump") and has_skill("air_dash")

func unlock_skill(skill: String) -> void:
	if skill not in ["dash", "double_jump", "air_dash"] or unlocked_skills.get(skill, false): return
	unlocked_skills[skill] = true
	skills_changed.emit()
	notice.emit("ĐÃ MỞ: " + skill.to_upper())

func unlock_all_skills() -> void:
	for s in ["dash", "double_jump", "air_dash"]:
		unlocked_skills[s] = true
	skills_changed.emit()
	notice.emit("ĐÃ MỞ KHÓA TẤT CẢ KỸ NĂNG: DASH · DOUBLE JUMP · AIR DASH!")

func set_god_mode_enabled(enabled: bool) -> void:
	god_mode_enabled = enabled
	if enabled:
		qi_points = float(MAX_ENERGY)
		energy = MAX_ENERGY
		energy_changed.emit(energy, MAX_ENERGY)
		qi_changed.emit(qi_points, MAX_ENERGY)
		skills_changed.emit()
		var player := get_tree().get_first_node_in_group("player")
		if is_instance_valid(player) and player.has_method("heal"):
			player.call("heal", 999)
		notice.emit("GOD MODE: BẬT (Vô hạn máu · Vô hạn Khí Qi · Đủ kỹ năng · Bám/nhảy tường)")
	else:
		skills_changed.emit()
		notice.emit("GOD MODE: TẮT")
	settings_changed.emit()

func award_gold(amount: int, _position: Vector2, _parent: Node = null, _popup: Vector2 = Vector2.ZERO) -> void:
	gold += maxi(0, amount)
	gold_changed.emit(gold)

func add_qi(amount: float) -> void:
	if amount <= 0.0:
		return
	qi_points = clampf(qi_points + amount, 0.0, float(MAX_ENERGY))
	energy = clampi(int(floor(qi_points + 0.0001)), 0, MAX_ENERGY)
	energy_changed.emit(energy, MAX_ENERGY)
	qi_changed.emit(qi_points, MAX_ENERGY)

func consume_qi(charges: int = 1) -> int:
	if god_mode_enabled:
		qi_points = float(MAX_ENERGY)
		energy = MAX_ENERGY
		return maxi(1, charges)
	var available := int(floor(qi_points + 0.0001))
	if available <= 0 or charges <= 0:
		return 0
	var used := mini(available, charges)
	qi_points = maxf(0.0, qi_points - float(used))
	energy = clampi(int(floor(qi_points + 0.0001)), 0, MAX_ENERGY)
	energy_changed.emit(energy, MAX_ENERGY)
	qi_changed.emit(qi_points, MAX_ENERGY)
	return used

func award_enemy_energy(amount: int = 1) -> void:
	add_qi(float(amount))

func is_f_ready() -> bool:
	return energy >= MAX_ENERGY

func activate_f_heal(player: Node) -> bool:
	if not is_f_ready() or get_tree().paused or upgrade_dialog_open or shop_dialog_open:
		return false
	if not is_instance_valid(player) or player.get("is_dead") == true:
		return false
	qi_points = 0.0
	energy = 0
	energy_changed.emit(energy, MAX_ENERGY)
	qi_changed.emit(qi_points, MAX_ENERGY)
	var healed := 1
	if player.has_method("heal"):
		healed = maxi(1, int(player.call("heal", 2)))
	var vfx := Node2D.new()
	vfx.set_script(SAM_HEAL_VFX)
	var parent_node := player.get_parent() if is_instance_valid(player.get_parent()) else get_tree().current_scene
	if is_instance_valid(parent_node):
		parent_node.add_child(vfx)
		vfx.call("start_heal_vfx", player, healed)
	notice.emit("HỒI PHỤC BẰNG KHÍ QI (+%d TIM)!" % healed)
	return true

func isolate_menu_input(player: Node) -> void:
	for controls in get_tree().get_nodes_in_group("touch_controls_input"):
		controls.release_all()
	if is_instance_valid(player) and player.has_method("suspend_menu_input"):
		player.suspend_menu_input()

func set_checkpoint(id: String, point: Vector2) -> void:
	checkpoint_room = current_room_id
	has_checkpoint = true
	checkpoint_id = id
	checkpoint_position = point
	var player := get_tree().get_first_node_in_group("player")
	if is_instance_valid(player) and "pipe_charges" in player:
		player.set("pipe_charges", int(player.get("max_pipe_charges")))
	checkpoint_changed.emit()
	notice.emit("CHECKPOINT: " + id)

func play_vortex_transition(on_midpoint: Callable) -> void:
	if transition_playing:
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	transition_playing = true
	var player := get_tree().get_first_node_in_group("player")
	isolate_menu_input(player)
	if is_instance_valid(player):
		player.set("menu_input_lock", 1.35)
	var vortex := CanvasLayer.new()
	vortex.set_script(VORTEX_TRANSITION)
	get_tree().root.add_child(vortex)
	vortex.midpoint_reached.connect(func():
		if on_midpoint.is_valid():
			on_midpoint.call()
		var p := get_tree().get_first_node_in_group("player")
		if is_instance_valid(p):
			p.set("menu_input_lock", 0.55)
	)
	vortex.finished.connect(func():
		transition_playing = false
	)

func start_skill_trial(skill: String, player: Node = null) -> void:
	if skill not in ["dash", "double_jump", "air_dash"]:
		return
	var trial_room := "Trial_" + skill
	if not in_skill_trial:
		trial_return_room_id = current_room_id
		trial_return_scene = get_tree().current_scene.scene_file_path if get_tree().current_scene != null else ""
		trial_return_position = player.global_position if is_instance_valid(player) and player is Node2D else Vector2.ZERO
		trial_return_has_checkpoint = has_checkpoint
		trial_return_checkpoint_room = checkpoint_room
		trial_return_checkpoint_id = checkpoint_id
		trial_return_checkpoint_position = checkpoint_position
		trial_return_unlocked_skills = unlocked_skills.duplicate()
	in_skill_trial = true
	trial_skill = skill
	play_vortex_transition(func():
		var world := get_tree().get_first_node_in_group("world_controller")
		if world != null:
			world.load_room(trial_room)
		else:
			get_tree().set_meta("opening_start_room", trial_room)
			get_tree().change_scene_to_file("res://scenes/main/main.tscn")
	)

func complete_skill_trial() -> void:
	if not in_skill_trial:
		return
	in_skill_trial = false
	trial_temp_skills.clear()
	has_checkpoint = trial_return_has_checkpoint
	checkpoint_room = trial_return_checkpoint_room
	checkpoint_id = trial_return_checkpoint_id
	checkpoint_position = trial_return_checkpoint_position
	for k in trial_return_unlocked_skills.keys():
		if trial_return_unlocked_skills[k]:
			unlocked_skills[k] = true
	if not trial_skill.is_empty():
		unlocked_skills[trial_skill] = true
	skills_changed.emit()
	checkpoint_changed.emit()
	notice.emit("HOÀN THÀNH THỬ THÁCH " + trial_skill.to_upper().replace("_", " ") + "! Đang quay lại màn chơi...")
	var target_room := trial_return_room_id if not trial_return_room_id.is_empty() else "Hanoi_R01"
	var return_pos := trial_return_position
	play_vortex_transition(func():
		var world := get_tree().get_first_node_in_group("world_controller")
		if world != null:
			world.return_from_skill_trial(target_room, return_pos)
		else:
			get_tree().set_meta("opening_start_room", target_room)
			get_tree().change_scene_to_file("res://scenes/main/main.tscn")
	)

func register_htc_memory() -> void:
	htc_memory_collected = true
	set_meta("htc_memory_collected", true)

func reset_level_progress() -> void:
	has_crowbar = false
	bonus_max_hp = 0
	unlocked_skills.clear()
	trial_temp_skills.clear()
	gold = 0
	qi_points = 0.0
	energy = 0
	checkpoint_room = ""
	has_checkpoint = false
	checkpoint_id = ""
	checkpoint_cooldowns.clear()
	defeated_bosses.clear()
	htc_memory_collected = false
	if has_meta("htc_memory_collected"):
		remove_meta("htc_memory_collected")
	if has_meta(&"r02_checkpoint_intro_shown"):
		remove_meta(&"r02_checkpoint_intro_shown")
	if has_meta(&"r03_entry_intro_shown"):
		remove_meta(&"r03_entry_intro_shown")
	if has_meta(&"m7_kcc_intro_shown"):
		remove_meta(&"m7_kcc_intro_shown")
	upgrade_dialog_open = false
	shop_dialog_open = false
	in_skill_trial = false
	met_npc_kien = false
	skills_changed.emit()
	checkpoint_changed.emit()
	gold_changed.emit(gold)
	energy_changed.emit(energy, MAX_ENERGY)
	qi_changed.emit(qi_points, MAX_ENERGY)
	notice.emit("Đã reset lượt test — các kỹ năng trở về KHÓA.")

func set_audio_enabled(enabled: bool) -> void:
	audio_enabled = enabled
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, not enabled)
	if is_instance_valid(_bgm_player):
		_bgm_player.stream_paused = not enabled
	settings_changed.emit()

func _ensure_bgm_player() -> void:
	if is_instance_valid(_bgm_player):
		return
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.volume_db = -5.5
	_bgm_player.finished.connect(func():
		if not _current_bgm_key.is_empty() and is_instance_valid(_bgm_player) and _bgm_player.stream != null:
			_bgm_player.play()
	)
	add_child(_bgm_player)

func _get_hanoi_r01_r06_stream() -> AudioStream:
	if _hanoi_bgm_stream != null:
		return _hanoi_bgm_stream
	if ResourceLoader.exists(HANOI_R01_R06_BGM_PATH):
		_hanoi_bgm_stream = ResourceLoader.load(HANOI_R01_R06_BGM_PATH) as AudioStream
	if _hanoi_bgm_stream == null:
		var abs_path := ProjectSettings.globalize_path(HANOI_R01_R06_BGM_PATH)
		if FileAccess.file_exists(abs_path):
			_hanoi_bgm_stream = AudioStreamWAV.load_from_file(abs_path)
	if _hanoi_bgm_stream is AudioStreamWAV:
		var wav := _hanoi_bgm_stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var total_frames := int(round(wav.get_length() * float(wav.mix_rate)))
		if total_frames > 0:
			wav.loop_end = total_frames
	return _hanoi_bgm_stream

func is_hanoi_r01_r06_room(room_id: String, scene_path: String = "") -> bool:
	if (
		room_id.begins_with("Hanoi_")
		or room_id in ["R01", "R02", "R03", "R04", "R05", "R06", "SECRET", "BOSS", "Mini_Boss_1", "MiniBoss1", "R03_HTC", "M7_Boss"]
		or "/hanoi_research/" in scene_path
		or "/mini_boss_1/" in scene_path
		or "/m7_boss/" in scene_path
	):
		return true
	return false

func _ensure_game_audio() -> Node:
	_ensure_bgm_player()
	var audio := get_node_or_null("GameAudio")
	if audio == null:
		audio = preload("res://systems/audio/game_audio.gd").new()
		audio.name = "GameAudio"
		add_child(audio)
	return audio

func play_sfx(key: String, variation: float = 0.0, origin: Vector2 = Vector2.INF) -> void:
	_ensure_game_audio().play_cue(key,variation,origin)

func update_room_bgm(room_id: String, scene_path: String = "") -> void:
	_ensure_game_audio().set_room(room_id,scene_path)

func set_zone_bgm(zone_id: String) -> void:
	update_room_bgm(zone_id)

func set_touch_controls_enabled(enabled: bool) -> void:
	touch_controls_enabled = enabled
	for controls in get_tree().get_nodes_in_group("touch_controls_input"):
		controls.set_controls_enabled(enabled)
	settings_changed.emit()

func set_hud_text_enabled(enabled: bool) -> void:
	hud_text_enabled = enabled
	for overlay in get_tree().get_nodes_in_group("hud_text_overlay"):
		overlay.visible = enabled
	settings_changed.emit()


func fill_ultimate(amount: float) -> void:
	var cap := float(maxi(1, max_ultimate_cells)) * 100.0
	ultimate_charge = clampf(ultimate_charge + amount, 0.0, cap)
	ultimate_changed.emit(ultimate_charge, max_ultimate_cells, has_ultimate_core)


func fill_ultimate_full() -> void:
	max_ultimate_cells = maxi(1, max_ultimate_cells)
	ultimate_charge = float(max_ultimate_cells) * 100.0
	ultimate_changed.emit(ultimate_charge, max_ultimate_cells, has_ultimate_core)

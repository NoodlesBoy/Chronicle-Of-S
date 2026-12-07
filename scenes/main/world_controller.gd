extends Node

const ROOM_PATHS := {
	"Town": "res://scenes/levels/city/City.tscn",
	"Hanoi_R01": "res://scenes/levels/hanoi_research/r01_hidden_sample.tscn",
	"Hanoi_MiniBoss1": "res://scenes/levels/mini_boss_1/mini_boss_1.tscn",
	"Mini_Boss_1": "res://scenes/levels/mini_boss_1/mini_boss_1.tscn",
	"MiniBoss1": "res://scenes/levels/mini_boss_1/mini_boss_1.tscn",
	"Hanoi_R02": "res://scenes/levels/hanoi_research/r02_analysis_lab.tscn",
	"Hanoi_R02_Secret": "res://scenes/levels/hanoi_research/r02_secret_archive.tscn",
	"Hanoi_R03": "res://scenes/levels/hanoi_research/r03_data_core.tscn",
	"Hanoi_R03_HTC": "res://scenes/levels/hanoi_research/r03_htc_boss_room.tscn",
	"R03_HTC": "res://scenes/levels/hanoi_research/r03_htc_boss_room.tscn",
	"M7_Boss": "res://scenes/levels/hanoi_research/r03_htc_boss_room.tscn",
	"Hanoi_R04": "res://scenes/levels/hanoi_research/r04_advanced_testing.tscn",
	"Hanoi_R05": "res://scenes/levels/hanoi_research/r05_deployment_arena.tscn",
	"Hanoi_R06": "res://scenes/levels/hanoi_research/r06_transfer_shaft.tscn",
	"Trial_dash": "res://scenes/levels/skill_trials/dash_trial.tscn",
	"Trial_double_jump": "res://scenes/levels/skill_trials/double_jump_trial.tscn",
	"Trial_air_dash": "res://scenes/levels/skill_trials/air_dash_trial.tscn",
	"Danang_R06": "res://scenes/levels/danang_coastal/r06_beach_shipwreck.tscn",
	"Danang_R07": "res://scenes/levels/danang_coastal/r07_ship_hold.tscn",
	"Danang_R08": "res://scenes/levels/danang_coastal/r08_rocky_dike_station.tscn",
	"Danang_R09": "res://scenes/levels/danang_coastal/r09_boss_arena.tscn",
	"Danang_R10": "res://scenes/levels/danang_coastal/r10_dragon_bridge.tscn",
	"Danang_Secret": "res://scenes/levels/danang_coastal/secret_bridge_maintenance.tscn"
}
# Explicit registrations must survive cache eviction (standalone room previews).
var custom_room_scenes := {}
# Keep recent rooms cached so backtracking & revisits avoid cold reloads without bloating RAM
# or contending with gameplay frames via background threaded ResourceLoader locks.
const ROOM_CACHE_LIMIT := 6
const WEB_ROOM_CACHE_LIMIT := 4
var _room_scene_cache: Dictionary = {}

func _exit_tree() -> void:
	_room_scene_cache.clear()
	WEB_WARMUP.clear_room_cache()
	if get_tree() != null and get_tree().has_meta("room_preloading"):
		get_tree().remove_meta("room_preloading")
var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref
const REGION_TITLE_BANNER_SCRIPT = preload("res://scenes/ui/hud/region_title_banner.gd")
const WEB_WARMUP = preload("res://systems/web/web_warmup.gd")

@onready var sam: CharacterBody2D = $Actors/Sam
@onready var player: CharacterBody2D = $Actors/Sam
@onready var camera: Camera2D = $CameraRig/FollowCamera
@onready var hud: CanvasLayer = $UI/HUD
var current_room: Node2D
var current_room_id := ""
var current_major_region_id := ""
var _region_banner: CanvasLayer
var transition_cooldown := 0.0
var debug_view := false

func _ready() -> void:
	add_to_group("world_controller")
	if OS.has_feature("web"):
		Engine.max_physics_steps_per_frame = 4
	var mb1_uid := ResourceUID.text_to_id("uid://c7m8b1x2r9q4k")
	if mb1_uid != ResourceUID.INVALID_ID and not ResourceUID.has_id(mb1_uid):
		ResourceUID.add_id(mb1_uid, "res://scenes/levels/mini_boss_1/mini_boss_1.tscn")
	var htc_uid := ResourceUID.text_to_id("uid://dhtcm7bossrm")
	if htc_uid != ResourceUID.INVALID_ID and not ResourceUID.has_id(htc_uid):
		ResourceUID.add_id(htc_uid, "res://scenes/levels/hanoi_research/r03_htc_boss_room.tscn")
	MetSys.set_save_data()
	player.respawned.connect(func(): camera.snap_to_target(player.global_position))
	var start_room := str(get_tree().get_meta("opening_start_room", "Hanoi_R01"))
	var start_scene := str(get_tree().get_meta("opening_start_scene", ""))
	if get_tree().has_meta("opening_start_room"):
		get_tree().remove_meta("opening_start_room")
	if get_tree().has_meta("opening_start_scene"):
		get_tree().remove_meta("opening_start_scene")
	if not start_scene.is_empty() and ResourceLoader.exists(start_scene):
		var packed := load(start_scene) as PackedScene
		if packed != null:
			custom_room_scenes[start_room] = packed
	if not ROOM_PATHS.has(start_room) and not custom_room_scenes.has(start_room):
		start_room = "Hanoi_R01"
	if DisplayServer.get_name() != "headless":
		_ensure_fade_layer()
		_fade_rect.color = Color(0.015, 0.03, 0.06, 1.0)
		get_tree().set_meta("room_preloading", true)
	_suppress_auto_warm = true
	load_room(start_room)
	_suppress_auto_warm = false
	if DisplayServer.get_name() != "headless":
		player.set_physics_process(false)
		if is_instance_valid(player.combat):
			player.combat.set_physics_process(false)
		call_deferred("_warm_room_behind_curtain", true)

func _warm_room_behind_curtain(include_player: bool = false) -> void:
	if not is_inside_tree() or _warming_curtain_active:
		return
	_warming_curtain_active = true
	_ensure_fade_layer()
	_fade_rect.color = Color(0.015, 0.03, 0.06, 1.0)
	get_tree().set_meta("room_preloading", true)
	if is_instance_valid(player):
		player.set_physics_process(false)
		if is_instance_valid(player.combat):
			player.combat.set_physics_process(false)
	var show_global := not WEB_WARMUP.is_complete()
	if show_global:
		_set_loading_ui(true, WEB_WARMUP.get_progress() * 0.65)
		await WEB_WARMUP.ensure_global_ready(self, false, func(r: float) -> void: _set_loading_ui(true, r * 0.65))
		if not is_inside_tree():
			_warming_curtain_active = false
			return
	var base_ratio := 0.65 if show_global else 0.0
	var span_ratio := 1.0 - base_ratio
	_set_loading_ui(true, base_ratio)
	var extra_nodes: Array[Node] = []
	if include_player and is_instance_valid(player):
		extra_nodes.append(player)
	var pp := get_node_or_null("ParticlePrototype")
	if is_instance_valid(pp):
		extra_nodes.append(pp)
	await WEB_WARMUP.warm_room_assets(self, current_room, extra_nodes, func(r: float) -> void: _set_loading_ui(true, base_ratio + r * span_ratio))
	if not is_inside_tree():
		_warming_curtain_active = false
		return
	for _i in range(2):
		await get_tree().process_frame
		if not is_inside_tree():
			_warming_curtain_active = false
			return
	_set_loading_ui(false, 1.0)
	if get_tree().has_meta("room_preloading"):
		get_tree().remove_meta("room_preloading")
	if is_instance_valid(player):
		player.set_physics_process(true)
		if is_instance_valid(player.combat):
			player.combat.set_physics_process(true)
		if is_instance_valid(camera):
			camera.snap_to_target(player.global_position)
	await _fade_to(0.0, 0.22)
	_warming_curtain_active = false

func _physics_process(dt: float) -> void:
	if transition_cooldown > 0.0:
		transition_cooldown = maxf(0.0, transition_cooldown - dt)

func enter_room(id: String, entry := "default") -> void:
	if transition_cooldown > 0.0 or get_tree().paused: return
	load_room(id, entry)

# --- Chuyển phòng kiểu Hollow Knight -----------------------------------------
# Sam chạm mép phòng -> màn hình tối rất nhanh -> Sam xuất hiện ngay tại cửa
# tương ứng của phòng mới (cùng độ cao, giữ nguyên đà chạy/rơi) -> sáng lại
# trong khi Sam tự bước thêm vài bước ra khỏi cửa. Không hồi máu, không dừng hình.
const FADE_OUT_TIME := 0.14
const FADE_IN_TIME := 0.20
const ENTRY_OFFSET_X := 90.0
const ENTRY_OFFSET_Y := 90.0
const ENTRY_RISE_SPEED := 616.55
const ENTRY_FALL_SPEED := 420.0
const ENTRY_MIN_SPEED := 260.0
const ENTRY_WALK_TIME := 0.2
var transitioning := false
var _suppress_auto_warm := false
var _warming_curtain_active := false
var _fade_rect: ColorRect
var _loading_box: VBoxContainer
var _loading_label: Label
var _loading_bar: ProgressBar

func _ensure_fade_layer() -> void:
	if is_instance_valid(_fade_rect):
		return
	var layer := CanvasLayer.new()
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.015, 0.03, 0.06, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade_rect)

	_loading_box = VBoxContainer.new()
	_loading_box.visible = false
	_loading_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_box.set_anchors_preset(Control.PRESET_CENTER)
	_loading_box.offset_left = -180.0
	_loading_box.offset_right = 180.0
	_loading_box.offset_top = -24.0
	_loading_box.offset_bottom = 30.0
	_loading_box.add_theme_constant_override("separation", 8)
	_fade_rect.add_child(_loading_box)

	_loading_label = Label.new()
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.add_theme_font_size_override("font_size", 15)
	_loading_label.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0, 0.95))
	_loading_label.text = "LOADING... 0%"
	_loading_box.add_child(_loading_label)

	_loading_bar = ProgressBar.new()
	_loading_bar.custom_minimum_size = Vector2(340.0, 10.0)
	_loading_bar.min_value = 0.0
	_loading_bar.max_value = 100.0
	_loading_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.10, 0.18, 0.95)
	bg.border_color = Color(0.24, 0.54, 0.78, 0.7)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.26, 0.86, 1.0, 1.0)
	fill.set_corner_radius_all(6)
	_loading_bar.add_theme_stylebox_override("background", bg)
	_loading_bar.add_theme_stylebox_override("fill", fill)
	_loading_box.add_child(_loading_bar)

	add_child(layer)

func _set_loading_ui(shown: bool, ratio: float = 0.0) -> void:
	_ensure_fade_layer()
	if is_instance_valid(_loading_box):
		_loading_box.visible = shown
	if shown:
		var pct := clampi(int(round(ratio * 100.0)), 0, 100)
		if is_instance_valid(_loading_bar):
			_loading_bar.value = float(pct)
		if is_instance_valid(_loading_label):
			_loading_label.text = "LOADING... %d%%" % pct

func _fade_to(alpha: float, duration: float) -> void:
	_ensure_fade_layer()
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade_rect, "color:a", alpha, duration)
	await tw.finished

func travel(id: String, entry := "default", portal: Node2D = null) -> void:
	if transitioning or transition_cooldown > 0.0 or get_tree().paused:
		return
	if _resolve_room_scene(id) == null:
		return
	transitioning = true
	var psize := Vector2(40.0, 500.0)
	var rel_x := 0.0
	var rel_y := -56.0
	if is_instance_valid(portal):
		psize = portal.get("size")
		# rel_x: lệch ngang so với tâm cổng (cho cửa trên/dưới)
		rel_x = player.global_position.x - portal.global_position.x
		# rel_y: độ cao của Sam so với NGƯỠNG cửa (đáy cổng) -> sang phòng mới vẫn đứng đúng sàn
		rel_y = player.global_position.y - (portal.global_position.y + psize.y * 0.5)
	var info := {
		"from_id": current_room_id,
		"rel_x": rel_x,
		"rel_y": clampf(rel_y, -700.0, 60.0),
		"vel": player.velocity,
	}
	player.set_physics_process(false)
	if is_instance_valid(player.combat):
		player.combat.set_physics_process(false)
	await _fade_to(1.0, FADE_OUT_TIME)
	_suppress_auto_warm = true
	load_room(id, entry, info)
	_suppress_auto_warm = false
	if DisplayServer.get_name() != "headless":
		# Preload & GPU-upload 100% of textures, shaders, particle pipelines, and audio of the new room
		# behind the black transition curtain so entering ANY room never stutters.
		get_tree().set_meta("room_preloading", true)
		if not WEB_WARMUP.is_complete():
			await WEB_WARMUP.ensure_global_ready(self, false, func(r: float) -> void: _set_loading_ui(true, r * 0.5))
		var extra_nodes: Array[Node] = []
		var pp := get_node_or_null("ParticlePrototype")
		if is_instance_valid(pp):
			extra_nodes.append(pp)
		var warmed_count := await WEB_WARMUP.warm_room_assets(
			self,
			current_room,
			extra_nodes,
			func(r: float) -> void: _set_loading_ui(r < 1.0, r)
		)
		_set_loading_ui(false, 1.0)
		if get_tree().has_meta("room_preloading"):
			get_tree().remove_meta("room_preloading")
		if warmed_count >= 0 and is_inside_tree():
			await get_tree().process_frame
			if is_inside_tree():
				await get_tree().process_frame
	player.set_physics_process(true)
	if is_instance_valid(player.combat):
		player.combat.set_physics_process(true)
	await _fade_to(0.0, FADE_IN_TIME)
	transitioning = false

func _compute_arrival(info: Dictionary, marker: Marker2D) -> Dictionary:
	var fallback_pos: Vector2 = marker.global_position if marker != null else current_room.camera_bounds.get_center()
	if current_room_id.begins_with("Hanoi_"):
		var entry_dir := -1.0 if fallback_pos.x > current_room.camera_bounds.get_center().x else 1.0
		return {"pos": fallback_pos, "dir": entry_dir, "vel": Vector2.ZERO, "walk": false}
	var bounds: Rect2 = current_room.camera_bounds
	var paired: Node2D = null
	var portals := current_room.get_node_or_null("Portals")
	if portals == null:
		portals = current_room.get_node_or_null("CongDichChuyen")
	if portals != null:
		for p in portals.get_children():
			if p is Node2D and str(p.get("target_room")) == str(info["from_id"]):
				paired = p
				break
	var pos: Vector2
	var dir: float
	var walk := true
	var vel: Vector2 = info["vel"]
	if paired != null:
		var psize: Vector2 = paired.get("size")
		if psize.x > psize.y:
			# Cổng nằm ngang (trần/sàn): chuyển phòng theo chiều dọc như giếng thẳng đứng của Hollow Knight.
			var dir_y := 1.0 if paired.global_position.y < bounds.get_center().y else -1.0
			var half_w := maxf(0.0, psize.x * 0.5 - 24.0)
			pos = Vector2(paired.global_position.x + clampf(float(info["rel_x"]), -half_w, half_w), paired.global_position.y + dir_y * ENTRY_OFFSET_Y)
			vel = Vector2(vel.x, -ENTRY_RISE_SPEED if dir_y < 0.0 else maxf(absf(vel.y), ENTRY_FALL_SPEED))
			return {"pos": pos, "dir": 0.0, "vel": vel, "walk": false}
		dir = 1.0 if paired.global_position.x < bounds.get_center().x else -1.0
		pos = Vector2(paired.global_position.x + dir * ENTRY_OFFSET_X, paired.global_position.y + psize.y * 0.5 + float(info["rel_y"]))
	else:
		dir = 1.0 if fallback_pos.x < bounds.get_center().x else -1.0
		pos = fallback_pos
	return {"pos": pos, "dir": dir, "vel": Vector2(dir * maxf(absf(vel.x), ENTRY_MIN_SPEED), vel.y), "walk": walk}

func return_from_skill_trial(room_id: String, return_pos: Vector2) -> void:
	load_room(room_id)
	if return_pos != Vector2.ZERO and is_instance_valid(player):
		player.respawn_position = return_pos
		player.global_position = return_pos
		player.velocity = Vector2.ZERO
		player.reset_physics_interpolation()
		camera.snap_to_target(player.global_position)

func _cache_room_scene(id: String, packed: PackedScene) -> void:
	_room_scene_cache.erase(id)
	_room_scene_cache[id] = packed
	var cap := WEB_ROOM_CACHE_LIMIT if OS.has_feature("web") else ROOM_CACHE_LIMIT
	while _room_scene_cache.size() > cap:
		_room_scene_cache.erase(_room_scene_cache.keys()[0])

func _load_room_packed(rpath: String) -> PackedScene:
	var packed := WEB_WARMUP.preloaded_scenes.get(rpath) as PackedScene
	if packed != null:
		return packed
	return load(rpath) as PackedScene

func _resolve_room_scene(id: String) -> PackedScene:
	if custom_room_scenes.has(id):
		return custom_room_scenes[id]
	if _room_scene_cache.has(id):
		var cached: PackedScene = _room_scene_cache[id]
		_cache_room_scene(id, cached)
		return cached
	if ROOM_PATHS.has(id):
		var rpath: String = ROOM_PATHS[id]
		var packed := _load_room_packed(rpath)
		if packed != null:
			_cache_room_scene(id, packed)
			return packed
	if id.begins_with("res://") and ResourceLoader.exists(id):
		var packed := _load_room_packed(id)
		if packed != null:
			_cache_room_scene(id, packed)
			return packed
	return null

func load_room(id: String, entry := "default", travel_info := {}) -> void:
	var room_scene := _resolve_room_scene(id)
	if room_scene == null: return
	for modal in get_tree().get_nodes_in_group("gameplay_modal"):
		if is_instance_valid(modal) and modal.name != "SettingsMenu":
			if modal.has_method("close"):
				modal.call("close")
			if is_instance_valid(modal) and not modal.is_queued_for_deletion():
				modal.queue_free()
	if travel_info.is_empty():
		progression.isolate_menu_input(player)
	if is_instance_valid(current_room):
		$RoomContainer.remove_child(current_room)
		current_room.queue_free()
	current_room = room_scene.instantiate()
	current_room_id = id
	progression.current_room_id = id
	if "visited_rooms" in progression:
		var vr: Dictionary = progression.get("visited_rooms")
		vr[id] = true
	if not id.begins_with("Trial_") and progression.has_method("clear_trial_temp_skills"):
		progression.clear_trial_temp_skills()
	$RoomContainer.add_child(current_room)
	Loc.translate_tree(current_room)
	var spawns_holder := current_room.get_node_or_null("Spawns")
	if spawns_holder == null:
		spawns_holder = current_room.get_node_or_null("DiemXuatPhat")
	var marker: Marker2D = null
	if spawns_holder != null:
		marker = spawns_holder.get_node_or_null(entry) as Marker2D
		if marker == null:
			marker = spawns_holder.get_node_or_null("default") as Marker2D
		if marker == null:
			marker = spawns_holder.get_node_or_null("MacDinh") as Marker2D
		if marker == null and spawns_holder.get_child_count() > 0:
			marker = spawns_holder.get_child(0) as Marker2D
	var arrival := {}
	if not travel_info.is_empty():
		arrival = _compute_arrival(travel_info, marker)
		player.respawn_position = arrival["pos"]
	else:
		player.respawn_position = marker.global_position if marker != null else current_room.camera_bounds.get_center()
		if entry == "default" and progression.has_checkpoint and progression.checkpoint_room == id:
			player.respawn_position = progression.checkpoint_position
	if not progression.has_checkpoint or progression.checkpoint_room != id:
		progression.set_checkpoint(Loc.t(current_room.room_title) + Loc.t(" · Cửa vào"), player.respawn_position)
	player.fall_reset_y = current_room.camera_bounds.end.y + 400.0
	if arrival.is_empty():
		player.respawn()
	else:
		# Giữ nguyên máu/trạng thái: chỉ đặt lại vị trí, hướng và đà di chuyển của Sam.
		player.global_position = arrival["pos"]
		player.velocity = arrival["vel"]
		player.reset_physics_interpolation()
		player.begin_room_entry(arrival["dir"], ENTRY_WALK_TIME if bool(arrival["walk"]) else 0.0)
	camera.room = current_room.camera_bounds
	camera.snap_to_target(player.global_position)
	# Sync runtime room VFX immediately inside load_room (behind any black fade) rather than
	# waiting for EnvironmentOverlayAdapter's 0.1s poll after fade-in opens.
	var env_adapter := get_node_or_null("ParticlePrototype/EnvironmentOverlays")
	if is_instance_valid(env_adapter) and env_adapter.has_method("sync_room"):
		env_adapter.call("sync_room")
	transition_cooldown = 0.7
	hud.get_node("Margin/Rows/Title").text = Loc.t(current_room.room_title) + "  /  CHRONICLES OF S"
	if hud.has_method("set_gameplay_hud_visible"):
		var hud_unlocked := id != "Hanoi_R01" or bool(progression.get_meta("hud_unlocked", false)) or bool(progression.get_meta("s1_intro_shown", false)) or bool(progression.get_meta("s1_color_unlocked", false))
		hud.call("set_gameplay_hud_visible", hud_unlocked)
	_check_and_trigger_major_region_banner(id, current_room)
	if progression != null and progression.has_method("update_room_bgm"):
		progression.call("update_room_bgm", id, current_room.scene_file_path)
	var map_cells := MetSys.map_data.get_cells_assigned_to(current_room.scene_file_path)
	if not map_cells.is_empty():
		MetSys.current_layer = map_cells[0].z
	if map_cells.is_empty() or MetSys.is_cell_discovered(map_cells[0], false):
		MetSys.map_updated.emit()
	else:
		MetSys.save_data.explore_cell(map_cells[0])
	if arrival.is_empty():
		progression.notice.emit("K/V: Parry · J/C: Chém (giữ để tụ lực) · U/I: Cung · F: Hồi máu Qi · Phím 7: Opening")
	if DisplayServer.get_name() != "headless" and not _suppress_auto_warm and not transitioning and not WEB_WARMUP.is_room_warmed(current_room):
		call_deferred("_warm_room_behind_curtain", false)

func _resolve_major_region(id: String, room_node: Node) -> Dictionary:
	if is_instance_valid(room_node):
		var custom_id := str(room_node.get("major_region_id")).strip_edges() if "major_region_id" in room_node else ""
		var custom_title := str(room_node.get("major_region_title")).strip_edges() if "major_region_title" in room_node else ""
		if not custom_id.is_empty() and not custom_title.is_empty():
			return {"id": custom_id, "title": custom_title}
	var scene_path := current_room.scene_file_path if is_instance_valid(current_room) else ""
	if id.begins_with("Trial_") or "/skill_trials/" in scene_path:
		return {"id": "", "title": ""}
	if id == "Town" or "/city/" in scene_path:
		return {"id": "HANOI_CITY", "title": "Trung Tâm Thành Phố Hà Nội"}
	if id.begins_with("Danang_") or "/danang_coastal/" in scene_path:
		return {"id": "DANANG_COAST", "title": "Đà Nẵng · Bờ Biển & Cầu Rồng"}
	if id == "Hanoi_R02_Secret" or scene_path.ends_with("/r02_secret_archive.tscn"):
		return {"id": "HANOI_R02_SECRET", "title": "Hà Nội R&D Center\nKhu vực ẩn"}
	if (
		id.begins_with("Hanoi_")
		or id in ["Mini_Boss_1", "MiniBoss1", "R03_HTC", "M7_Boss"]
		or "/hanoi_research/" in scene_path
		or "/mini_boss_1/" in scene_path
		or "/m7_boss/" in scene_path
		or "/htc_boss/" in scene_path
		or "r03_htc_boss_room" in scene_path
	):
		return {"id": "HANOI_RND", "title": "Hà Nội R&D Center"}
	return {"id": "", "title": ""}

func _check_and_trigger_major_region_banner(id: String, room_node: Node) -> void:
	var reg := _resolve_major_region(id, room_node)
	var reg_id: String = str(reg.get("id", ""))
	var reg_title: String = str(reg.get("title", ""))
	if reg_id.is_empty() or reg_title.is_empty():
		return
	if reg_id == current_major_region_id:
		return
	if reg_id == "HANOI_R02_SECRET":
		if progression != null and bool(progression.get_meta("hanoi_r02_secret_banner_shown", false)):
			current_major_region_id = reg_id
			return
		if progression != null:
			progression.set_meta("hanoi_r02_secret_banner_shown", true)
	current_major_region_id = reg_id
	if not is_instance_valid(_region_banner):
		_region_banner = CanvasLayer.new()
		_region_banner.name = "RegionTitleBanner"
		_region_banner.set_script(REGION_TITLE_BANNER_SCRIPT)
		$UI.add_child(_region_banner)
	_region_banner.call("show_region_title", reg_title, reg_id == "HANOI_R02_SECRET")

func reset_test_run() -> void:
	transitioning = false
	if is_instance_valid(player):
		player.set_physics_process(true)
		if is_instance_valid(player.combat):
			player.combat.set_physics_process(true)
	progression.reset_level_progress()
	if progression != null and progression.has_meta("hanoi_r02_secret_banner_shown"):
		progression.remove_meta("hanoi_r02_secret_banner_shown")
	MetSys.set_save_data()
	current_major_region_id = ""
	load_room(current_room_id if not current_room_id.is_empty() else "Hanoi_R01")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: load_room("Hanoi_R01"); return
			KEY_2: load_room("Town"); return
			KEY_4: load_room("Trial_dash"); return
			KEY_5: load_room("Trial_double_jump"); return
			KEY_6: load_room("Trial_air_dash"); return
	if event.is_action_pressed("toggle_touch"):
		progression.set_touch_controls_enabled(not progression.touch_controls_enabled)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart_test"):
		reset_test_run()
	elif event.is_action_pressed("debug"):
		debug_view = not debug_view
		player.set_debug_enabled(debug_view)
		hud.set_debug_enabled(debug_view)

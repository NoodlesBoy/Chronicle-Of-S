extends Area2D
class_name WaveAmbushTrigger

signal encounter_cleared

const CRAB_SCENE = preload("res://scenes/levels/danang_coastal/enemies/enemy_crab_claw.tscn")
const JELLY_SCENE = preload("res://scenes/levels/danang_coastal/enemies/enemy_drone_jellyfish.tscn")
const SNAIL_SCENE = preload("res://scenes/levels/danang_coastal/enemies/enemy_cannon_snail.tscn")
const FISH_SCENE = preload("res://scenes/levels/danang_coastal/enemies/enemy_fish_leaper.tscn")
const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const TEX_NEO: Texture2D = preload("res://assets/characters/boss_neo/boss_neo.png")

## preset_id: "r06_ship" (3 đợt: 2C / 2C+1S / 3C+1S),
##            "r08_ambush" (3 đợt: 2C / 2C+1S+1O / 3C+1S + scripted -10% HP giữa đợt 3),
##            "r10_bridge" (2 đợt: 2C / 1C+1S)
@export var preset_id: String = "r06_ship"
@export var trigger_on_body_enter: bool = true
@export var pirate_node_path: NodePath
@export var lighthouse_node_path: NodePath
@export var reveal_chest_path: NodePath
@export var props_node_path: NodePath

var _started := false
var _cleared := false
var _current_wave := -1
var _active_enemies: Array[Node] = []
var _scripted_beat_done := false
var _advancing_wave := false

func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and bool(gm.get_meta("ambush_%s_cleared" % preset_id, false)):
		_cleared = true
		monitoring = false
		return
	if trigger_on_body_enter:
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if not _started and not _cleared and body.is_in_group("player"):
		start_ambush()

func start_ambush() -> void:
	if _started or _cleared:
		return
	_started = true
	set_deferred("monitoring", false)
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		match preset_id:
			"r06_ship":
				gm.notice.emit("⚠️ PHỤC KÍCH TRÊN BOONG TÀU ĐẮM! Hạ 3 đợt quái để mở khoang!")
			"r08_ambush":
				gm.notice.emit("⚠️ CÁ MÁY LAO TỪ VỰC NƯỚC! 2 đợt cá nhảy lên cắn rỉa — Neo đang bắn yểm trợ!")
			"r10_bridge":
				gm.notice.emit("⚠️ QUÁI CHẶN LÊN CẦU! Phía xa Đầu Rồng đang phun lửa từng đợt — Dọn quái để tiến lên!")
				var traps := get_tree().get_nodes_in_group("dragon_fire_trap")
				for trap in traps:
					if trap.has_method("awaken"):
						trap.call("awaken")
	call_deferred("_spawn_next_wave")

func _get_waves() -> Array:
	match preset_id:
		"r06_ship":
			return [
				[{"t": "crab", "p": Vector2(-65, 0)}, {"t": "crab", "p": Vector2(75, 0)}],
				[{"t": "crab", "p": Vector2(-75, 0)}, {"t": "crab", "p": Vector2(75, 0)}, {"t": "jelly", "p": Vector2(10, -88)}],
				[{"t": "crab", "p": Vector2(-85, 0)}, {"t": "crab", "p": Vector2(5, 0)}, {"t": "crab", "p": Vector2(90, 0)}, {"t": "jelly", "p": Vector2(25, -96)}],
			]
		"r08_ambush":
			return [
				[
					{"t": "crab", "p": Vector2(-96, -8)},
					{"t": "crab", "p": Vector2(120, -8)},
					{"t": "fish", "p": Vector2(-36, 48)},
					{"t": "fish", "p": Vector2(48, 48)},
				],
				[
					{"t": "crab", "p": Vector2(-110, -8)},
					{"t": "crab", "p": Vector2(140, -8)},
					{"t": "fish", "p": Vector2(-24, 48)},
					{"t": "fish", "p": Vector2(40, 48)},
				],
			]
		"r10_bridge":
			return [
				[{"t": "crab", "p": Vector2(-60, 0)}, {"t": "crab", "p": Vector2(80, 0)}],
				[{"t": "crab", "p": Vector2(50, 0)}, {"t": "jelly", "p": Vector2(-20, -135)}],
			]
	return []

func _spawn_next_wave() -> void:
	_current_wave += 1
	var waves := _get_waves()
	if _current_wave >= waves.size():
		_finish_ambush()
		return

	_active_enemies.clear()
	var wave: Array = waves[_current_wave]
	var gm := get_node_or_null("/root/GameManager")
	if gm and _current_wave > 0:
		gm.notice.emit("⚔️ ĐỢT %d/%d! Quái tiếp tục lao lên cắn rỉa — Sam & Neo cùng đánh!" % [_current_wave + 1, waves.size()])

	# Kích hoạt quái đánh Sam bị thương và được Neo bắn cứu ngay từ khi phục kích nổ ra
	if preset_id == "r08_ambush" and _current_wave == 0 and not _scripted_beat_done:
		_scripted_beat_done = true
		_schedule_r08_ambush_injury_and_rescue()

	var parent := get_parent()
	var fish_idx: int = 0
	for spec in wave:
		var enemy: Node = null
		match spec["t"]:
			"crab": enemy = CRAB_SCENE.instantiate()
			"jelly": enemy = JELLY_SCENE.instantiate()
			"snail": enemy = SNAIL_SCENE.instantiate()
			"fish": enemy = FISH_SCENE.instantiate()
		if enemy:
			var target_global: Vector2 = global_position + (spec["p"] as Vector2)
			var target_local: Vector2 = parent.to_local(target_global)
			enemy.position = target_local
			parent.add_child(enemy)
			enemy.global_position = target_global
			if preset_id == "r08_ambush":
				if spec["t"] == "fish":
					if "max_hp" in enemy:
						enemy.set("max_hp", 22.0)
					if "current_hp" in enemy:
						enemy.set("current_hp", 22.0)
					if "rest_delay" in enemy:
						enemy.set("rest_delay", 0.40)
					if "timer" in enemy:
						enemy.set("timer", 0.05 + float(fish_idx) * 0.16)
					if "jump_force_y" in enemy:
						enemy.set("jump_force_y", -460.0)
					if "base_water_y" in enemy:
						enemy.set("base_water_y", target_global.y)
					fish_idx += 1
				elif spec["t"] == "crab":
					if "has_shield" in enemy:
						enemy.set("has_shield", false)
					if "max_hp" in enemy:
						enemy.set("max_hp", 22.0)
					if "current_hp" in enemy:
						enemy.set("current_hp", 22.0)
					if "patrol_distance" in enemy:
						enemy.set("patrol_distance", 220.0)
					if "start_x" in enemy:
						enemy.set("start_x", target_global.x)
					if "facing" in enemy:
						enemy.set("facing", 1.0 if (spec["p"] as Vector2).x < 0 else -1.0)
			if preset_id == "r06_ship":
				if "has_shield" in enemy:
					enemy.set("has_shield", false)
				if "patrol_distance" in enemy:
					enemy.set("patrol_distance", 95.0)
			_active_enemies.append(enemy)
			if enemy.has_signal("defeated"):
				enemy.connect("defeated", _on_enemy_defeated.bind(enemy))

	if preset_id == "r08_ambush":
		var neos := get_tree().get_nodes_in_group("neo_companion")
		if neos.size() > 0:
			var neo := neos[0]
			neo.set("attack_cooldown", 0.22)
			neo.set("attack_range", 650.0)
			neo.set("shoot_timer", 0.0)
			neo.set("rescue_burst_active", true)
			if neo.has_method("say_short"):
				if _current_wave == 0:
					neo.say_short(Loc.t("Sam! Cẩn thận — để tôi bắn cứu!"), 3.6)
				elif _current_wave == 1:
					neo.say_short(Loc.t("Đợt quái thứ 2 lại lao lên! Sam cẩn thận!"), 3.2)

func _schedule_r08_ambush_injury_and_rescue() -> void:
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree():
		return
	_trigger_r08_scripted_neo_moment()

func _trigger_r08_scripted_neo_moment() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		var sam := players[0]
		# Cho con quái gần nhất lao tới áp sát Sam khi thực hiện đòn đánh kịch bản
		var sam_pos := (sam as Node2D).global_position
		for enemy in _active_enemies:
			if is_instance_valid(enemy) and enemy is Node2D:
				var e2 := enemy as Node2D
				e2.global_position = sam_pos + Vector2(28.0 if e2.global_position.x >= sam_pos.x else -28.0, -8.0)
				if "facing" in enemy:
					enemy.set("facing", -1.0 if e2.global_position.x >= sam_pos.x else 1.0)
				if "state" in enemy and enemy is CharacterBody2D:
					enemy.set("state", 1)
					enemy.set("velocity", Vector2(0, -260))
				break
		if "hp_points" in sam and "max_hp_points" in sam:
			sam.hp_points = maxf(1.0, sam.hp_points - sam.max_hp_points * 0.10)
			if sam.has_method("_sync_hearts_from_points"):
				sam._sync_hearts_from_points()
		if gm and gm.has_method("play_sfx"):
			gm.call("play_sfx", "sam_hurt", 0.04)
		# Nháy đỏ phản hồi sát thương kịch bản & nhãn nổi -10% HP
		if sam is CanvasItem:
			var tw := (sam as Node).create_tween()
			(sam as CanvasItem).modulate = Color(1.85, 0.42, 0.42, 1.0)
			tw.tween_property(sam, "modulate", Color.WHITE, 0.35)
		var dmg_lbl := Label.new()
		dmg_lbl.text = "-10% HP!"
		dmg_lbl.add_theme_font_size_override("font_size", 15)
		dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.32, 0.32))
		dmg_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.04))
		dmg_lbl.add_theme_constant_override("outline_size", 3)
		dmg_lbl.global_position = (sam as Node2D).global_position + Vector2(-28.0, -74.0)
		get_parent().add_child(dmg_lbl)
		var lbl_tw := dmg_lbl.create_tween()
		lbl_tw.tween_property(dmg_lbl, "global_position:y", dmg_lbl.global_position.y - 32.0, 0.85)
		lbl_tw.parallel().tween_property(dmg_lbl, "modulate:a", 0.0, 0.85)
		lbl_tw.tween_callback(dmg_lbl.queue_free)
	var neos := get_tree().get_nodes_in_group("neo_companion")
	if neos.size() > 0:
		var neo := neos[0]
		neo.set("attack_cooldown", 0.25) # Neo xả S Pen bắn cứu liên tục suốt trận phục kích
		neo.set("attack_range", 520.0)
		neo.set("shoot_timer", 0.0)
		neo.set("rescue_burst_active", true)
		if neo.has_method("say_short"):
			neo.say_short(Loc.t("Sam! Cẩn thận — để tôi bắn cứu!"), 3.6)
	if gm:
		gm.set_meta("r08_scripted_neo_moment_done", true)
		gm.notice.emit("⚠️ Quái hiện ra đánh Sam bị thương (−10% HP) — NEO đang bắn S Pen liên tục giải cứu!")

func _physics_process(_delta: float) -> void:
	if not _started or _cleared or _current_wave < 0 or _advancing_wave:
		return
	for i in range(_active_enemies.size() - 1, -1, -1):
		var e := _active_enemies[i]
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			_active_enemies.remove_at(i)
		elif e.has_method("is_dead") and e.is_dead():
			_active_enemies.remove_at(i)
		elif "current_hp" in e and float(e.get("current_hp")) <= 0.0:
			_active_enemies.remove_at(i)
		elif preset_id == "r10_bridge" and e is Node2D and (e as Node2D).global_position.y > 460.0:
			e.queue_free()
			_active_enemies.remove_at(i)
		elif "state" in e:
			var s := int(e.get("state"))
			if (e is EnemyFishLeaper and s == 2) or (e is EnemyCrabClaw and s == 3):
				_active_enemies.remove_at(i)
	if _active_enemies.is_empty():
		_queue_next_wave()

func _on_enemy_defeated(enemy: Node) -> void:
	if enemy in _active_enemies:
		_active_enemies.erase(enemy)
	if _active_enemies.is_empty() and not _advancing_wave and not _cleared:
		_queue_next_wave()

func _queue_next_wave() -> void:
	if _advancing_wave or _cleared:
		return
	_advancing_wave = true
	var tree := get_tree()
	if tree:
		await tree.create_timer(0.35, true, false, true).timeout
	_advancing_wave = false
	if is_inside_tree() and not _cleared:
		_spawn_next_wave()

func _finish_ambush() -> void:
	if _cleared:
		return
	_cleared = true
	encounter_cleared.emit()
	var neos := get_tree().get_nodes_in_group("neo_companion")
	if neos.size() > 0:
		neos[0].set("attack_cooldown", 1.2)
		neos[0].set("attack_range", 288.0)
		neos[0].set("rescue_burst_active", false)
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("ambush_%s_cleared" % preset_id, true)
		if preset_id == "r06_ship":
			gm.notice.emit("✅ ĐÃ DỌN SẠCH 3 ĐỢT QUÁI! Nhảy lên đầu boong tàu phía trước để lấy Rương khóa xích!")
		elif preset_id == "r08_ambush":
			gm.notice.emit("💡 NGỌN HẢI ĐĂNG DỪNG LẠI! Chùm sáng rọi thẳng vào Sam & Neo!")
		elif preset_id == "r10_bridge":
			_play_r10_encounter_cleared_dialogue(gm)

	if not props_node_path.is_empty():
		var props := get_node_or_null(props_node_path)
		if is_instance_valid(props) and props.has_method("set_hold_opened"):
			props.call("set_hold_opened", true)
	if not reveal_chest_path.is_empty():
		var chest := get_node_or_null(reveal_chest_path)
		if is_instance_valid(chest) and chest.has_method("reveal_from_hold"):
			chest.call("reveal_from_hold")
	if not pirate_node_path.is_empty():
		var pirate := get_node_or_null(pirate_node_path)
		if is_instance_valid(pirate):
			if pirate.has_method("arm_chest_intercept"):
				pirate.call("arm_chest_intercept")
			elif pirate.has_method("trigger_mast_reveal"):
				pirate.call("trigger_mast_reveal")

	var lh: Node = null
	if not lighthouse_node_path.is_empty():
		lh = get_node_or_null(lighthouse_node_path)
	if not is_instance_valid(lh):
		var lighthouses := get_tree().get_nodes_in_group("lighthouse_beam")
		if lighthouses.size() > 0:
			lh = lighthouses[0]
	if not is_instance_valid(lh) and get_parent() != null:
		lh = get_parent().get_node_or_null("LighthouseBeam")
	if is_instance_valid(lh) and lh.has_method("spotlight_on_heroes"):
		lh.call("spotlight_on_heroes")

func _play_r10_encounter_cleared_dialogue(gm: Node) -> void:
	var tree := get_tree()
	if tree == null:
		return

	await tree.create_timer(0.25, true, false, true).timeout
	if not is_inside_tree():
		return

	var players := get_tree().get_nodes_in_group("player")
	var player_node: Node = players[0] if players.size() > 0 else null
	var lines := PackedStringArray([
		"Sam: \"Nó cũng là boss à?\"",
		"Neo: \"Không, cái này để ngắm.\"",
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "TIẾP TỤC (J / Space) ✓"
	get_tree().root.add_child(box)
	box.open_dialogue("SAM & NEO — CẦU RỒNG PHUN LỬA", lines, TEX_NEO, player_node)
	box.closed.connect(func():
		if gm:
			gm.set_meta("r10_bridge_dialogue_done", true)
			gm.notice.emit("⚠️ ĐẦU RỒNG PHUN LỬA & MẶT CẦU RUNG CHUYỂN! Nấp sau các vòm sắt tiến lên!")
		# Đầu Rồng tiếp tục chu kỳ phun lửa
		var traps := get_tree().get_nodes_in_group("dragon_fire_trap")
		for trap in traps:
			if trap.has_method("awaken"):
				trap.call("awaken")
	)

extends Area2D
class_name R06BeachGauntlet

## Đấu trường Chặt Chém 3 đợt sóng tại Bãi Biển Tiki (Zone 3 của R06).
## Khi Sam bước vào sàn đấu, 3 đợt quái sẽ xuất hiện liên tiếp để chặt chém đã tay,
## sau khi dọn sạch sẽ mở cổng san hô dẫn tới chặng leo vách đá cuối màn.

signal gauntlet_cleared

const CRAB_SCENE := preload("res://scenes/levels/danang_coastal/enemies/enemy_crab_claw.tscn")
const JELLY_SCENE := preload("res://scenes/levels/danang_coastal/enemies/enemy_drone_jellyfish.tscn")
const SNAIL_SCENE := preload("res://scenes/levels/danang_coastal/enemies/enemy_cannon_snail.tscn")

@export var gate_left_path: NodePath
@export var gate_right_path: NodePath
@export var enemies_parent_path: NodePath

var _started: bool = false
var _cleared: bool = false
var _current_wave: int = -1
var _active_enemies: Array[Node] = []
var _advancing: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _started or _cleared:
		return
	if body.is_in_group("player"):
		start_gauntlet()


func start_gauntlet() -> void:
	if _started or _cleared:
		return
	_started = true
	set_deferred("monitoring", false)
	for path in [gate_left_path, gate_right_path]:
		var gate := get_node_or_null(path)
		if gate != null and gate.has_method("rise_and_lock"):
			gate.call("rise_and_lock")
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("⚔️ BẪY SẬP ĐẤU TRƯỜNG TIKI! Hạ 3 đợt quái để hạ cột Tiki!")
	call_deferred("_spawn_next_wave")


func _get_waves() -> Array:
	# Gauntlet center = (5180, 560)
	# ArenaLeftDeck top = (4820, 390) -> offset (-360, -170)
	# ArenaRightDeck top = (5480, 390) -> offset (300, -170)
	# ArenaTopCanopy top = (5150, 240) -> offset (-30, -320)
	return [
		[
			{"t": "crab", "p": Vector2(-360.0, -175.0), "shield": false},
			{"t": "crab", "p": Vector2(300.0, -175.0), "shield": false},
			{"t": "crab", "p": Vector2(-180.0, 0.0), "shield": false},
			{"t": "crab", "p": Vector2(180.0, 0.0), "shield": false},
			{"t": "jelly", "p": Vector2(-30.0, -365.0)},
		],
		[
			{"t": "crab", "p": Vector2(-30.0, -325.0), "shield": false},
			{"t": "snail", "p": Vector2(-360.0, -175.0)},
			{"t": "snail", "p": Vector2(300.0, -175.0)},
			{"t": "crab", "p": Vector2(-280.0, 0.0), "shield": true},
			{"t": "crab", "p": Vector2(280.0, 0.0), "shield": false},
			{"t": "jelly", "p": Vector2(-180.0, -240.0)},
		],
		[
			{"t": "snail", "p": Vector2(-30.0, -325.0)},
			{"t": "crab", "p": Vector2(-360.0, -175.0), "shield": true},
			{"t": "crab", "p": Vector2(300.0, -175.0), "shield": true},
			{"t": "crab", "p": Vector2(0.0, 0.0), "shield": false},
			{"t": "jelly", "p": Vector2(-220.0, -260.0)},
			{"t": "jelly", "p": Vector2(200.0, -260.0)},
		],
	]


func _spawn_next_wave() -> void:
	if _cleared:
		return
	_advancing = false
	_current_wave += 1
	var waves := _get_waves()
	if _current_wave >= waves.size():
		_finish_gauntlet()
		return

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		if _current_wave == waves.size() - 1:
			gm.notice.emit("🔥 ĐỢT CUỐI (%d/%d) — QUÉT SẠCH BÃI BIỂN!" % [_current_wave + 1, waves.size()])
		else:
			gm.notice.emit("⚔️ ĐỢT %d/%d — XÔNG LÊN!" % [_current_wave + 1, waves.size()])

	_active_enemies.clear()
	var target_parent: Node = get_node_or_null(enemies_parent_path)
	if target_parent == null:
		target_parent = get_parent()

	for item in waves[_current_wave]:
		var enemy := _instantiate_enemy(item)
		if enemy == null:
			continue
		target_parent.add_child(enemy)
		enemy.global_position = global_position + item["p"]
		_active_enemies.append(enemy)
		if enemy.has_signal("defeated"):
			enemy.defeated.connect(_on_enemy_defeated.bind(enemy))
		else:
			enemy.tree_exited.connect(_on_enemy_defeated.bind(enemy))


func _instantiate_enemy(item: Dictionary) -> Node2D:
	var t: String = item.get("t", "crab")
	var enemy: Node2D = null
	match t:
		"crab":
			enemy = CRAB_SCENE.instantiate() as Node2D
			if enemy and item.get("shield", false):
				enemy.set("has_shield", true)
				enemy.set("max_hp", 30.0)
		"jelly":
			enemy = JELLY_SCENE.instantiate() as Node2D
		"snail":
			enemy = SNAIL_SCENE.instantiate() as Node2D
	return enemy


func _on_enemy_defeated(enemy: Node) -> void:
	if _cleared or _advancing:
		return
	_active_enemies.erase(enemy)
	for i in range(_active_enemies.size() - 1, -1, -1):
		var e := _active_enemies[i]
		if not is_instance_valid(e) or (e.has_method("is_dead") and e.is_dead()):
			_active_enemies.remove_at(i)
	if _active_enemies.is_empty():
		_advancing = true
		var timer := get_tree().create_timer(0.65)
		timer.timeout.connect(_spawn_next_wave)


func _finish_gauntlet() -> void:
	if _cleared:
		return
	_cleared = true
	for path in [gate_left_path, gate_right_path]:
		var gate := get_node_or_null(path)
		if gate != null and gate.has_method("lower_and_unlock"):
			gate.call("lower_and_unlock")

	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0].has_method("heal"):
		players[0].heal(2)

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("🌴 HOAN HÔ! Cột Tiki đã hạ xuống (+2 HP) — Tiến lên vách đá!")
	gauntlet_cleared.emit()

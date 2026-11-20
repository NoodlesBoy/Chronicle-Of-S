extends Node

const DIALOGUE_BOX_SCRIPT := preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const TEX_NEO_PORTRAIT: Texture2D = preload("res://assets/characters/boss_neo/boss_neo.png")
const TEX_SAM_PORTRAIT: Texture2D = preload("res://assets/characters/sam/source/sam_base_idle_transparent_cropped.png")

const GATE_POS := Vector2(-565.0, -1110.0)
const GATE_OPEN_OFFSET_Y := -225.0

@export var neo_boss_path: NodePath
@export var gate_boss_id := "r05_neo_spared"

var _stage := 0 # 0=Intro, 2=Fighting, 3=OutroDialogue, 4=Done
var _neo: NeoHornetBoss
var _blast_gate: _R05BlastGate

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	call_deferred("_init_encounter")

func _init_encounter() -> void:
	_neo = get_node_or_null(neo_boss_path) as NeoHornetBoss
	if not is_instance_valid(_neo):
		_neo = NeoHornetBoss.new()
		_neo.name = "NeoHornetBoss"
		_neo.position = Vector2(800.0, -1000.0)
		get_parent().add_child(_neo)
		neo_boss_path = get_path_to(_neo)

	_ensure_blast_gate()

	var gm := get_node_or_null("/root/GameManager")
	var already_cleared := false
	if gm != null:
		var defeated: Dictionary = gm.get("defeated_bosses")
		if (defeated != null and bool(defeated.get(gate_boss_id, false))) or bool(gm.get_meta("r05_neo_permanently_cleared", false)):
			already_cleared = true

	if already_cleared:
		_stage = 4
		_set_exit_door_locked(false)
		if is_instance_valid(_blast_gate):
			_blast_gate.set_open_immediate(true)
		_set_neo_active(false)
		if is_instance_valid(_neo):
			_neo.visible = false
		return

	_set_exit_door_locked(true)
	if is_instance_valid(_blast_gate):
		_blast_gate.set_open_immediate(true) # Open initially, slams shut after intro dialogue!
	_set_neo_active(false)
	if is_instance_valid(_neo):
		_neo.position = Vector2(800.0, -1000.0)
		_neo.facing = 1.0
		_neo.maximum_health = 60
		_neo.health = 60
		_neo.visible = true

	_stage = 0
	_play_intro_sequence()

func _ensure_blast_gate() -> void:
	if is_instance_valid(_blast_gate):
		return
	_blast_gate = get_parent().get_node_or_null("R05_BlastGate") as _R05BlastGate
	if not is_instance_valid(_blast_gate):
		_blast_gate = _R05BlastGate.new()
		_blast_gate.name = "R05_BlastGate"
		_blast_gate.position = GATE_POS
		get_parent().add_child(_blast_gate)

func _play_intro_sequence() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("set_cinematic_focus") and is_instance_valid(_neo):
		cam.call("set_cinematic_focus", _neo.global_position + Vector2(0.0, -64.0), 1.38)

	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(_show_intro_dialogue)

func _show_intro_dialogue() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node
	var box := DIALOGUE_BOX_SCRIPT.new()
	get_tree().root.add_child(box)
	box.open_dialogue(
		"Neo",
		PackedStringArray([
			"Người là ai? Tại sao có thể vào được RND Center! Muốn trộm cắp gì phải không ?",
			"Đừng hòng thoát khỏi đây"
		]),
		TEX_NEO_PORTRAIT,
		player
	)
	box.closed.connect(_on_intro_dialogue_closed, CONNECT_ONE_SHOT)

func _on_intro_dialogue_closed() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("set_cinematic_focus") and is_instance_valid(_blast_gate):
		cam.call("set_cinematic_focus", _blast_gate.global_position + Vector2(60.0, 0.0), 1.25)

	var tw := create_tween()
	tw.tween_interval(0.65)
	tw.tween_callback(func():
		if is_instance_valid(_blast_gate):
			_blast_gate.slam_shut()
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "elevator_thud", 0.04)
		if is_instance_valid(cam) and cam.has_method("trigger_impulse"):
			cam.call("trigger_impulse", 11.0, 0.28)
	)
	tw.tween_interval(0.75)
	tw.tween_callback(_start_boss_fight)

func _start_boss_fight() -> void:
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("clear_cinematic_focus"):
		cam.call("clear_cinematic_focus")

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(true)

	_stage = 2
	_set_neo_active(true)

func _process(_dt: float) -> void:
	if Engine.is_editor_hint() or _stage != 2:
		return
	if not is_instance_valid(_neo):
		return
	if _neo.health <= 0:
		_trigger_defeat_dialogue()

func _trigger_defeat_dialogue() -> void:
	if _stage >= 3:
		return
	_stage = 3
	_set_neo_active(false)
	if is_instance_valid(_neo):
		_neo.clear_active_hazards()

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	_run_outro_step(0)

func _run_outro_step(step: int) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node
	var box := DIALOGUE_BOX_SCRIPT.new()
	get_tree().root.add_child(box)

	match step:
		0:
			box.open_dialogue(
				"Neo",
				PackedStringArray(["Người cũng khá mạnh đó, tên ngươi là gì?"]),
				TEX_NEO_PORTRAIT,
				player
			)
			box.closed.connect(func(): _run_outro_step(1), CONNECT_ONE_SHOT)
		1:
			box.open_dialogue(
				"Sam",
				PackedStringArray(["Ta là Sam. Kiên Cún Con bảo muốn gặp ta ở ngoài cửa, đừng cản đường nữa"]),
				TEX_SAM_PORTRAIT,
				player
			)
			box.closed.connect(func(): _run_outro_step(2), CONNECT_ONE_SHOT)
		2:
			box.open_dialogue(
				"Neo",
				PackedStringArray(["Hoá ra là người quen của Kiên Cún Con, anhh em 1 nhà cả. Xin lỗi, ta không cản đường ngươi nữa, cửa ra ở ngay cuối căn phòng này"]),
				TEX_NEO_PORTRAIT,
				player
			)
			box.closed.connect(_on_outro_finished, CONNECT_ONE_SHOT)

func _on_outro_finished() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("set_cinematic_focus") and is_instance_valid(_blast_gate):
		cam.call("set_cinematic_focus", _blast_gate.global_position + Vector2(60.0, 0.0), 1.25)

	var tw := create_tween()
	tw.tween_interval(0.65)
	tw.tween_callback(func():
		if is_instance_valid(_blast_gate):
			_blast_gate.open_up()
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "gate_open", 0.03)
	)
	tw.tween_interval(0.95)
	tw.tween_callback(_finish_gate_open_sequence)

func _finish_gate_open_sequence() -> void:
	_stage = 4
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("clear_cinematic_focus"):
		cam.call("clear_cinematic_focus")

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(true)

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta("r05_neo_permanently_cleared", true)
		var defeated: Dictionary = gm.get("defeated_bosses")
		if defeated != null:
			defeated[gate_boss_id] = true
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "🚪 Cửa sập đã mở! Đi hết sang bên trái để ra City.")

	_set_exit_door_locked(false)

func _set_neo_active(active: bool) -> void:
	if not is_instance_valid(_neo):
		return
	_neo.ai_enabled = active
	_neo.set_physics_process(true)
	for c in _neo.find_children("*", "CollisionShape2D", true, false):
		c.set_deferred("disabled", not active)

func _set_exit_door_locked(locked: bool) -> void:
	var room := get_parent().get_parent()
	if not is_instance_valid(room):
		return
	var portal := room.get_node_or_null("Portals/Portal_To_City") as Area2D
	if is_instance_valid(portal):
		portal.set_deferred("monitoring", not locked)


class _R05BlastGate extends StaticBody2D:
	var _door_y: float = -225.0
	var _col: CollisionShape2D

	func _ready() -> void:
		z_index = 4
		collision_layer = 1
		collision_mask = 0
		_col = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(36.0, 220.0)
		_col.shape = rect
		add_child(_col)
		queue_redraw()

	func set_open_immediate(is_open: bool) -> void:
		_door_y = -225.0 if is_open else 0.0
		if is_instance_valid(_col):
			_col.set_deferred("disabled", is_open)
		queue_redraw()

	func slam_shut() -> void:
		if is_instance_valid(_col):
			_col.set_deferred("disabled", false)
		var tw := create_tween()
		tw.tween_method(func(v: float):
			_door_y = v
			queue_redraw()
		, _door_y, 0.0, 0.20).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)

	func open_up() -> void:
		var tw := create_tween()
		tw.tween_method(func(v: float):
			_door_y = v
			queue_redraw()
		, _door_y, -225.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			if is_instance_valid(_col):
				_col.set_deferred("disabled", true)
		)

	func _draw() -> void:
		# Doorway frame rails
		draw_rect(Rect2(-22.0, -115.0, 6.0, 225.0), Color(0.10, 0.16, 0.24, 0.95), true)
		draw_rect(Rect2(16.0, -115.0, 6.0, 225.0), Color(0.10, 0.16, 0.24, 0.95), true)

		# Heavy cyber-steel blast gate panel sliding along _door_y
		var gate_rect := Rect2(-18.0, -110.0 + _door_y, 36.0, 220.0)
		draw_rect(gate_rect, Color(0.08, 0.13, 0.20, 0.98), true)
		draw_rect(gate_rect, Color(0.28, 0.85, 0.98, 0.92), false, 2.2)

		# Hazard stripes & cyan lock core on the gate
		for sy in range(-85, 95, 36):
			var y := float(sy) + _door_y
			draw_line(Vector2(-14.0, y), Vector2(14.0, y + 14.0), Color(0.95, 0.65, 0.18, 0.75), 3.0)
		draw_circle(Vector2(0.0, _door_y), 8.0, Color(0.22, 0.92, 1.0, 0.88))

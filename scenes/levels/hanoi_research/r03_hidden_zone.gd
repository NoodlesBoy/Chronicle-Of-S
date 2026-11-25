@tool
extends Node2D
## R03 — Khu Ẩn "Kho Lưu Trữ Bị Phong Tỏa" chứa Mảnh Dữ Liệu 2/3.
## - Ban đầu: Chưa lưu checkpoint -> Cửa phụ và khu ẩn đóng kín.
## - Giai đoạn 1 (LƯU CHECKPOINT R03): Xuất hiện CỬA PHỤ VÀO KHU ẨN ngay sau trạm lưu (đang phong tỏa bởi Boss).
## - Giai đoạn 2 (HẠ BOSS HTC ONE M7): Cửa phụ mở toang để Sam đi vào khu ẩn vượt bẫy lấy Mảnh Dữ Liệu 2/3!

const TERRAIN := preload("res://scenes/world/prefabs/terrain_polygon.tscn")
const PLATFORM := preload("res://scenes/world/platform/platform.tscn")
const SPIKE := preload("res://scenes/world/prefabs/spike_hazard.tscn")
const LASER := preload("res://scenes/levels/hanoi_research/timed_laser.tscn")
const SECRET_SIDE_DOOR := preload("res://scenes/levels/hanoi_research/r03_secret_side_door.gd")

const HTC_BOSS_ID := "r03_htc_one_m7"
const CHECKPOINT_ID := "R03_TRAM_LUU_DAU_TIEN"

const GATE_POS := Vector2(860.0, 135.0)
const GATE_SIZE := Vector2(36.0, 170.0)
const PASSAGE_RECT := Rect2(840.0, 50.0, 40.0, 170.0)
const CHAMBER_RECT := Rect2(-660.0, -280.0, 1500.0, 600.0)

var stage: int = 0
var _passage: Node2D
var _chamber: Node2D
var _gate: StaticBody2D
var _back: Node2D
var _front: Node2D
var _t: float = 0.0
var _poll: float = 0.0
var _passage_alpha: float = 0.0
var _chamber_alpha: float = 0.0

class Layer extends Node2D:
	var zone: Node2D
	var is_front: bool = false
	func _process(_dt: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if not is_instance_valid(zone):
			return
		if is_front:
			zone.call("_draw_front", self)
		else:
			zone.call("_draw_back", self)

func _ready() -> void:
	for old_c in get_children():
		old_c.queue_free()
	_passage = Node2D.new()
	_passage.name = "Passage"
	add_child(_passage)
	_chamber = Node2D.new()
	_chamber.name = "Chamber"
	add_child(_chamber)
	_back = Layer.new()
	(_back as Layer).zone = self
	_back.z_index = -12
	add_child(_back)
	_front = Layer.new()
	(_front as Layer).zone = self
	(_front as Layer).is_front = true
	_front.z_index = 30
	add_child(_front)

	_build_passage()
	_build_chamber()

	if Engine.is_editor_hint():
		_passage.visible = true
		_passage.modulate.a = 0.95
		_chamber.visible = true
		_chamber.modulate.a = 0.95
		_passage_alpha = 0.95
		_chamber_alpha = 0.95
		queue_redraw()
		return

	_adopt_scene_terminals()

	_set_group_active(_passage, true)
	_set_group_active(_chamber, true)
	_passage_alpha = 1.0
	_chamber_alpha = 1.0
	_passage.modulate.a = 1.0
	_chamber.modulate.a = 1.0

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if gm.has_signal("checkpoint_changed"):
			gm.connect("checkpoint_changed", func():
				if stage < 1 and str(gm.get("checkpoint_id")) == CHECKPOINT_ID:
					_apply_stage(1, true)
			)
		if _htc_defeated():
			_apply_stage(2, false)
		elif _is_checkpoint_active():
			_apply_stage(1, false)
		else:
			if is_instance_valid(_gate) and _gate.has_method("_set_state"):
				_gate.call("_set_state", 1, false)

func _htc_defeated() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return false
	var defeated: Dictionary = gm.get("defeated_bosses")
	return bool(defeated.get(HTC_BOSS_ID, false)) or bool(gm.get_meta(HTC_BOSS_ID, false))

func _is_checkpoint_active() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if bool(gm.get_meta("r03_hidden_passage_seen", false)) or bool(gm.get_meta("r03_checkpoint_saved", false)):
			return true
		if bool(gm.get("has_checkpoint")) and str(gm.get("checkpoint_id")) == CHECKPOINT_ID:
			return true
	var cp := get_parent().get_node_or_null("R03_Checkpoint_FirstSave")
	if is_instance_valid(cp):
		var cd: float = float(cp.get("cooldown_left"))
		if cd > 0.0:
			return true
	return false

func _terrain(parent: Node2D, pts: PackedVector2Array, fill: Color, border: Color) -> void:
	var n := TERRAIN.instantiate()
	n.set("polygon", pts)
	n.set("fill_color", fill)
	n.set("border_color", border)
	parent.add_child(n)

func _platform(parent: Node2D, pos: Vector2, sz: Vector2) -> void:
	var n := PLATFORM.instantiate()
	n.position = pos
	n.set("size", sz)
	n.set("fill_color", Color(0.14, 0.2, 0.34, 1.0))
	parent.add_child(n)

func _enemy(scene: PackedScene, pos: Vector2, props: Dictionary = {}) -> Node2D:
	var e := scene.instantiate() as Node2D
	e.position = pos
	for k in props.keys():
		e.set(str(k), props[k])
	_chamber.add_child(e)
	return e

func _build_passage() -> void:
	var fill := Color(0.05, 0.1, 0.18, 1.0)
	var border := Color(0.3, 0.85, 1.0, 1.0)
	# Tường ngăn phía trên cửa phụ (nối liền với đáy sàn R03_UpperFloorLeft_ToR05 tại y = -340)
	_terrain(_passage, PackedVector2Array([Vector2(840, -340), Vector2(880, -340), Vector2(880, 50), Vector2(840, 50)]), fill, border)

	# Cửa Phụ Khu Ẩn (Side Door at x = 860, y = 135)
	_gate = StaticBody2D.new()
	_gate.name = "R03_SecretSideDoor"
	_gate.set_script(SECRET_SIDE_DOOR)
	_gate.position = GATE_POS
	_gate.set("size", GATE_SIZE)
	_passage.add_child(_gate)

func _build_chamber() -> void:
	# Các bậc nhảy platform bên trong khu ẩn mở rộng, căn khoảng cách ~190-210px ngang, ~95-105px cao (1 cú nhảy chuẩn của Sam)
	_platform(_chamber, Vector2(640, 125), Vector2(160, 22))
	_platform(_chamber, Vector2(280, 30), Vector2(160, 22))
	_platform(_chamber, Vector2(-90, -75), Vector2(160, 22))
	_platform(_chamber, Vector2(-460, -180), Vector2(200, 24))

	# Bẫy canh giữ: 2 dải gai tinh thể + 2 tia laser ngắt quãng
	var spike1 := SPIKE.instantiate() as Node2D
	spike1.position = Vector2(460, 206)
	spike1.set("size", Vector2(280, 28))
	_chamber.add_child(spike1)

	var spike2 := SPIKE.instantiate() as Node2D
	spike2.position = Vector2(-140, 206)
	spike2.set("size", Vector2(420, 28))
	_chamber.add_child(spike2)

	var laser1 := LASER.instantiate() as Node2D
	laser1.position = Vector2(100, -10)
	laser1.set("size", Vector2(24, 180))
	laser1.set("beam_length", 180.0)
	laser1.set("on_duration", 1.5)
	laser1.set("off_duration", 1.8)
	_chamber.add_child(laser1)

	var laser2 := LASER.instantiate() as Node2D
	laser2.position = Vector2(-265, -110)
	laser2.set("size", Vector2(24, 180))
	laser2.set("beam_length", 180.0)
	laser2.set("on_duration", 1.5)
	laser2.set("off_duration", 1.8)
	_chamber.add_child(laser2)

func _adopt_scene_terminals() -> void:
	var parent := get_parent()
	if parent == null:
		return
	# Mảnh 2/3 (DataTerminal_2) nằm trong khu ẩn, mở sau khi hạ HTC One M7
	var t2 := parent.get_node_or_null("R03_DataTerminal_2") as Node2D
	if t2 != null:
		var keep_global := t2.global_position
		t2.call_deferred("reparent", _chamber, true)
		t2.set_deferred("global_position", keep_global)
		t2.set("guard_paths", [] as Array[NodePath])
	# Mảnh 3/3: nằm trên platform cao bên phải
	var t3 := parent.get_node_or_null("R03_DataTerminal_3") as Node2D
	if t3 != null:
		t3.set("guard_paths", [] as Array[NodePath])
	# Mảnh 1/3: platform cao bên trái
	var t1 := parent.get_node_or_null("R03_DataTerminal_1") as Node2D
	if t1 != null:
		t1.set("guard_paths", [] as Array[NodePath])

func _set_group_active(g: Node2D, on: bool) -> void:
	g.visible = on
	g.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for n in g.find_children("*", "CollisionObject2D", true, false):
		var co := n as CollisionObject2D
		if on:
			if co.has_meta("_hz_layer") and not ("opened" in co and bool(co.get("opened"))):
				co.collision_layer = int(co.get_meta("_hz_layer"))
				co.collision_mask = int(co.get_meta("_hz_mask"))
		else:
			if not co.has_meta("_hz_layer"):
				co.set_meta("_hz_layer", co.collision_layer)
				co.set_meta("_hz_mask", co.collision_mask)
			co.collision_layer = 0
			co.collision_mask = 0

func _notice(msg: String, sfx: String) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	if gm.has_method("play_sfx"):
		gm.call("play_sfx", sfx, 0.03)
	if gm.has_signal("notice"):
		gm.emit_signal("notice", msg)

func _apply_stage(new_stage: int, announce: bool) -> void:
	if new_stage <= stage:
		return
	stage = new_stage
	if stage >= 1:
		_set_group_active(_passage, true)
		if is_instance_valid(_gate) and _gate.has_method("_set_state"):
			_gate.call("_set_state", 1, announce)
		if not announce:
			_passage_alpha = 1.0
		else:
			_notice("🔍 ĐÃ LƯU CHECKPOINT! Phía sau Trạm Lưu vừa xuất hiện CỬA PHỤ VÀO KHU ẨN (đang phong tỏa — hãy hạ HTC One M7 để mở!)", "terminal_activate")
	if stage >= 2:
		_set_group_active(_chamber, true)
		if is_instance_valid(_gate) and _gate.has_method("_set_state"):
			_gate.call("_set_state", 2, announce)
		if not announce:
			_chamber_alpha = 1.0
		else:
			_notice("⚡ BOSS HTC ONE M7 ĐÃ BỊ HẠ! CỬA PHỤ VÀO KHU ẨN ĐÃ MỞ KHÓA! Hãy quay lại nhận Mảnh Dữ Liệu 2/3!", "gate_open")
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and stage >= 1:
		gm.set_meta("r03_hidden_passage_seen", true)

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		if is_instance_valid(_back):
			_back.queue_redraw()
		if is_instance_valid(_front):
			_front.queue_redraw()
		return
	_t += dt
	_passage_alpha = 1.0
	_chamber_alpha = 1.0
	if is_instance_valid(_passage):
		_passage.modulate.a = 1.0
	if is_instance_valid(_chamber):
		_chamber.modulate.a = 1.0
	_poll += dt
	if _poll < 0.2:
		return
	_poll = 0.0

	if stage < 2 and _htc_defeated():
		_apply_stage(2, true)
		return
	if stage < 1 and _is_checkpoint_active():
		_apply_stage(1, true)

func _draw_back(_c: Node2D) -> void:
	pass

func _draw_front(_c: Node2D) -> void:
	pass

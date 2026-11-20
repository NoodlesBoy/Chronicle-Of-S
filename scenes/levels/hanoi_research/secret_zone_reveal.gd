extends Node2D
## Khu Ẩn R02 (Phòng Ký Ức Vỡ): ẩn hoàn toàn cho tới khi Sam DASH qua khe hẹp và vào tới nơi.
## Trước đó người chơi chỉ thấy khe nhỏ bên dưới; sau khi vào, toàn bộ khu ẩn hiện dần.

const REVEAL_META := "r02_secret_revealed"
## Các node GIỮ NGUYÊN hiển thị (đường dẫn tới khe hẹp cần nhìn thấy).
const KEEP_VISIBLE: PackedStringArray = ["Secret_TunnelFloor", "Secret_ReturnLadder_ToR02", "Secret_RightUpperWall"]

var _target: Node2D
var _hidden_nodes: Array[Node2D] = []
var _revealed: bool = false
var _alpha: float = 0.0
var _poll: float = 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_target = get_parent() as Node2D
	if _target == null:
		return
	for c in _target.get_children():
		if c == self or not (c is Node2D):
			continue
		if KEEP_VISIBLE.has(String(c.name)):
			continue
		_hidden_nodes.append(c as Node2D)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get_meta(REVEAL_META, false)):
		_revealed = true
		_alpha = 1.0
		return
	for n in _hidden_nodes:
		_set_active(n, false)

func _set_active(g: Node2D, on: bool) -> void:
	g.visible = on
	g.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	var objs: Array[Node] = g.find_children("*", "CollisionObject2D", true, false)
	if g is CollisionObject2D:
		objs.append(g)
	for n in objs:
		var co := n as CollisionObject2D
		if on:
			if co.has_meta("_sr_layer") and not ("opened" in co and bool(co.get("opened"))):
				co.collision_layer = int(co.get_meta("_sr_layer"))
				co.collision_mask = int(co.get_meta("_sr_mask"))
		else:
			if not co.has_meta("_sr_layer"):
				co.set_meta("_sr_layer", co.collision_layer)
				co.set_meta("_sr_mask", co.collision_mask)
			co.collision_layer = 0
			co.collision_mask = 0

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if _revealed:
		if _alpha < 1.0:
			_alpha = move_toward(_alpha, 1.0, dt * 0.9)
			for n in _hidden_nodes:
				if is_instance_valid(n):
					n.modulate.a = _alpha
		return
	_poll += dt
	if _poll < 0.1:
		return
	_poll = 0.0
	var pl := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(pl):
		return
	var p: Vector2 = pl.global_position
	# Sam đã dash xuyên qua khe hẹp và tới đầu bên trái (x < 1150, tầng hầm y > 1180)
	if p.x < 1150.0 and p.y > 1180.0 and p.y < 1400.0:
		_reveal()

func _reveal() -> void:
	_revealed = true
	_alpha = 0.0
	for n in _hidden_nodes:
		if is_instance_valid(n):
			n.modulate.a = 0.0
			_set_active(n, true)
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta(REVEAL_META, true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "secret_relic_fanfare", 0.02)
			gm.call("play_sfx", "popup_flash", 0.03)
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "🌌 SAM ĐÃ DASH QUA KHE HẸP — KHU VỰC ẨN: PHÒNG KÝ ỨC VỠ hiện ra trước mắt!")
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 10.0, 0.5)

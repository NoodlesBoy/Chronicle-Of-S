@tool
extends StaticBody2D
## Cổng chắn đường chỉ mở khi (các) boss được chỉ định bị hạ gục.
## Có 2 cách dùng:
##  - boss_path + boss_id : cổng tự theo dõi boss ngay trong cùng room (dùng ở opening).
##  - required_boss_ids   : cổng chờ nhiều boss (kể cả boss ở room khác) đã được ghi vào
##                          GameManager.defeated_bosses (boss_flag.gd lo việc ghi).
## Trạng thái "đã hạ boss" lưu trong GameManager nên quay lại phòng thì cổng vẫn mở.

@export var size := Vector2(40, 700):
	set(value):
		size = Vector2(maxf(value.x, 8.0), maxf(value.y, 8.0))
		if is_node_ready():
			_refresh_geometry()
@export var boss_path: NodePath
@export var boss_id := ""
@export var required_boss_ids := PackedStringArray()
@export var gate_title := "CỔNG BOSS"
@export var fill_color := Color(0.38, 0.14, 0.18, 1.0):
	set(value):
		fill_color = value
		if is_node_ready():
			_refresh_geometry()
@export var border_color := Color(0.95, 0.32, 0.36, 1.0):
	set(value):
		border_color = value
		if is_node_ready():
			_refresh_geometry()

const EVENT_VFX := preload("res://scenes/vfx/event_vfx.gd")
var opened := false
var _poll := 0.0

func _ready() -> void:
	_refresh_geometry()
	set_process(false)
	if Engine.is_editor_hint():
		return
	call_deferred("_bind_boss")

func _gm_defeated() -> Dictionary:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return {}
	return gm.get("defeated_bosses")

func _all_required_defeated() -> bool:
	var defeated := _gm_defeated()
	for id in required_boss_ids:
		if not bool(defeated.get(id, false)):
			return false
	return true

func _bind_boss() -> void:
	if not required_boss_ids.is_empty():
		if _all_required_defeated():
			_open(false)
		else:
			set_process(true)
		return
	var boss := get_node_or_null(boss_path)
	var defeated := _gm_defeated()
	if not boss_id.is_empty() and bool(defeated.get(boss_id, false)):
		if is_instance_valid(boss):
			boss.queue_free()
		_open(false)
		return
	if boss == null or boss.is_queued_for_deletion() or not boss.has_signal("defeated"):
		_open(false)
		return
	boss.connect("defeated", _on_boss_defeated)

func _process(dt: float) -> void:
	_poll += dt
	if _poll < 0.25:
		return
	_poll = 0.0
	if _all_required_defeated():
		set_process(false)
		_open(true)

func _on_boss_defeated() -> void:
	var defeated := _gm_defeated()
	if not boss_id.is_empty():
		defeated[boss_id] = true
	_open(true)

func _open(announce: bool) -> void:
	if opened:
		return
	opened = true
	hide()
	for shape in find_children("*", "CollisionShape2D", true, false):
		shape.set_deferred("disabled", true)
	if announce:
		EVENT_VFX.spawn(get_parent(), global_position, "door", size)
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_signal("notice"):
			gm.emit_signal("notice", "CỔNG ĐÃ MỞ!")

func _refresh_geometry() -> void:
	if not has_node("CollisionShape2D") or not has_node("Visuals/Fill"):
		return
	var half := size * 0.5
	var body_shape := $CollisionShape2D.shape as RectangleShape2D
	if body_shape != null:
		body_shape.size = size
	var rect_poly := PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	$Visuals/Fill.polygon = rect_poly
	$Visuals/Fill.color = fill_color
	if has_node("Visuals/Border"):
		$Visuals/Border.points = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y), -half])
		$Visuals/Border.default_color = border_color
	if has_node("GateLabel"):
		$GateLabel.text = gate_title
		$GateLabel.offset_top = -half.y - 36.0
		$GateLabel.offset_bottom = -half.y - 8.0

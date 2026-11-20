extends Control
## Thanh máu boss ở giữa phía trên màn hình (kiểu Hollow Knight / Nine Sols).
## Tự tìm boss thuộc group "bosses" ở gần Sam; thanh giảm dần, có vệt trễ khi mất máu,
## vạch phase ở 50% và đoạn "nội thương" màu hổ phách nối sau phần máu hiện tại.

const BAR_W := 560.0
const BAR_H := 16.0
const BAR_Y := 26.0
const ENGAGE_X := 1900.0
const ENGAGE_Y := 1100.0

const COL_BG := Color(0.04, 0.02, 0.03, 0.85)
const COL_BORDER := Color(0.85, 0.75, 0.6, 0.95)
const COL_FILL_1 := Color(0.82, 0.12, 0.16, 1.0)
const COL_FILL_2 := Color(1.0, 0.35, 0.12, 1.0)
const COL_TRAIL := Color(1.0, 0.92, 0.85, 0.9)
const COL_INJURY := Color(1.0, 0.7, 0.2, 0.9)

var _boss: Node
var _player_ref: Node2D
var _trail := 1.0
var _alpha := 0.0
var _scan_timer := 0.0
var _last_drawn_r := -1.0
var _last_drawn_trail := -1.0
var _last_drawn_alpha := -1.0
var _last_drawn_inj := -1.0
var _last_drawn_phase := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _pick_boss() -> Node:
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	if _player_ref == null:
		return null
	var best: Node = null
	var best_d_sq := INF
	var p_pos := _player_ref.global_position
	for b in get_tree().get_nodes_in_group("bosses"):
		if not is_instance_valid(b) or not (b is Node2D) or int(b.get("health")) <= 0:
			continue
		if "ai_enabled" in b and not bool(b.get("ai_enabled")):
			continue
		var delta: Vector2 = (b as Node2D).global_position - p_pos
		if absf(delta.x) > ENGAGE_X or absf(delta.y) > ENGAGE_Y:
			continue
		var d_sq := delta.length_squared()
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			best = b
	return best

func _process(dt: float) -> void:
	_scan_timer -= dt
	if _scan_timer <= 0.0 or not is_instance_valid(_boss) or int(_boss.get("health")) <= 0:
		_scan_timer = 0.12
		var candidate := _pick_boss()
		if candidate != null:
			if candidate != _boss:
				_boss = candidate
				_trail = _ratio()
	var active_boss := is_instance_valid(_boss) and int(_boss.get("health")) > 0 and (not ("ai_enabled" in _boss) or bool(_boss.get("ai_enabled")))
	var target := 1.0 if active_boss else 0.0
	_alpha = move_toward(_alpha, target, dt * (4.0 if target > _alpha else 1.2))
	visible = _alpha > 0.01
	if not visible:
		return
	var r := _ratio()
	if _trail > r:
		_trail = maxf(r, _trail - dt * 0.3)
	else:
		_trail = r
	var inj := float(_boss.get("internal_injury")) if (is_instance_valid(_boss) and "internal_injury" in _boss) else 0.0
	var phase := int(_boss.get("current_phase")) if (is_instance_valid(_boss) and "current_phase" in _boss) else 1
	if absf(r - _last_drawn_r) > 0.001 or absf(_trail - _last_drawn_trail) > 0.001 or absf(_alpha - _last_drawn_alpha) > 0.005 or absf(inj - _last_drawn_inj) > 0.05 or phase != _last_drawn_phase:
		_last_drawn_r = r
		_last_drawn_trail = _trail
		_last_drawn_alpha = _alpha
		_last_drawn_inj = inj
		_last_drawn_phase = phase
		queue_redraw()

func _ratio() -> float:
	if not is_instance_valid(_boss):
		return 0.0
	var m := maxf(1.0, float(_boss.get("maximum_health")))
	return clampf(float(_boss.get("health")) / m, 0.0, 1.0)

func _title() -> String:
	if is_instance_valid(_boss) and _boss.has_method("get_boss_title"):
		return str(_boss.call("get_boss_title"))
	return str(_boss.name) if is_instance_valid(_boss) else ""

func _draw() -> void:
	if not is_instance_valid(_boss):
		return
	var mid := size.x * 0.5
	var x0 := mid - BAR_W * 0.5
	var r := _ratio()
	var a := _alpha
	var phase2 := int(_boss.get("current_phase")) >= 2
	var font := ThemeDB.fallback_font
	var title := _title()
	draw_string(font, Vector2(x0, BAR_Y - 6.0), title, HORIZONTAL_ALIGNMENT_CENTER, BAR_W, 17, Color(1.0, 0.9, 0.85, a))
	draw_rect(Rect2(x0 - 2.0, BAR_Y - 2.0, BAR_W + 4.0, BAR_H + 4.0), Color(COL_BG.r, COL_BG.g, COL_BG.b, COL_BG.a * a))
	if _trail > r:
		draw_rect(Rect2(x0, BAR_Y, BAR_W * _trail, BAR_H), Color(COL_TRAIL.r, COL_TRAIL.g, COL_TRAIL.b, COL_TRAIL.a * a))
	var fill := COL_FILL_2 if phase2 else COL_FILL_1
	draw_rect(Rect2(x0, BAR_Y, BAR_W * r, BAR_H), Color(fill.r, fill.g, fill.b, a))
	var inj := float(_boss.get("internal_injury")) if "internal_injury" in _boss else 0.0
	if inj > 0.1:
		var m := maxf(1.0, float(_boss.get("maximum_health")))
		var inj_w := minf(BAR_W * r, BAR_W * inj / m)
		draw_rect(Rect2(x0 + BAR_W * r - inj_w, BAR_Y, inj_w, BAR_H), Color(COL_INJURY.r, COL_INJURY.g, COL_INJURY.b, COL_INJURY.a * a))
	# vạch phase (50%)
	draw_line(Vector2(x0 + BAR_W * 0.5, BAR_Y), Vector2(x0 + BAR_W * 0.5, BAR_Y + BAR_H), Color(0, 0, 0, 0.7 * a), 2.0)
	draw_rect(Rect2(x0 - 2.0, BAR_Y - 2.0, BAR_W + 4.0, BAR_H + 4.0), Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, COL_BORDER.a * a), false, 2.0)

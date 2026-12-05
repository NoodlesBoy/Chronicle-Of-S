extends Control
## Thanh máu boss ở giữa phía trên màn hình (kiểu Hollow Knight / Nine Sols).
## Tự tìm boss thuộc group "bosses" ở gần Sam; thanh giảm dần, có vệt trễ khi mất máu
## và vạch phase ở 50%.

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

const BAR_W := 560.0
const BAR_H := 16.0
const BAR_Y := 26.0
const ENGAGE_X := 1900.0
const ENGAGE_Y := 1100.0

const COL_BG := Color(0.04, 0.02, 0.04, 0.90)
const COL_BORDER := Color(0.92, 0.80, 0.56, 0.96)
const COL_FILL_1 := Color(0.84, 0.14, 0.22, 1.0)
const COL_FILL_2 := Color(1.0, 0.36, 0.14, 1.0)
const COL_TRAIL := Color(1.0, 0.92, 0.78, 0.92)

var _boss: Node
var _player_ref: Node2D
var _trail := 1.0
var _alpha := 0.0
var _scan_timer := 0.0
var _fx_time := 0.0
var _hit_flash := 0.0
var _phase_burst := 0.0
var _last_drawn_r := -1.0
var _last_drawn_trail := -1.0
var _last_drawn_alpha := -1.0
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
		var boss_anchor := b.get_node_or_null("Boss") as Node2D
		var b_pos := boss_anchor.global_position if is_instance_valid(boss_anchor) else (b as Node2D).global_position
		var delta: Vector2 = b_pos - p_pos
		if absf(delta.x) > ENGAGE_X or absf(delta.y) > ENGAGE_Y:
			continue
		var d_sq := delta.length_squared()
		if d_sq < best_d_sq:
			best_d_sq = d_sq
			best = b
	return best

func _process(dt: float) -> void:
	_scan_timer -= dt
	if _scan_timer <= 0.0 or not is_instance_valid(_boss) or not _boss.is_in_group("bosses") or int(_boss.get("health")) <= 0:
		_scan_timer = 0.12
		var candidate := _pick_boss()
		if candidate != null:
			if candidate != _boss:
				_boss = candidate
				_trail = _ratio()
	var active_boss := is_instance_valid(_boss) and _boss.is_in_group("bosses") and int(_boss.get("health")) > 0 and (not ("ai_enabled" in _boss) or bool(_boss.get("ai_enabled")))
	var target := 1.0 if active_boss else 0.0
	_alpha = move_toward(_alpha, target, dt * (4.0 if target > _alpha else 1.2))
	visible = _alpha > 0.01
	if not visible:
		return
	_fx_time += dt
	_hit_flash = maxf(0.0, _hit_flash - dt * 4.2)
	_phase_burst = maxf(0.0, _phase_burst - dt * 1.6)
	var r := _ratio()
	if _last_drawn_r >= 0.0 and r < _last_drawn_r - 0.002:
		_hit_flash = 1.0
	if _trail > r:
		_trail = maxf(r, _trail - dt * 0.3)
	else:
		_trail = r
	var phase := int(_boss.get("current_phase")) if (is_instance_valid(_boss) and "current_phase" in _boss) else 1
	if _last_drawn_phase > 0 and phase > _last_drawn_phase:
		_phase_burst = 1.0
	_last_drawn_r = r
	_last_drawn_trail = _trail
	_last_drawn_alpha = _alpha
	_last_drawn_phase = phase
	queue_redraw()

func _ratio() -> float:
	if not is_instance_valid(_boss):
		return 0.0
	var m := maxf(1.0, float(_boss.get("maximum_health")))
	return clampf(float(_boss.get("health")) / m, 0.0, 1.0)

func _title() -> String:
	if is_instance_valid(_boss) and _boss.has_method("get_boss_title"):
		return Loc.t(str(_boss.call("get_boss_title")))
	return Loc.t(str(_boss.name)) if is_instance_valid(_boss) else ""

func _draw() -> void:
	if not is_instance_valid(_boss):
		return
	var mid := size.x * 0.5
	var x0 := mid - BAR_W * 0.5
	var y_mid := BAR_Y + BAR_H * 0.5
	var r := _ratio()
	var a := _alpha
	var phase2 := int(_boss.get("current_phase")) >= 2
	var pulse := 0.72 + 0.28 * sin(_fx_time * (8.5 if phase2 else 3.8))
	var fill := COL_FILL_2 if phase2 else COL_FILL_1
	var glow_tint := Color(1.0, 0.52, 0.16, 1.0) if phase2 else Color(1.0, 0.28, 0.34, 1.0)
	var gold := Color(1.0, 0.88, 0.54, 1.0)
	var font := ThemeDB.fallback_font
	var title := _title()

	# Ambient boss presence halo behind the title & bar
	VFX_ART.draw_soft_light(self, Vector2(mid, y_mid), Vector2(BAR_W * 1.24, 96.0), glow_tint, (0.30 if phase2 else 0.18) * a * pulse)
	if _phase_burst > 0.01:
		VFX_ART.draw_energy_beam(self, Vector2(x0 - 40.0, y_mid), Vector2(x0 + BAR_W + 40.0, y_mid), 34.0 * _phase_burst, gold, 0.85 * _phase_burst * a)

	# Title with dark crisp outline + subtle gold sheen
	draw_string_outline(font, Vector2(x0, BAR_Y - 7.0), title, HORIZONTAL_ALIGNMENT_CENTER, BAR_W, 17, 5, Color(0.03, 0.02, 0.04, 0.94 * a))
	draw_string(font, Vector2(x0, BAR_Y - 7.0), title, HORIZONTAL_ALIGNMENT_CENTER, BAR_W, 17, Color(1.0, 0.93, 0.84, a))

	# Chamfered Nine Sols armor backing frame
	var cut := 8.0
	var frame_pts := PackedVector2Array([
		Vector2(x0 - 10.0, y_mid),
		Vector2(x0 - 2.0, BAR_Y - 4.0),
		Vector2(x0 + BAR_W + 2.0, BAR_Y - 4.0),
		Vector2(x0 + BAR_W + 10.0, y_mid),
		Vector2(x0 + BAR_W + 2.0, BAR_Y + BAR_H + 4.0),
		Vector2(x0 - 2.0, BAR_Y + BAR_H + 4.0),
	])
	draw_colored_polygon(frame_pts, Color(COL_BG.r, COL_BG.g, COL_BG.b, COL_BG.a * a))

	# Delayed damage trail & active fill with top specular sheen
	if _trail > r:
		draw_rect(Rect2(x0, BAR_Y, BAR_W * _trail, BAR_H), Color(COL_TRAIL.r, COL_TRAIL.g, COL_TRAIL.b, COL_TRAIL.a * a))
	var fill_w := BAR_W * r
	if fill_w > 0.5:
		draw_rect(Rect2(x0, BAR_Y, fill_w, BAR_H), Color(fill.r, fill.g, fill.b, a))
		draw_rect(Rect2(x0, BAR_Y, fill_w, BAR_H * 0.36), Color(1.0, 0.86, 0.72, (0.28 + 0.18 * pulse) * a))
		if phase2:
			var wave_x := x0 + fposmod(_fx_time * 240.0, maxf(16.0, fill_w))
			VFX_ART.draw_optical_flare(self, Vector2(wave_x, y_mid), Vector2(minf(92.0, fill_w), BAR_H * 1.4), 0.0, gold, 0.52 * a)
		# Luminous frontier flare at the active HP tip
		var tip_pt := Vector2(x0 + fill_w, y_mid)
		VFX_ART.draw_optical_flare(self, tip_pt, Vector2(36.0 + _hit_flash * 48.0, BAR_H * 1.6), 0.0, gold, (0.58 + 0.42 * _hit_flash) * a)
		if _hit_flash > 0.02:
			VFX_ART.draw_parry_star(self, tip_pt, 42.0 * _hit_flash, _fx_time * 5.0, Color(1.0, 0.96, 0.86, 1.0), _hit_flash * a)

	# 50% Phase divider diamond seal
	var mid_pt := Vector2(x0 + BAR_W * 0.5, y_mid)
	draw_line(Vector2(mid_pt.x, BAR_Y - 2.0), Vector2(mid_pt.x, BAR_Y + BAR_H + 2.0), Color(0.04, 0.02, 0.05, 0.85 * a), 2.5)
	var dia := PackedVector2Array([
		mid_pt + Vector2(0.0, -6.0), mid_pt + Vector2(5.0, 0.0),
		mid_pt + Vector2(0.0, 6.0), mid_pt + Vector2(-5.0, 0.0),
	])
	draw_colored_polygon(dia, Color(gold.r, gold.g, gold.b, (0.95 if phase2 else 0.72) * a))
	if phase2:
		VFX_ART.draw_optical_flare(self, mid_pt, Vector2(44.0, 14.0), 0.0, gold, 0.65 * a * pulse)

	# Outer metallic border & end-cap flares
	var border_loop := frame_pts + PackedVector2Array([frame_pts[0]])
	var border_c := gold if phase2 else COL_BORDER
	draw_polyline(border_loop, Color(border_c.r, border_c.g, border_c.b, border_c.a * a), 2.0, true)
	VFX_ART.draw_optical_flare(self, Vector2(x0 - 10.0, y_mid), Vector2(36.0, 12.0), 0.0, border_c, 0.48 * a * pulse)
	VFX_ART.draw_optical_flare(self, Vector2(x0 + BAR_W + 10.0, y_mid), Vector2(36.0, 12.0), 0.0, border_c, 0.48 * a * pulse)

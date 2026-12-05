extends Control

## Live tactical room minimap showing actual terrain, platforms, hazards, portals,
## and Sam's real-time position. Clicking opens the Map & Item Tracker menu.

const WINDOW_WIDTH_WORLD := 2800.0
const PAD := 8.0
const HEADER_H := 20.0

var _cached_room: Node2D
var _wc_ref: Node
var _player_ref: Node2D
var _room_bounds := Rect2(0, 0, 1280, 720)
var _room_title := ""
var _solid_polys: Array[PackedVector2Array] = []
var _solid_bounds: Array[Rect2] = []
var _static_plats: Array[Rect2] = []
var _moving_plats: Array[Node2D] = []
var _hazards: Array[Rect2] = []
var _portals: Array[Rect2] = []
var _hovered := false
var _pulse := 0.0
var _redraw_accum := 0.0
var _last_drawn_ppos := Vector2(INF, INF)
var _last_drawn_hovered := false
const REDRAW_INTERVAL := 0.066 # ~15 Hz desktop
const WEB_REDRAW_INTERVAL := 0.15 # ~6.6 Hz web

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Nhấn để mở Bản đồ & Vật phẩm [M]"
	mouse_entered.connect(func() -> void: _hovered = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hovered = false; queue_redraw())

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_open_tracker_menu()

func _open_tracker_menu() -> void:
	var menu := get_tree().get_first_node_in_group("map_tracker_menu")
	if is_instance_valid(menu) and menu.has_method("toggle_menu"):
		menu.call("toggle_menu")

func _process(dt: float) -> void:
	_pulse += dt
	if not is_instance_valid(_wc_ref):
		_wc_ref = get_tree().get_first_node_in_group("world_controller")
	var dirty := false
	if is_instance_valid(_wc_ref):
		var room := _wc_ref.get("current_room") as Node2D
		if room != _cached_room:
			_rebuild_room_geometry(room)
			dirty = true
	if not is_visible_in_tree():
		return
	_redraw_accum += dt
	var interval := WEB_REDRAW_INTERVAL if OS.has_feature("web") else REDRAW_INTERVAL
	if dirty or _redraw_accum >= interval:
		_redraw_accum = 0.0
		if OS.has_feature("web") and not dirty:
			if not is_instance_valid(_player_ref):
				_player_ref = get_tree().get_first_node_in_group("player") as Node2D
			var cur_ppos := _player_ref.global_position if is_instance_valid(_player_ref) else _room_bounds.get_center()
			if _moving_plats.is_empty() and _hovered == _last_drawn_hovered and cur_ppos.distance_squared_to(_last_drawn_ppos) < 36.0:
				return
			_last_drawn_ppos = cur_ppos
			_last_drawn_hovered = _hovered
		queue_redraw()

func _rebuild_room_geometry(room: Node2D) -> void:
	_cached_room = room
	_solid_polys.clear()
	_solid_bounds.clear()
	_static_plats.clear()
	_moving_plats.clear()
	_hazards.clear()
	_portals.clear()
	_room_title = ""
	if not is_instance_valid(room):
		return
	if "camera_bounds" in room:
		_room_bounds = room.get("camera_bounds")
	else:
		_room_bounds = Rect2(-640, -360, 1280, 720)
	_room_title = _resolve_region_label(room)
	_scan_node(room)


func _resolve_region_label(room: Node2D) -> String:
	var scene_path := room.scene_file_path if is_instance_valid(room) else ""
	var gm := get_node_or_null("/root/GameManager")
	var room_id := str(gm.get("current_room_id")) if gm != null else ""
	if room_id.begins_with("Trial_") or "/skill_trials/" in scene_path:
		return "Khu Thử Thách"
	if room_id == "Town" or "/city/" in scene_path:
		return "Hà Nội City"
	if room_id.begins_with("Danang_") or "/danang_coastal/" in scene_path:
		return "Đà Nẵng"
	if (
		room_id.begins_with("Hanoi_")
		or room_id in ["Mini_Boss_1", "MiniBoss1", "R03_HTC", "M7_Boss"]
		or "/hanoi_research/" in scene_path
		or "/mini_boss_1/" in scene_path
		or "/m7_boss/" in scene_path
		or "/htc_boss/" in scene_path
		or "r03_htc_boss_room" in scene_path
	):
		return "R&D Center"
	if is_instance_valid(room) and "major_region_title" in room:
		var custom_title := str(room.get("major_region_title")).strip_edges()
		if not custom_title.is_empty():
			return custom_title.split("\n")[0]
	return "KHU VỰC"

func _scan_node(node: Node) -> void:
	for child in node.get_children():
		var lname := child.name.to_lower()
		if child is Area2D and ("target_room" in child or "portal" in lname):
			var ppos := (child as Node2D).global_position
			var psz: Vector2 = child.get("size") if "size" in child else Vector2(60, 160)
			_portals.append(Rect2(ppos - psz * 0.5, psz))
		elif child is Area2D and ("hazard" in lname or "deadzone" in lname or "spike" in lname):
			var hpos := (child as Node2D).global_position
			var hsz: Vector2 = child.get("size") if "size" in child else Vector2(120, 40)
			_hazards.append(Rect2(hpos - hsz * 0.5, hsz))
		elif child is StaticBody2D:
			if "move_offset" in child and "size" in child:
				_moving_plats.append(child as Node2D)
			elif "size" in child:
				var sz: Vector2 = child.get("size")
				if sz.x >= 40.0 and sz.y <= 70.0:
					var pos := (child as Node2D).global_position
					_static_plats.append(Rect2(pos - sz * 0.5, sz))
			elif "polygon" in child:
				var poly: PackedVector2Array = child.get("polygon")
				if poly.size() >= 3:
					var xform := (child as Node2D).global_transform
					var world_poly := PackedVector2Array()
					world_poly.resize(poly.size())
					var min_pt := xform * poly[0]
					var max_pt := min_pt
					for i in range(poly.size()):
						var wp := xform * poly[i]
						world_poly[i] = wp
						min_pt.x = minf(min_pt.x, wp.x)
						min_pt.y = minf(min_pt.y, wp.y)
						max_pt.x = maxf(max_pt.x, wp.x)
						max_pt.y = maxf(max_pt.y, wp.y)
					_solid_polys.append(world_poly)
					_solid_bounds.append(Rect2(min_pt, max_pt - min_pt))
			else:
				var cp := child.get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
				if cp != null and cp.polygon.size() >= 3:
					var xform2 := cp.global_transform
					var cpoly := cp.polygon
					var wp2 := PackedVector2Array()
					wp2.resize(cpoly.size())
					var min_p2 := xform2 * cpoly[0]
					var max_p2 := min_p2
					for i in range(cpoly.size()):
						var wp := xform2 * cpoly[i]
						wp2[i] = wp
						min_p2.x = minf(min_p2.x, wp.x)
						min_p2.y = minf(min_p2.y, wp.y)
						max_p2.x = maxf(max_p2.x, wp.x)
						max_p2.y = maxf(max_p2.y, wp.y)
					_solid_polys.append(wp2)
					_solid_bounds.append(Rect2(min_p2, max_p2 - min_p2))
		if child.get_child_count() > 0:
			_scan_node(child)

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.035, 0.065, 0.12, 0.90), true)
	var border_col := Color(0.55, 0.94, 1.0, 1.0) if _hovered else Color(0.28, 0.72, 0.96, 0.85)
	draw_rect(rect, border_col, false, 2.0 if _hovered else 1.6)

	var map_area := Rect2(PAD, PAD, size.x - PAD * 2.0, size.y - PAD * 2.0 - HEADER_H)
	draw_rect(map_area, Color(0.02, 0.04, 0.08, 0.95), true)

	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	var ppos := _player_ref.global_position if is_instance_valid(_player_ref) else _room_bounds.get_center()

	var win_w := minf(_room_bounds.size.x, WINDOW_WIDTH_WORLD)
	var win_h := _room_bounds.size.y
	var win_x := clampf(ppos.x - win_w * 0.5, _room_bounds.position.x, _room_bounds.end.x - win_w)
	var win_y := _room_bounds.position.y
	var world_win := Rect2(win_x, win_y, maxf(win_w, 100.0), maxf(win_h, 100.0))
	var poly_cull := world_win.grow(300.0)

	var sx := map_area.size.x / world_win.size.x
	var sy := map_area.size.y / world_win.size.y
	var ma_x0 := map_area.position.x
	var ma_y0 := map_area.position.y
	var ma_x1 := map_area.end.x
	var ma_y1 := map_area.end.y
	var ww_x := world_win.position.x
	var ww_y := world_win.position.y

	for idx in range(_solid_polys.size()):
		if not poly_cull.intersects(_solid_bounds[idx]):
			continue
		var poly := _solid_polys[idx]
		var psz := poly.size()
		if psz < 3:
			continue
		var mpoly := PackedVector2Array()
		mpoly.resize(psz)
		for i in range(psz):
			var pt := poly[i]
			mpoly[i] = Vector2(
				clampf(ma_x0 + (pt.x - ww_x) * sx, ma_x0, ma_x1),
				clampf(ma_y0 + (pt.y - ww_y) * sy, ma_y0, ma_y1)
			)
		draw_colored_polygon(mpoly, Color(0.20, 0.36, 0.52, 0.92))
		mpoly.append(mpoly[0])
		draw_polyline(mpoly, Color(0.38, 0.66, 0.86, 0.85), 1.0)

	for hz in _hazards:
		if not world_win.intersects(hz):
			continue
		var p0 := Vector2(clampf(ma_x0 + (hz.position.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (hz.position.y - ww_y) * sy, ma_y0, ma_y1))
		var p1 := Vector2(clampf(ma_x0 + (hz.end.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (hz.end.y - ww_y) * sy, ma_y0, ma_y1))
		draw_rect(Rect2(p0, Vector2(maxf(2.0, p1.x - p0.x), maxf(2.0, p1.y - p0.y))), Color(0.95, 0.24, 0.34, 0.90), true)

	for pl in _static_plats:
		if not world_win.intersects(pl):
			continue
		var p0 := Vector2(clampf(ma_x0 + (pl.position.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (pl.position.y - ww_y) * sy, ma_y0, ma_y1))
		var p1 := Vector2(clampf(ma_x0 + (pl.end.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (pl.end.y - ww_y) * sy, ma_y0, ma_y1))
		draw_rect(Rect2(p0, Vector2(maxf(4.0, p1.x - p0.x), maxf(2.5, p1.y - p0.y))), Color(0.45, 0.88, 1.0, 0.95), true)

	for mp in _moving_plats:
		if not is_instance_valid(mp):
			continue
		var sz: Vector2 = mp.get("size")
		var mr := Rect2(mp.global_position - sz * 0.5, sz)
		if not world_win.intersects(mr):
			continue
		var p0 := Vector2(clampf(ma_x0 + (mr.position.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (mr.position.y - ww_y) * sy, ma_y0, ma_y1))
		var p1 := Vector2(clampf(ma_x0 + (mr.end.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (mr.end.y - ww_y) * sy, ma_y0, ma_y1))
		draw_rect(Rect2(p0, Vector2(maxf(4.0, p1.x - p0.x), maxf(2.5, p1.y - p0.y))), Color(1.0, 0.84, 0.36, 0.98), true)

	for pr in _portals:
		if not world_win.intersects(pr):
			continue
		var p0 := Vector2(clampf(ma_x0 + (pr.position.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (pr.position.y - ww_y) * sy, ma_y0, ma_y1))
		var p1 := Vector2(clampf(ma_x0 + (pr.end.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (pr.end.y - ww_y) * sy, ma_y0, ma_y1))
		draw_rect(Rect2(p0, Vector2(maxf(4.0, p1.x - p0.x), maxf(8.0, p1.y - p0.y))), Color(0.32, 0.98, 0.72, 0.95), true)

	if is_instance_valid(_player_ref):
		var mp_pos := Vector2(clampf(ma_x0 + (ppos.x - ww_x) * sx, ma_x0, ma_x1), clampf(ma_y0 + (ppos.y - ww_y) * sy, ma_y0, ma_y1))
		var r := 3.2 + 0.9 * sin(_pulse * 5.5)
		draw_circle(mp_pos, r + 2.5, Color(1.0, 0.36, 0.52, 0.35))
		draw_circle(mp_pos, r, Color(1.0, 0.95, 0.98, 1.0))
		draw_arc(mp_pos, r, 0.0, TAU, 16, Color(1.0, 0.28, 0.48, 1.0), 1.4)

	var font := ThemeDB.fallback_font
	if font != null:
		var foot_y := size.y - 7.0
		var short_title := Loc.t(_room_title) if not _room_title.is_empty() else "MINIMAP"
		draw_string(font, Vector2(PAD + 2.0, foot_y), short_title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 84.0, 11, Color(0.82, 0.94, 1.0, 0.95))
		var hint_col := Color(0.55, 0.96, 1.0, 1.0) if _hovered else Color(0.54, 0.74, 0.88, 0.85)
		draw_string(font, Vector2(size.x - 74.0, foot_y), "[CLICK / M]", HORIZONTAL_ALIGNMENT_RIGHT, 66.0, 10, hint_col)

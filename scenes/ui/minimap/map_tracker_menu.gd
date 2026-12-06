extends CanvasLayer

## Fullscreen Map & Item Tracker menu opened by clicking the corner Minimap or pressing [M].
## Left side: Pixel-art item collection tracker (dark when uncollected, bright when collected).
## Right side: Architectural minimap of all visited rooms and their connections.

const ITEM_CATALOG: Array[Dictionary] = [
	{"id": "s1", "name": "Galaxy S1", "tex_path": "res://assets/items/galaxy_s1_memory_chip.png", "meta": "s1_color_unlocked"},
	{"id": "crowbar", "name": "Xà Beng", "tex_path": "res://assets/items/crowbar.png", "prop": "has_crowbar"},
	{"id": "htc_cam", "name": "Camera HTC M7", "tex_path": "res://assets/items/htc_camera_relic.png", "boss": "r03_htc_one_m7"},
	{"id": "key_red", "name": "Thẻ Từ Đỏ", "tex_path": "res://assets/items/keycards/keycard_red.png", "meta": "r03_term_1"},
	{"id": "key_blue", "name": "Thẻ Từ Xanh", "tex_path": "res://assets/items/keycards/keycard_blue.png", "meta": "r03_term_2"},
	{"id": "key_yellow", "name": "Thẻ Từ Vàng", "tex_path": "res://assets/items/keycards/keycard_yellow.png", "meta": "r03_term_3"},
	{"id": "s_beam", "name": "Kiếm S-Beam", "tex_path": "res://assets/items/light_sword_pixel.png", "meta": "has_s_beam"},
	{"id": "armor_s4", "name": "Giáp Ngực S4", "tex_path": "res://assets/items/chest_armor_s4.png", "meta": "has_chest_armor_item"},
	{"id": "s3", "name": "Galaxy S3", "tex_path": "res://assets/items/galaxy_s3_phone.png", "meta": "has_shard_s3"},
	{"id": "s4", "name": "Galaxy S4", "tex_path": "res://assets/items/galaxy_s4_phone.png", "meta": "has_shard_s4"},
	{"id": "s5", "name": "Galaxy S5", "tex_path": "res://assets/items/galaxy_s5_phone.png", "meta": "has_shard_s5"},
	{"id": "warden", "name": "Rương Giám Ngục", "tex_path": "res://assets/items/warden_locked_chest.png", "meta": "has_warden_chest"},
]

# Normalized structural layout of rooms (grid coords x: 0..6, y: 0..4)
const ROOM_GRAPH: Dictionary = {
	"Hanoi_R01": {"label": "R01\nTRÙNG SINH", "pos": Vector2(5.2, 2.4), "size": Vector2(104, 48), "region": "HÀ NỘI R&D"},
	"Hanoi_MiniBoss1": {"label": "MINI\nBOSS 1", "pos": Vector2(4.0, 2.4), "size": Vector2(82, 46), "region": "HÀ NỘI R&D"},
	"Hanoi_R02": {"label": "R02\nPHÂN TÍCH", "pos": Vector2(2.7, 2.4), "size": Vector2(96, 48), "region": "HÀ NỘI R&D"},
	"Hanoi_R02_Secret": {"label": "R02 ẨN", "pos": Vector2(2.7, 3.45), "size": Vector2(78, 38), "region": "HÀ NỘI R&D"},
	"Hanoi_R03": {"label": "R03\nDATA CORE", "pos": Vector2(1.4, 2.4), "size": Vector2(96, 48), "region": "HÀ NỘI R&D"},
	"Hanoi_R03_HTC": {"label": "KHO M7", "pos": Vector2(1.4, 3.45), "size": Vector2(80, 38), "region": "HÀ NỘI R&D"},
	"Hanoi_R04": {"label": "R04\nTHỬ NGHIỆM", "pos": Vector2(1.4, 1.3), "size": Vector2(96, 46), "region": "HÀ NỘI R&D"},
	"Hanoi_R05": {"label": "R05\nĐẤU TRƯỜNG", "pos": Vector2(2.7, 1.3), "size": Vector2(96, 46), "region": "HÀ NỘI R&D"},
	"Hanoi_R06": {"label": "R06\nTRỤC CHUYỂN", "pos": Vector2(4.0, 1.3), "size": Vector2(96, 46), "region": "HÀ NỘI R&D"},
	"Town": {"label": "HÀ NỘI\nCITY", "pos": Vector2(5.2, 1.3), "size": Vector2(88, 46), "region": "THÀNH PHỐ"},
	"Danang_R06": {"label": "ĐN R06\nBÃI BIỂN", "pos": Vector2(1.0, 0.25), "size": Vector2(86, 42), "region": "ĐÀ NẴNG"},
	"Danang_R07": {"label": "ĐN R07\nKHOANG TÀU", "pos": Vector2(2.05, 0.25), "size": Vector2(88, 42), "region": "ĐÀ NẴNG"},
	"Danang_R08": {"label": "ĐN R08\nĐÊ ĐÁ", "pos": Vector2(3.1, 0.25), "size": Vector2(86, 42), "region": "ĐÀ NẴNG"},
	"Danang_R09": {"label": "ĐN R09\nBOSS", "pos": Vector2(4.15, 0.25), "size": Vector2(82, 42), "region": "ĐÀ NẴNG"},
	"Danang_R10": {"label": "ĐN R10\nCẦU RỒNG", "pos": Vector2(5.2, 0.25), "size": Vector2(88, 42), "region": "ĐÀ NẴNG"},
	"Danang_Secret": {"label": "ĐN ẨN", "pos": Vector2(5.2, -0.55), "size": Vector2(72, 34), "region": "ĐÀ NẴNG"},
}

const ROOM_LINKS: Array = [
	["Hanoi_R01", "Hanoi_MiniBoss1"],
	["Hanoi_MiniBoss1", "Hanoi_R02"],
	["Hanoi_R02", "Hanoi_R02_Secret"],
	["Hanoi_R02", "Hanoi_R03"],
	["Hanoi_R03", "Hanoi_R03_HTC"],
	["Hanoi_R03", "Hanoi_R04"],
	["Hanoi_R04", "Hanoi_R05"],
	["Hanoi_R05", "Hanoi_R06"],
	["Hanoi_R06", "Hanoi_R01"],
	["Hanoi_R06", "Town"],
	["Town", "Danang_R06"],
	["Danang_R06", "Danang_R07"],
	["Danang_R07", "Danang_R08"],
	["Danang_R08", "Danang_R09"],
	["Danang_R09", "Danang_R10"],
	["Danang_R10", "Danang_Secret"],
]

var _is_open := false
var _ui_built := false
var _was_paused := false
var _close_btn: Button
var _item_grid: GridContainer
var _item_count_label: Label
var _skills_label: Label
var _room_status_label: Label
var _map_canvas: Control
var _item_slots: Array[Dictionary] = []
var _pulse := 0.0
var _redraw_accum := 0.0
var _slot_sb_collected: StyleBoxFlat
var _slot_sb_uncollected: StyleBoxFlat

func _ready() -> void:
	add_to_group("map_tracker_menu")
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)

func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_init_slot_styles()
	_build_ui()

func _init_slot_styles() -> void:
	_slot_sb_collected = StyleBoxFlat.new()
	_slot_sb_collected.corner_radius_top_left = 6
	_slot_sb_collected.corner_radius_top_right = 6
	_slot_sb_collected.corner_radius_bottom_right = 6
	_slot_sb_collected.corner_radius_bottom_left = 6
	_slot_sb_collected.border_width_left = 1
	_slot_sb_collected.border_width_top = 1
	_slot_sb_collected.border_width_right = 1
	_slot_sb_collected.border_width_bottom = 1
	_slot_sb_collected.content_margin_left = 4
	_slot_sb_collected.content_margin_right = 4
	_slot_sb_collected.content_margin_top = 4
	_slot_sb_collected.content_margin_bottom = 4
	_slot_sb_collected.bg_color = Color(0.08, 0.18, 0.30, 0.96)
	_slot_sb_collected.border_color = Color(0.45, 0.92, 1.0, 0.98)

	_slot_sb_uncollected = _slot_sb_collected.duplicate() as StyleBoxFlat
	_slot_sb_uncollected.bg_color = Color(0.03, 0.05, 0.08, 0.88)
	_slot_sb_uncollected.border_color = Color(0.14, 0.22, 0.32, 0.60)

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.015, 0.03, 0.06, 0.88)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_menu()
	)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1140, 620)
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.045, 0.08, 0.14, 0.98)
	panel_sb.border_color = Color(0.28, 0.74, 0.96, 0.92)
	panel_sb.border_width_left = 2
	panel_sb.border_width_top = 2
	panel_sb.border_width_right = 2
	panel_sb.border_width_bottom = 2
	panel_sb.corner_radius_top_left = 10
	panel_sb.corner_radius_top_right = 10
	panel_sb.corner_radius_bottom_right = 10
	panel_sb.corner_radius_bottom_left = 10
	panel_sb.content_margin_left = 22
	panel_sb.content_margin_right = 22
	panel_sb.content_margin_top = 18
	panel_sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", panel_sb)
	center.add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	panel.add_child(root_vbox)

	# Header bar
	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = Loc.t("CHRONICLES OF S  ·  BẢN ĐỒ & KHO VẬT PHẨM")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0, 1.0))
	header.add_child(title)

	_close_btn = Button.new()
	_close_btn.text = Loc.t("ĐÓNG [ESC / M]")
	_close_btn.custom_minimum_size = Vector2(150, 36)
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = Color(0.12, 0.24, 0.38, 1.0)
	btn_sb.border_color = Color(0.36, 0.82, 0.98, 0.95)
	btn_sb.border_width_left = 1
	btn_sb.border_width_top = 1
	btn_sb.border_width_right = 1
	btn_sb.border_width_bottom = 1
	btn_sb.corner_radius_top_left = 6
	btn_sb.corner_radius_top_right = 6
	btn_sb.corner_radius_bottom_right = 6
	btn_sb.corner_radius_bottom_left = 6
	_close_btn.add_theme_stylebox_override("normal", btn_sb)
	_close_btn.add_theme_font_size_override("font_size", 14)
	_close_btn.pressed.connect(close_menu)
	header.add_child(_close_btn)

	# Body split: Left = Item Tracker, Right = Visited Rooms Map
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root_vbox.add_child(body)

	# === LEFT PANEL: ITEM TRACKER ===
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.43
	left_panel.add_theme_stylebox_override("panel", _make_subpanel_style())
	body.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vbox)

	var left_head := HBoxContainer.new()
	left_vbox.add_child(left_head)
	var item_title := Label.new()
	item_title.text = Loc.t("VẬT PHẨM ĐÃ NHẶT")
	item_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_title.add_theme_font_size_override("font_size", 16)
	item_title.add_theme_color_override("font_color", Color(0.48, 0.88, 1.0, 1.0))
	left_head.add_child(item_title)

	_item_count_label = Label.new()
	_item_count_label.text = "0 / 12"
	_item_count_label.add_theme_font_size_override("font_size", 15)
	_item_count_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52, 1.0))
	left_head.add_child(_item_count_label)

	_item_grid = GridContainer.new()
	_item_grid.columns = 3
	_item_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_item_grid.add_theme_constant_override("h_separation", 10)
	_item_grid.add_theme_constant_override("v_separation", 10)
	left_vbox.add_child(_item_grid)

	for item_def in ITEM_CATALOG:
		var slot := _create_item_slot(item_def)
		_item_grid.add_child(slot["root"])
		_item_slots.append(slot)

	_skills_label = Label.new()
	_skills_label.text = Loc.t("Kỹ năng: Chưa mở khóa")
	_skills_label.add_theme_font_size_override("font_size", 13)
	_skills_label.add_theme_color_override("font_color", Color(0.55, 0.94, 0.78, 0.95))
	left_vbox.add_child(_skills_label)

	# === RIGHT PANEL: VISITED ROOMS MINIMAP ===
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.57
	right_panel.add_theme_stylebox_override("panel", _make_subpanel_style())
	body.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_vbox)

	var right_head := HBoxContainer.new()
	right_vbox.add_child(right_head)
	var map_title := Label.new()
	map_title.text = Loc.t("CẤU TRÚC CÁC PHÒNG ĐÃ ĐI QUA")
	map_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_title.add_theme_font_size_override("font_size", 16)
	map_title.add_theme_color_override("font_color", Color(0.48, 0.88, 1.0, 1.0))
	right_head.add_child(map_title)

	_room_status_label = Label.new()
	_room_status_label.text = ""
	_room_status_label.add_theme_font_size_override("font_size", 13)
	_room_status_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52, 1.0))
	right_head.add_child(_room_status_label)

	_map_canvas = Control.new()
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_canvas.draw.connect(_draw_world_rooms)
	right_vbox.add_child(_map_canvas)

	var legend := Label.new()
	legend.text = Loc.t("● Vàng/Cyan: Phòng hiện tại   ■ Xanh: Phòng đã đi qua   — Hành lang kết nối")
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override("font_size", 12)
	legend.add_theme_color_override("font_color", Color(0.68, 0.82, 0.92, 0.88))
	right_vbox.add_child(legend)

func _make_subpanel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.025, 0.05, 0.095, 0.95)
	sb.border_color = Color(0.18, 0.44, 0.66, 0.78)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_right = 8
	sb.corner_radius_bottom_left = 8
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

func _create_item_slot(item_def: Dictionary) -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(128, 92)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var icon := TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(46, 46)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex_path: String = str(item_def.get("tex_path", ""))
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		var loaded_tex := ResourceLoader.load(tex_path) as Texture2D
		if loaded_tex != null:
			icon.texture = loaded_tex
	vb.add_child(icon)

	var lbl := Label.new()
	lbl.text = Loc.t(str(item_def["name"]))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(lbl)

	return {"root": card, "icon": icon, "label": lbl, "def": item_def}

func _is_item_collected(gm: Node, item_def: Dictionary) -> bool:
	if gm == null:
		return false
	if item_def.has("boss"):
		var boss_key := str(item_def["boss"])
		var defeated = gm.get("defeated_bosses")
		if defeated is Dictionary and bool(defeated.get(boss_key, false)):
			return true
		if bool(gm.get_meta(boss_key, false)):
			return true
	if item_def.has("prop"):
		var prop_name := str(item_def["prop"])
		if prop_name in gm and bool(gm.get(prop_name)):
			return true
	if item_def.has("meta"):
		var meta_name := str(item_def["meta"])
		if bool(gm.get_meta(meta_name, false)):
			return true
		if meta_name == "s1_color_unlocked" and bool(gm.get_meta("s1_collected", false)):
			return true
	return false

func _refresh_tracker() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var count := 0
	for slot in _item_slots:
		var def: Dictionary = slot["def"]
		var collected := _is_item_collected(gm, def)
		if collected:
			count += 1
		var card: PanelContainer = slot["root"]
		var icon: TextureRect = slot["icon"]
		var lbl: Label = slot["label"]
		if collected:
			icon.modulate = Color(1.0, 1.0, 1.0, 1.0)
			lbl.text = Loc.t(str(def["name"]))
			lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
			card.add_theme_stylebox_override("panel", _slot_sb_collected)
		else:
			# Dark silhouette when uncollected
			icon.modulate = Color(0.10, 0.13, 0.18, 0.85)
			lbl.text = "???"
			lbl.add_theme_color_override("font_color", Color(0.42, 0.50, 0.58, 0.72))
			card.add_theme_stylebox_override("panel", _slot_sb_uncollected)

	_item_count_label.text = "%d / %d" % [count, _item_slots.size()]
	if gm != null:
		var sk: Array[String] = []
		for s in ["dash", "double_jump", "air_dash"]:
			if gm.has_method("has_skill") and bool(gm.call("has_skill", s)):
				sk.append(s.to_upper().replace("_", " "))
		_skills_label.text = Loc.t("Kỹ năng đã mở: ") + (" · ".join(sk) if not sk.is_empty() else Loc.t("Chưa mở khóa"))
		var cur_id := str(gm.get("current_room_id"))
		var visited: Dictionary = gm.get("visited_rooms") if "visited_rooms" in gm else {}
		_room_status_label.text = Loc.t("Đã khám phá: %d phòng  |  Hiện tại: %s") % [maxi(1, visited.size()), cur_id]
	if is_instance_valid(_map_canvas):
		_map_canvas.queue_redraw()

func _draw_world_rooms() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var visited: Dictionary = gm.get("visited_rooms") if (gm != null and "visited_rooms" in gm) else {"Hanoi_R01": true}
	var current_id: String = str(gm.get("current_room_id")) if gm != null else "Hanoi_R01"
	if not visited.has(current_id):
		visited[current_id] = true

	var sz := _map_canvas.size
	var cell_w := sz.x / 6.2
	var cell_h := sz.y / 4.8
	var origin := Vector2(28.0, 56.0)

	var room_rect := func(id: String) -> Rect2:
		var info: Dictionary = ROOM_GRAPH[id]
		var gp: Vector2 = info["pos"]
		var rsz: Vector2 = info["size"]
		var center := origin + Vector2(gp.x * cell_w, (gp.y + 0.5) * cell_h)
		return Rect2(center - rsz * 0.5, rsz)

	# 1. Draw corridor links between visited rooms
	for pair in ROOM_LINKS:
		var a: String = pair[0]
		var b: String = pair[1]
		if not ROOM_GRAPH.has(a) or not ROOM_GRAPH.has(b):
			continue
		var va := bool(visited.get(a, false))
		var vb := bool(visited.get(b, false))
		if va and vb:
			var ra: Rect2 = room_rect.call(a)
			var rb: Rect2 = room_rect.call(b)
			_map_canvas.draw_line(ra.get_center(), rb.get_center(), Color(0.32, 0.82, 0.98, 0.85), 3.0)

	# 2. Draw visited room boxes
	var font := ThemeDB.fallback_font
	for id: String in ROOM_GRAPH:
		if not bool(visited.get(id, false)):
			continue
		var info: Dictionary = ROOM_GRAPH[id]
		var rect: Rect2 = room_rect.call(id)
		var is_cur := id == current_id
		var fill := Color(0.14, 0.36, 0.56, 0.96) if is_cur else Color(0.08, 0.18, 0.30, 0.92)
		var border := Color(1.0, 0.88, 0.42, 1.0) if is_cur else Color(0.32, 0.76, 0.96, 0.88)
		_map_canvas.draw_rect(rect, fill, true)
		_map_canvas.draw_rect(rect, border, false, 2.5 if is_cur else 1.5)
		if font != null:
			var lines := Loc.t(str(info["label"])).split("\n")
			var base_y := rect.position.y + rect.size.y * 0.5 - float(lines.size() - 1) * 6.5 + 4.0
			for li in range(lines.size()):
				_map_canvas.draw_string(font, Vector2(rect.position.x, base_y + float(li) * 13.0), lines[li], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 11, Color(1.0, 0.96, 0.78, 1.0) if is_cur else Color(0.86, 0.95, 1.0, 0.95))
		if is_cur:
			var pulse_r := 4.5 + 1.4 * sin(_pulse * 5.0)
			_map_canvas.draw_circle(Vector2(rect.end.x - 10.0, rect.position.y + 10.0), pulse_r, Color(1.0, 0.42, 0.54, 1.0))

func toggle_menu() -> void:
	if _is_open:
		close_menu()
	else:
		open_menu()

func open_menu() -> void:
	if _is_open:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and (bool(gm.get("upgrade_dialog_open")) or bool(gm.get("shop_dialog_open"))):
		return
	_ensure_ui_built()
	_is_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	_redraw_accum = 0.0
	set_process(true)
	_refresh_tracker()
	if is_instance_valid(_close_btn):
		_close_btn.grab_focus()

func close_menu() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	set_process(false)
	get_tree().paused = _was_paused

func _process(dt: float) -> void:
	if not _is_open:
		set_process(false)
		return
	_pulse += dt
	_redraw_accum += dt
	if _redraw_accum < 0.05:
		return
	_redraw_accum = 0.0
	if is_instance_valid(_map_canvas):
		_map_canvas.queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_M:
		toggle_menu()
		get_viewport().set_input_as_handled()
	elif _is_open and event.physical_keycode == KEY_ESCAPE:
		close_menu()
		get_viewport().set_input_as_handled()

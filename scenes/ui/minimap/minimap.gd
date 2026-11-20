extends Control

const PAD := 8.0
const TITLE_HEIGHT := 19.0
const CELL_SIZE := 18.0
const BORDER := Color("#5899aa")
const VISITED_BORDER := Color("#a4d1bb")
const PLAYER_MARK := Color("#ffe295")

var _room_cells: Array[Vector3i] = []
var _room_title := ""
var _map_area: Control
var _focus_cell := Vector2.ZERO
var _map_layer := 0

func _ready() -> void:
	_map_area = Control.new()
	_map_area.clip_contents = true
	_map_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map_area)
	_map_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_area.offset_left = PAD
	_map_area.offset_top = PAD
	_map_area.offset_right = -PAD
	_map_area.offset_bottom = -(PAD + TITLE_HEIGHT)
	_map_area.draw.connect(_draw_map)
	MetSys.map_updated.connect(_update_room)
	_update_room()

func _update_room() -> void:
	var world := get_tree().get_first_node_in_group("world_controller")
	_room_cells.clear()
	_room_title = ""
	if world != null and is_instance_valid(world.current_room):
		var room: Node2D = world.current_room
		_room_cells = MetSys.map_data.get_cells_assigned_to(room.scene_file_path)
		_room_title = str(room.room_title)
	if not _room_cells.is_empty():
		_map_layer = _room_cells[0].z
		var center := Vector2.ZERO
		for coords in _room_cells:
			center += Vector2(coords.x + 0.5, coords.y + 0.5)
		_focus_cell = center / _room_cells.size()
	queue_redraw()
	_map_area.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.09, 0.88))
	draw_rect(Rect2(Vector2.ZERO, size), BORDER, false, 1.5)
	draw_string(ThemeDB.fallback_font, Vector2(PAD, size.y - 8.0), _room_title,
		HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0, 13, PLAYER_MARK)

func _draw_map() -> void:
	if MetSys.save_data == null:
		return

	var marker := _map_area.size * 0.5
	var origin := marker - _focus_cell * CELL_SIZE

	for coords: Vector3i in MetSys.map_data.cells:
		if coords.z != _map_layer or not MetSys.is_cell_discovered(coords, false):
			continue
		var point := origin + Vector2(coords.x, coords.y) * CELL_SIZE
		var cell: MetroidvaniaSystem.MapData.CellData = MetSys.map_data.get_cell_at(coords)
		_map_area.draw_rect(Rect2(point, Vector2.ONE * CELL_SIZE), cell.get_color().lightened(0.12))
		_draw_borders(cell, point, CELL_SIZE, VISITED_BORDER)

	if not _room_cells.is_empty():
		_map_area.draw_circle(marker, 4.5, Color("#08131d"), true, -1.0, true)
		_map_area.draw_circle(marker, 3.0, PLAYER_MARK, true, -1.0, true)

func _draw_borders(cell: MetroidvaniaSystem.MapData.CellData, point: Vector2, edge: float, color: Color) -> void:
	var corners := [point + Vector2(edge, 0), point + Vector2(edge, edge), point + Vector2(0, edge), point]
	for side in 4:
		var border := cell.get_border(side)
		if border < 0:
			continue
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % 4]
		if border == 0:
			_map_area.draw_line(from, to, color)
		else:
			_map_area.draw_line(from, from.lerp(to, 0.27), color)
			_map_area.draw_line(from.lerp(to, 0.73), to, color)

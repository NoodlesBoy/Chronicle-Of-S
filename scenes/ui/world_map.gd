extends CanvasLayer

const HIGHLIGHT := Color("#f9e087")

var _view: MapView
var _map: Control
var _labels: Control
var _location: Label
var _origin: Vector2i
var _active_room: String
var _layer := -1
var _heading: Label

func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.015, 0.045, 0.042, 0.97)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	center.add_child(column)
	_heading = _add_label(column, "", 38, Color("#b4f3c8"))
	_location = _add_label(column, "", 19, HIGHLIGHT)

	_map = Control.new()
	column.add_child(_map)
	_labels = Control.new()
	_labels.z_index = 1
	_map.add_child(_labels)
	_labels.draw.connect(_draw_rooms)
	_add_label(column, "M để đóng bản đồ", 16, Color("#b1c8be"))

func _set_layer(layer: int) -> void:
	if layer == _layer:
		return
	_layer = layer
	var bounds := Rect2i()
	for cell: Vector3i in MetSys.map_data.cells:
		if cell.z == layer:
			var tile := Rect2i(Vector2i(cell.x, cell.y), Vector2i.ONE)
			bounds = bounds.merge(tile) if bounds.has_area() else tile
	_origin = bounds.position
	_heading.text = MetSys.get_layer_name(layer).to_upper()
	_map.custom_minimum_size = Vector2(bounds.size) * Vector2(MetSys.CELL_SIZE)
	_view = MetSys.make_map_view(_map, _origin, bounds.size, layer)

func _add_label(parent: Control, value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _draw_rooms() -> void:
	var cell_size := Vector2(MetSys.CELL_SIZE)
	for room: String in MetSys.map_data.assigned_scenes:
		var cells: Array = MetSys.map_data.assigned_scenes[room]
		if cells.is_empty() or cells[0].z != _layer or not MetSys.is_cell_discovered(cells[0], false):
			continue
		var bounds := Rect2()
		for i in cells.size():
			var cell: Vector3i = cells[i]
			var rect := Rect2(Vector2(Vector2i(cell.x, cell.y) - _origin) * cell_size, cell_size)
			bounds = rect if i == 0 else bounds.merge(rect)
		var active := room == _active_room
		if active:
			_labels.draw_rect(bounds.grow(-2), HIGHLIGHT, false, 2.0)
		var file := ResourceUID.ensure_path(room).get_file()
		var code := "R02 ẨN" if file == "r02_secret_archive.tscn" else ("BOSS 1" if file == "mini_boss_1.tscn" else file.get_slice("_", 0).to_upper())
		_labels.draw_string(ThemeDB.fallback_font, bounds.position + Vector2(0, bounds.size.y / 2.0 + 5),
			code, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, 14, HIGHLIGHT if active else Color.WHITE)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.physical_keycode != KEY_M:
		return
	if visible:
		hide()
		get_tree().paused = false
	elif not get_tree().paused:
		var world := get_tree().get_first_node_in_group("world_controller")
		if world == null or not is_instance_valid(world.current_room) or world.transitioning:
			return
		var room: Node2D = world.current_room
		_active_room = MetSys.map_data.get_room_from_scene_path(room.scene_file_path, false)
		var cells := MetSys.map_data.get_cells_assigned_to(room.scene_file_path)
		if cells.is_empty():
			return
		_location.text = room.room_title
		_set_layer(cells[0].z)
		_view.update_all()
		_labels.queue_redraw()
		show()
		get_tree().paused = true
	else:
		return
	get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if visible:
		get_tree().paused = false

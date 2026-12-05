extends CanvasLayer

signal closed
signal line_changed(line_index: int)

var progression: Node:
	get:
		return get_node_or_null("/root/GameManager")

var lines: PackedStringArray = []
var current_index: int = 0
var speaker_name: String = "Kiên Cún Con"
var portrait_tex: Texture2D
var player: Node
var previous_pause: bool = false
var _center_text := false
var _is_closed := false
var _reveal: Tween

# Các thông số tùy chỉnh giao diện Textbox được truyền từ Inspector của NPC
var box_width: float = 920.0
var box_height: float = 218.0
var box_bottom_margin: float = 32.0
var bg_color: Color = Color(0.03, 0.07, 0.13, 0.97)
var border_color: Color = Color(0.28, 0.86, 0.96, 1.0)
var border_width: int = 2
var corner_radius: int = 10
var backdrop_color: Color = Color(0.01, 0.03, 0.06, 0.55)
var speaker_font_size: int = 18
var speaker_color: Color = Color(0.45, 0.95, 1.0, 1.0)
var body_font_size: int = 19
var body_color: Color = Color(0.95, 0.98, 1.0, 1.0)
var typing_speed: float = 34.0
var show_portrait: bool = true
var portrait_size: float = 124.0
var next_button_text: String = "TIẾP TỤC"
var close_button_text: String = "ĐÓNG"
var custom_final_button_text: String = ""

var name_label: Label
var body_label: Label
var next_button: Button
var close_button: Button

func _init() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_ALWAYS

func apply_style_config(cfg: Dictionary) -> void:
	if cfg.is_empty():
		return
	# Keep a single unified visual frame across the entire project; callers only adjust content/layout flags.
	typing_speed = maxf(1.0, float(cfg.get("typing_speed", typing_speed)))
	show_portrait = bool(cfg.get("show_portrait", show_portrait))
	portrait_size = float(cfg.get("portrait_size", portrait_size))
	next_button_text = str(cfg.get("next_button_text", next_button_text))
	close_button_text = str(cfg.get("close_button_text", close_button_text))
	if cfg.has("center_text"):
		_center_text = bool(cfg["center_text"])

func open_dialogue(speaker: String, dialogue_lines: PackedStringArray, portrait: Texture2D, target_player: Node, center_text: bool = false, style_config: Dictionary = {}) -> void:
	speaker_name = Loc.t(speaker if not speaker.strip_edges().is_empty() else "Kiên Cún Con")
	var translated_lines := PackedStringArray()
	for ln in dialogue_lines:
		translated_lines.append(Loc.t(ln))
	lines = translated_lines
	portrait_tex = portrait
	player = target_player
	_center_text = center_text
	apply_style_config(style_config)
	current_index = 0
	if lines.is_empty():
		queue_free()
		return
	add_to_group("gameplay_modal")
	if progression != null:
		progression.upgrade_dialog_open = true
		if progression.has_method("isolate_menu_input"):
			progression.isolate_menu_input(player)
	previous_pause = get_tree().paused
	get_tree().paused = true
	_build_ui()
	_refresh_line()

func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = backdrop_color
	add_child(shade)

	var half_w := box_width * 0.5
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -half_w
	panel.offset_right = half_w
	panel.offset_top = -(box_bottom_margin + box_height)
	panel.offset_bottom = -box_bottom_margin
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.set_border_width_all(border_width)
	style.border_color = border_color
	style.set_corner_radius_all(corner_radius)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", style)
	shade.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	margin.add_child(hbox)

	if show_portrait and portrait_tex != null:
		var port_col := VBoxContainer.new()
		port_col.alignment = BoxContainer.ALIGNMENT_CENTER
		port_col.add_theme_constant_override("separation", 6)
		port_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		var port_frame := PanelContainer.new()
		var pstyle := StyleBoxFlat.new()
		pstyle.bg_color = bg_color.lightened(0.08)
		pstyle.set_border_width_all(2)
		pstyle.border_color = border_color.lightened(0.15)
		pstyle.set_corner_radius_all(8)
		port_frame.add_theme_stylebox_override("panel", pstyle)
		port_frame.custom_minimum_size = Vector2(portrait_size + 8.0, portrait_size + 8.0)
		port_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var tex_rect := TextureRect.new()
		tex_rect.texture = portrait_tex
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.custom_minimum_size = Vector2(portrait_size, portrait_size)
		port_frame.add_child(tex_rect)
		port_col.add_child(port_frame)

		name_label = Label.new()
		name_label.text = speaker_name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", speaker_font_size)
		name_label.add_theme_color_override("font_color", speaker_color)
		port_col.add_child(name_label)

		hbox.add_child(port_col)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	hbox.add_child(vbox)

	if (not show_portrait or portrait_tex == null) and not speaker_name.strip_edges().is_empty():
		name_label = Label.new()
		name_label.text = speaker_name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _center_text else HORIZONTAL_ALIGNMENT_LEFT
		name_label.add_theme_font_size_override("font_size", speaker_font_size)
		name_label.add_theme_color_override("font_color", speaker_color)
		vbox.add_child(name_label)

	body_label = Label.new()
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	if _center_text:
		body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body_label.add_theme_font_size_override("font_size", body_font_size)
	body_label.add_theme_color_override("font_color", body_color)
	vbox.add_child(body_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	vbox.add_child(footer)

	next_button = Button.new()
	next_button.text = next_button_text
	next_button.custom_minimum_size = Vector2(240, 38)
	next_button.add_theme_font_size_override("font_size", 16)
	next_button.add_theme_color_override("font_color", Color(0.88, 0.98, 1.0, 1.0))
	next_button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	next_button.add_theme_color_override("font_focus_color", Color(1.0, 1.0, 1.0, 1.0))
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.06, 0.14, 0.24, 0.95)
	btn_normal.set_border_width_all(2)
	btn_normal.border_color = border_color
	btn_normal.set_corner_radius_all(8)
	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.11, 0.25, 0.40, 0.98)
	btn_hover.border_color = border_color.lightened(0.22)
	var btn_pressed := btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color(0.04, 0.10, 0.18, 1.0)
	next_button.add_theme_stylebox_override("normal", btn_normal)
	next_button.add_theme_stylebox_override("hover", btn_hover)
	next_button.add_theme_stylebox_override("focus", btn_hover)
	next_button.add_theme_stylebox_override("pressed", btn_pressed)
	next_button.pressed.connect(advance)
	footer.add_child(next_button)
	next_button.grab_focus()

func _refresh_line() -> void:
	body_label.text = lines[current_index]
	body_label.visible_ratio = 0.0
	if is_instance_valid(next_button):
		var final_txt := custom_final_button_text if not custom_final_button_text.is_empty() else close_button_text
		next_button.text = Loc.t(next_button_text if (current_index + 1 < lines.size()) else final_txt)
	if _reveal != null and _reveal.is_running():
		_reveal.kill()
	_reveal = create_tween()
	_reveal.tween_property(body_label, "visible_ratio", 1.0, lines[current_index].length() / maxf(1.0, typing_speed))
	line_changed.emit(current_index)

func advance() -> void:
	if _reveal != null and _reveal.is_running():
		_reveal.kill()
		body_label.visible_ratio = 1.0
		return
	if current_index + 1 < lines.size():
		current_index += 1
		_refresh_line()
	else:
		close()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("attack") or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		advance()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if _is_closed:
		return
	_is_closed = true
	remove_from_group("gameplay_modal")
	if progression != null:
		if progression.has_method("isolate_menu_input"):
			progression.isolate_menu_input(player)
		progression.upgrade_dialog_open = false
	get_viewport().gui_release_focus()
	get_tree().paused = previous_pause
	closed.emit()
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(progression):
		progression.upgrade_dialog_open = false
	if not _is_closed and is_inside_tree():
		get_tree().paused = previous_pause

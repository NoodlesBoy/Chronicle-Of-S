extends CanvasLayer
class_name ItemPickupShowcase

signal finished

const TEX_KEYCARD_RED: Texture2D = preload("res://assets/items/keycards/keycard_red.png")
const TEX_KEYCARD_BLUE: Texture2D = preload("res://assets/items/keycards/keycard_blue.png")
const TEX_KEYCARD_YELLOW: Texture2D = preload("res://assets/items/keycards/keycard_yellow.png")
const STORY_EVOLUTION_TYPES := ["antenna", "shard_s2", "shard_s3", "crowbar", "story_item"]

static var _shared_silhouette_shader_ref: WeakRef = null

var item_type: String = "generic"
var item_title: String = "ĐÃ NHẶT VẬT PHẨM"
var item_lines: PackedStringArray = []
var item_world_pos: Vector2 = Vector2.ZERO
var item_texture: Texture2D = null
var evolved_texture: Texture2D = null
var enable_evolution: bool = false
var speaker_portrait: Texture2D = null
var speaker_name: String = ""
var accent_color: Color = Color(0.32, 0.94, 1.0, 1.0)
var player_node: Node = null

var _previous_pause: bool = false
var _phase: int = 0 # 0 = animating item to center, 1 = waiting for text box advance, 2 = closing
var _time: float = 0.0
var _move_progress: float = 0.0
var _glow_intensity: float = 0.0
var _evo_progress: float = 0.0
var _evo_white_mix: float = 0.0
var _evo_show_evolved: bool = false
var _evo_shock_progress: float = 0.0
var _evo_flash_alpha: float = 0.0
var _intro_tween: Tween
var _vignette_mat: ShaderMaterial
var _flash_rect: ColorRect
var _item_canvas: ShowcaseItemCanvas
var _textbox_panel: PanelContainer
var _title_label: Label
var _body_label: Label
var _next_button: Button
var _current_line_idx: int = 0
var _reveal_tween: Tween
var _start_screen_pos: Vector2 = Vector2(640.0, 360.0)
var _target_screen_pos: Vector2 = Vector2(640.0, 250.0)

func _init() -> void:
	layer = 98
	process_mode = Node.PROCESS_MODE_ALWAYS

static func _get_silhouette_shader() -> Shader:
	var sh: Shader = _shared_silhouette_shader_ref.get_ref() as Shader if _shared_silhouette_shader_ref != null else null
	if sh == null:
		sh = Shader.new()
		sh.code = """
shader_type canvas_item;
uniform float white_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec3 rgb = mix(tex.rgb, tint_color.rgb, white_mix);
	COLOR = vec4(rgb, tex.a);
}
"""
		_shared_silhouette_shader_ref = weakref(sh)
	return sh

static func show_pickup(
	tree: SceneTree,
	type_id: String,
	title: String,
	lines: PackedStringArray,
	world_pos: Vector2 = Vector2.ZERO,
	accent: Color = Color(0.32, 0.94, 1.0, 1.0),
	tex: Texture2D = null,
	on_finished: Callable = Callable(),
	portrait: Texture2D = null,
	speaker: String = "",
	evolved_tex: Texture2D = null,
	force_evolution: int = -1
) -> ItemPickupShowcase:
	if tree == null or tree.root == null:
		if on_finished.is_valid():
			on_finished.call()
		return null
	var showcase := ItemPickupShowcase.new()
	showcase.item_type = type_id
	showcase.item_title = title
	showcase.item_lines = lines if not lines.is_empty() else PackedStringArray([title])
	showcase.item_world_pos = world_pos
	showcase.accent_color = accent
	showcase.item_texture = tex
	showcase.evolved_texture = evolved_tex
	if force_evolution == 1:
		showcase.enable_evolution = true
	elif force_evolution == 0:
		showcase.enable_evolution = false
	else:
		showcase.enable_evolution = type_id in STORY_EVOLUTION_TYPES or evolved_tex != null
	showcase.speaker_portrait = portrait
	showcase.speaker_name = speaker
	showcase.player_node = tree.get_first_node_in_group("player")
	if on_finished.is_valid():
		showcase.finished.connect(on_finished, CONNECT_ONE_SHOT)
	tree.root.add_child(showcase)
	showcase.start_showcase()
	return showcase

func start_showcase() -> void:
	add_to_group("gameplay_modal")
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.upgrade_dialog_open = true
		if gm.has_method("isolate_menu_input"):
			gm.isolate_menu_input(player_node)
	_previous_pause = get_tree().paused
	get_tree().paused = true

	var vp_rect := get_viewport().get_visible_rect()
	var vp_size := vp_rect.size if vp_rect.size.x > 0 else Vector2(1280.0, 720.0)
	_target_screen_pos = Vector2(vp_size.x * 0.5, vp_size.y * 0.36)
	if item_world_pos != Vector2.ZERO:
		var canvas_xform := get_viewport().get_canvas_transform()
		_start_screen_pos = canvas_xform * item_world_pos
		_start_screen_pos.x = clampf(_start_screen_pos.x, 80.0, vp_size.x - 80.0)
		_start_screen_pos.y = clampf(_start_screen_pos.y, 80.0, vp_size.y - 80.0)
	else:
		_start_screen_pos = _target_screen_pos + Vector2(0.0, 60.0)

	_play_pickup_sfx()
	_build_ui(vp_size)
	_run_intro_sequence()

func _play_pickup_sfx() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null: gm.play_sfx("pickup_item",0.02)


func _build_ui(vp_size: Vector2) -> void:
	# 1. Vignette Darkening Shader (tối dần từ xung quanh vào giữa, tâm sáng rực tại món đồ)
	var vignette_rect := ColorRect.new()
	vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center_uv = vec2(0.5, 0.36);
uniform vec4 glow_color : source_color = vec4(0.32, 0.94, 1.0, 1.0);

void fragment() {
	vec2 aspect = vec2(1280.0 / 720.0, 1.0);
	float dist = length((UV - center_uv) * aspect);
	float outer_dark = smoothstep(0.10, 0.68, dist);
	float alpha = mix(0.45, 0.94, outer_dark) * progress;
	float center_halo = exp(-dist * dist * 16.0) * 0.28 * progress;
	vec3 col = mix(vec3(0.01, 0.02, 0.05), glow_color.rgb * 0.35, center_halo);
	COLOR = vec4(col, alpha);
}
"""
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = sh
	_vignette_mat.set_shader_parameter("progress", 0.0)
	_vignette_mat.set_shader_parameter("center_uv", Vector2(_target_screen_pos.x / vp_size.x, _target_screen_pos.y / vp_size.y))
	_vignette_mat.set_shader_parameter("glow_color", accent_color)
	vignette_rect.material = _vignette_mat
	add_child(vignette_rect)

	# 2. Item Showcase Canvas (đẩy món đồ từ vị trí nhặt vào giữa và phát sáng)
	_item_canvas = ShowcaseItemCanvas.new()
	_item_canvas.showcase = self
	_item_canvas.position = _start_screen_pos
	_item_canvas.scale = Vector2(0.45, 0.45)
	_item_canvas.setup_sprite()
	add_child(_item_canvas)

	# 2b. Evolution Reveal Flash Overlay (chớp trắng/accent nhẹ khi tiến hóa xong)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.visible = false
	add_child(_flash_rect)

	# 3. Bottom Text Box (chỉ hiện ra sau khi món đồ đã vào giữa và phát sáng)
	_textbox_panel = PanelContainer.new()
	_textbox_panel.anchor_left = 0.5
	_textbox_panel.anchor_right = 0.5
	_textbox_panel.anchor_top = 1.0
	_textbox_panel.anchor_bottom = 1.0
	_textbox_panel.offset_left = -minf(560.0, vp_size.x * 0.5 - 24.0)
	_textbox_panel.offset_right = minf(560.0, vp_size.x * 0.5 - 24.0)
	_textbox_panel.offset_top = -378.0
	_textbox_panel.offset_bottom = -28.0
	_textbox_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_textbox_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_textbox_panel.modulate.a = 0.0
	_textbox_panel.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.07, 0.13, 0.97)
	style.set_border_width_all(2)
	style.border_color = Color(0.28, 0.86, 0.96, 1.0)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 8
	_textbox_panel.add_theme_stylebox_override("panel", style)
	add_child(_textbox_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	_textbox_panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	margin.add_child(hbox)

	if speaker_portrait != null:
		var port_col := VBoxContainer.new()
		port_col.alignment = BoxContainer.ALIGNMENT_CENTER
		port_col.add_theme_constant_override("separation", 6)
		port_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		var port_frame := PanelContainer.new()
		var pstyle := StyleBoxFlat.new()
		pstyle.bg_color = Color(0.03, 0.07, 0.13, 0.97).lightened(0.08)
		pstyle.set_border_width_all(2)
		pstyle.border_color = Color(0.28, 0.86, 0.96, 1.0).lightened(0.15)
		pstyle.set_corner_radius_all(8)
		port_frame.add_theme_stylebox_override("panel", pstyle)
		port_frame.custom_minimum_size = Vector2(124, 124)
		port_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

		var tex_rect := TextureRect.new()
		tex_rect.texture = speaker_portrait
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.custom_minimum_size = Vector2(116, 116)
		port_frame.add_child(tex_rect)
		port_col.add_child(port_frame)

		if not speaker_name.strip_edges().is_empty():
			var spk_lbl := Label.new()
			spk_lbl.text = speaker_name
			spk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			spk_lbl.add_theme_font_size_override("font_size", 24)
			spk_lbl.add_theme_color_override("font_color", accent_color.lightened(0.25))
			port_col.add_child(spk_lbl)

		hbox.add_child(port_col)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	hbox.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = item_title
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 29)
	_title_label.add_theme_color_override("font_color", accent_color.lightened(0.22))
	vbox.add_child(_title_label)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 2)
	sep.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.45)
	vbox.add_child(sep)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body_label.add_theme_font_size_override("font_size", 24)
	_body_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
	vbox.add_child(_body_label)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(footer)

	_next_button = Button.new()
	_next_button.text = "TIẾP TỤC [J / SPACE / E]"
	_next_button.custom_minimum_size = Vector2(480, 60)
	_next_button.add_theme_font_size_override("font_size", 21)
	_next_button.pressed.connect(advance)
	footer.add_child(_next_button)

func _run_intro_sequence() -> void:
	if _intro_tween != null and _intro_tween.is_running():
		_intro_tween.kill()
	_intro_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if not enable_evolution:
		# Giai đoạn 1: Xung quanh tối dần vào giữa + Món đồ được đẩy từ vị trí nhặt vào chính giữa màn hình
		_intro_tween.tween_method(func(v: float):
			_move_progress = v
			if is_instance_valid(_vignette_mat):
				_vignette_mat.set_shader_parameter("progress", v)
			if is_instance_valid(_item_canvas):
				var eased := 1.0 - pow(1.0 - v, 3.0)
				_item_canvas.position = _start_screen_pos.lerp(_target_screen_pos, eased)
				_item_canvas.scale = Vector2.ONE * lerpf(0.48, 1.38, eased)
		, 0.0, 1.0, 1.04)
		# Giai đoạn 2: Món đồ ở chính giữa bùng phát sáng
		_intro_tween.tween_method(func(g: float):
			_glow_intensity = g
			if is_instance_valid(_item_canvas):
				var bounce := 1.38 + sin(g * PI) * 0.24
				_item_canvas.scale = Vector2.ONE * bounce
		, 0.0, 1.0, 0.56)
		_intro_tween.tween_callback(_reveal_textbox)
		return

	# === OPTION C: HYBRID POKÉMON EVOLUTION SHOWCASE (Story Items) ===
	# Nhịp 1 (1.20s): Tụ năng lượng + bay vào tâm chậm rãi, tạo không khí
	_intro_tween.tween_method(func(v: float):
		_move_progress = v
		if is_instance_valid(_vignette_mat):
			_vignette_mat.set_shader_parameter("progress", v)
		if is_instance_valid(_item_canvas):
			var eased := 1.0 - pow(1.0 - v, 3.0)
			_item_canvas.position = _start_screen_pos.lerp(_target_screen_pos, eased)
			_item_canvas.scale = Vector2.ONE * lerpf(0.48, 1.38, eased)
	, 0.0, 1.0, 1.20)

	# Nhịp 2 (2.40s): Silhouette trắng nhấp nháy từ chậm đến dồn dập giữa dạng cũ -> dạng mới
	_intro_tween.tween_method(func(e: float):
		_evo_progress = e
		_glow_intensity = lerpf(0.25, 1.25, e)
		_evo_white_mix = clampf(e / 0.14, 0.0, 1.0)
		var wave := sin(pow(e, 2.0) * 34.0)
		_evo_show_evolved = (wave > 0.0) or e > 0.93
		if is_instance_valid(_item_canvas):
			var pulse_s := 1.38 + wave * 0.24 * (0.30 + 0.70 * e)
			_item_canvas.scale = Vector2.ONE * pulse_s
	, 0.0, 1.0, 2.40)

	# Nhịp 3 (0.75s): Chớp sáng bùng nổ + sóng xung kích + nảy bật hiện hình mới
	_intro_tween.tween_callback(func():
		_evo_show_evolved = true
		_evo_flash_alpha = 0.85
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "secret_relic_fanfare", 0.04)
	)
	_intro_tween.tween_method(func(r: float):
		_evo_shock_progress = r
		_evo_white_mix = 1.0 - clampf(r / 0.45, 0.0, 1.0)
		_evo_flash_alpha = maxf(0.0, 0.85 * (1.0 - r * 1.45))
		_glow_intensity = lerpf(1.30, 1.0, r)
		_update_flash_overlay()
		if is_instance_valid(_item_canvas):
			var bounce := lerpf(1.78, 1.38, 1.0 - pow(1.0 - r, 3.0))
			_item_canvas.scale = Vector2.ONE * bounce
	, 0.0, 1.0, 0.75)
	_intro_tween.tween_callback(_reveal_textbox)

func _update_flash_overlay() -> void:
	if not is_instance_valid(_flash_rect):
		return
	if _evo_flash_alpha <= 0.005:
		_flash_rect.visible = false
	else:
		_flash_rect.visible = true
		var fc := Color.WHITE.lerp(accent_color.lightened(0.45), 0.25)
		fc.a = _evo_flash_alpha
		_flash_rect.color = fc

func _skip_evolution_to_reveal() -> void:
	if _phase != 0 or not enable_evolution:
		return
	if _intro_tween != null and _intro_tween.is_running():
		_intro_tween.kill()
	_move_progress = 1.0
	_evo_progress = 1.0
	_evo_show_evolved = true
	_evo_white_mix = 0.0
	_evo_shock_progress = 1.0
	_evo_flash_alpha = 0.35
	_glow_intensity = 1.0
	if is_instance_valid(_vignette_mat):
		_vignette_mat.set_shader_parameter("progress", 1.0)
	if is_instance_valid(_item_canvas):
		_item_canvas.position = _target_screen_pos
		_item_canvas.scale = Vector2.ONE * 1.38
	_update_flash_overlay()
	var ftw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	ftw.tween_method(func(a: float):
		_evo_flash_alpha = a
		_update_flash_overlay()
	, 0.35, 0.0, 0.16)
	_reveal_textbox()

func _reveal_textbox() -> void:
	_phase = 1
	_textbox_panel.visible = true
	_textbox_panel.offset_top = -340.0
	_textbox_panel.offset_bottom = 10.0
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_textbox_panel, "modulate:a", 1.0, 0.22)
	tw.parallel().tween_property(_textbox_panel, "offset_top", -378.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_textbox_panel, "offset_bottom", -28.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_next_button.grab_focus()
	_show_current_line()

func _show_current_line() -> void:
	var line_str: String = item_lines[_current_line_idx]
	_body_label.text = line_str
	_body_label.visible_ratio = 0.0
	if _reveal_tween != null and _reveal_tween.is_running():
		_reveal_tween.kill()
	_reveal_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var dur := clampf(float(line_str.length()) / 42.0, 0.25, 1.8)
	_reveal_tween.tween_property(_body_label, "visible_ratio", 1.0, dur)
	if _current_line_idx + 1 < item_lines.size():
		_next_button.text = "TIẾP TỤC (%d/%d) [J / SPACE]" % [_current_line_idx + 1, item_lines.size()]
	else:
		_next_button.text = "ĐÓNG [J / SPACE / E]"

func _process(dt: float) -> void:
	_time += dt
	if is_instance_valid(_item_canvas):
		if _phase >= 1:
			_item_canvas.position = _target_screen_pos + Vector2(0.0, sin(_time * 3.4) * 6.0)
		_item_canvas.queue_redraw()

func advance() -> void:
	if _phase != 1:
		return
	if _reveal_tween != null and _reveal_tween.is_running():
		_reveal_tween.kill()
		_body_label.visible_ratio = 1.0
		return
	if _current_line_idx + 1 < item_lines.size():
		_current_line_idx += 1
		_show_current_line()
	else:
		close()

func _input(event: InputEvent) -> void:
	if _phase == 0 and enable_evolution and _time >= 0.22:
		var skip: bool = (event is InputEventMouseButton and bool(event.pressed)) or event.is_action_pressed("attack") or event.is_action_pressed("jump") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")
		if not skip and event is InputEventKey and event.pressed and not event.echo:
			skip = event.keycode in [KEY_E, KEY_F, KEY_J, KEY_C, KEY_SPACE, KEY_ENTER]
		if skip:
			get_viewport().set_input_as_handled()
			_skip_evolution_to_reveal()
		return
	if _phase != 1:
		return
	if event.is_action_pressed("attack") or event.is_action_pressed("jump") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		advance()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_E, KEY_F, KEY_J, KEY_C, KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			advance()

func close() -> void:
	if _phase == 2:
		return
	_phase = 2
	remove_from_group("gameplay_modal")
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if gm.has_method("isolate_menu_input"):
			gm.isolate_menu_input(player_node)
		gm.upgrade_dialog_open = false
	get_viewport().gui_release_focus()
	get_tree().paused = _previous_pause
	finished.emit()
	queue_free()

func _exit_tree() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if is_instance_valid(gm):
		gm.upgrade_dialog_open = false
	if is_inside_tree():
		get_tree().paused = _previous_pause


class ShowcaseItemCanvas extends Node2D:
	var showcase: ItemPickupShowcase
	var _sprite: Sprite2D
	var _sil_mat: ShaderMaterial

	func setup_sprite() -> void:
		if _sprite != null:
			return
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sil_mat = ShaderMaterial.new()
		_sil_mat.shader = ItemPickupShowcase._get_silhouette_shader()
		_sprite.material = _sil_mat
		_sprite.visible = false
		add_child(_sprite)

	func _draw() -> void:
		if showcase == null:
			return
		var t: float = showcase._time
		var glow: float = showcase._glow_intensity
		var move_p: float = showcase._move_progress
		var evo_p: float = showcase._evo_progress
		var shock_p: float = showcase._evo_shock_progress
		var col: Color = showcase.accent_color
		var pulse: float = 0.82 + 0.18 * sin(t * 5.0)

		# 1. Hào quang & Tia sáng tỏa ra từ tâm món đồ (Radiant Sunburst Rays & Halo)
		var aura_scale: float = (0.4 + 0.6 * glow) * pulse
		draw_circle(Vector2.ZERO, 96.0 * aura_scale, Color(col.r, col.g, col.b, 0.16 * move_p))
		draw_circle(Vector2.ZERO, 62.0 * aura_scale, Color(1.0, 0.95, 0.65, 0.24 * (0.3 + 0.7 * glow)))

		# 1b. Hạt năng lượng xoắn ốc tụ về tâm (Option C)
		if showcase.enable_evolution and move_p > 0.05 and shock_p < 0.2:
			var gather_a := (1.0 - shock_p * 5.0) * clampf(move_p * 1.5, 0.0, 1.0)
			for m in range(12):
				var mp := fmod(t * 1.6 + float(m) / 12.0, 1.0)
				var ang := float(m) * TAU / 12.0 + t * 3.4 - mp * 2.2
				var rad := lerpf(92.0, 10.0, mp) * (1.0 - 0.35 * evo_p)
				var p_pos := Vector2(cos(ang), sin(ang)) * rad
				var m_col := Color.WHITE if m % 3 == 0 else col
				m_col.a = sin(mp * PI) * 0.9 * gather_a
				draw_rect(Rect2(p_pos - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), m_col, true)

		if glow > 0.01:
			var num_rays := 16
			for i in range(num_rays):
				var ang: float = float(i) * TAU / float(num_rays) + t * (0.85 + evo_p * 1.4)
				var r_len: float = (92.0 if i % 2 == 0 else 58.0) * glow * pulse
				var r_col := Color(1.0, 0.95, 0.65, 0.55 * glow) if i % 2 == 0 else Color(col.r, col.g, col.b, 0.45 * glow)
				draw_line(Vector2.ZERO, Vector2(cos(ang), sin(ang)) * r_len, r_col, 3.2 if i % 2 == 0 else 2.0, true)

			draw_arc(Vector2.ZERO, 54.0, t * 1.8, t * 1.8 + PI * 1.4, 32, Color(col.r, col.g, col.b, 0.85 * glow), 2.6, true)
			draw_arc(Vector2.ZERO, 44.0, -t * 2.2, -t * 2.2 + PI * 1.3, 28, Color(1.0, 0.94, 0.52, 0.85 * glow), 2.0, true)

		# 1c. Sóng xung kích & tia sao khi bùng nổ tiến hóa
		if showcase.enable_evolution and shock_p > 0.005 and shock_p < 1.0:
			var sf := 1.0 - shock_p
			var ring_r := lerpf(16.0, 138.0, 1.0 - pow(sf, 2.0))
			draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, sf * 0.9), lerpf(6.0, 1.5, shock_p), true)
			draw_arc(Vector2.ZERO, ring_r * 0.78, 0.0, TAU, 36, Color(col.r, col.g, col.b, sf * 0.8), 2.5, true)
			for sp in range(14):
				var sa := float(sp) * TAU / 14.0
				var sd := Vector2(cos(sa), sin(sa))
				var s_dist := lerpf(18.0, 125.0 + float(sp % 3) * 18.0, shock_p)
				var s_col := Color.WHITE if sp % 2 == 0 else col
				s_col.a = sf
				draw_rect(Rect2(sd * s_dist - Vector2(2.5, 2.5), Vector2(5.0, 5.0)), s_col, true)

		# 2. Vẽ biểu tượng món đồ (hỗ trợ morphing giữa item_texture -> evolved_texture)
		var active_tex: Texture2D = showcase.item_texture
		if showcase.enable_evolution and showcase._evo_show_evolved and showcase.evolved_texture != null:
			active_tex = showcase.evolved_texture
		if active_tex != null:
			if _sprite != null:
				_sprite.visible = true
				_sprite.texture = active_tex
				var tex_sz := active_tex.get_size()
				var max_dim := maxf(tex_sz.x, tex_sz.y)
				var target_dim := 74.0 if showcase.enable_evolution else 64.0
				var scl := target_dim / maxf(1.0, max_dim)
				_sprite.scale = Vector2(scl, scl)
				if _sil_mat != null:
					_sil_mat.set_shader_parameter("white_mix", showcase._evo_white_mix)
					_sil_mat.set_shader_parameter("tint_color", Color.WHITE.lerp(col.lightened(0.55), 0.22))
			else:
				var tex_sz := active_tex.get_size()
				var max_dim := maxf(tex_sz.x, tex_sz.y)
				var draw_sz := tex_sz * (64.0 / maxf(1.0, max_dim))
				draw_texture_rect(active_tex, Rect2(-draw_sz * 0.5, draw_sz), false)
			return
		elif _sprite != null:
			_sprite.visible = false

		match showcase.item_type:
			"crowbar":
				var grid: Array[String] = [
					".......................000000...",
					"......................01111110..",
					".....................0123331110.",
					"....................0123...3110.",
					"...................0123....32110",
					"..................41123.....0210",
					"..................4123......3110",
					".................4563.......3210",
					".................4557......32120",
					".................457.......32313",
					"................4567.......33.30",
					"................457........33.03",
					"...............4567.........3.0.",
					"...............467..........3.0.",
					"..............4567..............",
					"..............467...............",
					".............4567...............",
					".............467................",
					"............4567................",
					"...........4567.................",
					"...........457..................",
					"..........4567..................",
					".........4567...................",
					"........4557....................",
					"........4567....................",
					".......4567.....................",
					"......4567......................",
					".....05657......................",
					"...302157.......................",
					"30302227........................",
					"..02233.........................",
					"33333...........................",
				]
				var p := 2.4
				var origin := -Vector2(16.0 * p, 16.0 * p)
				for ry in range(grid.size()):
					var row_str: String = grid[ry]
					for rx in range(row_str.length()):
						var ch: String = row_str[rx]
						if ch == ".":
							continue
						var c_px: Color
						match ch:
							"0": c_px = Color("#404040")
							"1": c_px = Color("#808080")
							"2": c_px = Color("#606060")
							"3": c_px = Color("#202020")
							"4": c_px = Color("#a00000")
							"5": c_px = Color("#e02020")
							"6": c_px = Color("#c00000")
							"7": c_px = Color("#800000")
							_: continue
						draw_rect(Rect2(origin.x + float(rx) * p, origin.y + float(ry) * p, p, p), c_px, true)
			"antenna":
				var p := 3.6
				var wm: float = showcase._evo_white_mix
				var draw_px := func(gx: float, gy: float, gw: float, gh: float, c: Color) -> void:
					draw_rect(Rect2(gx * p, gy * p, gw * p, gh * p), c.lerp(Color.WHITE, wm), true)
				var c_outline := Color("#4a2c00")
				var c_gold_dark := Color("#d48b08")
				var c_gold_main := Color("#ffcc14")
				var c_gold_light := Color("#fff394")
				var c_screen_bg := Color("#0a1526")
				draw_px.call(-4.5, -11.5, 9.0, 23.0, c_outline)
				draw_px.call(-5.5, -10.5, 11.0, 21.0, c_outline)
				draw_px.call(-6.5, -9.5, 13.0, 19.0, c_outline)
				draw_px.call(-4.5, -10.5, 9.0, 21.0, c_gold_main)
				draw_px.call(-5.5, -9.5, 11.0, 19.0, c_gold_main)
				draw_px.call(-4.5, -10.5, 8.0, 1.0, c_gold_light)
				draw_px.call(-5.5, -9.5, 1.0, 17.0, c_gold_light)
				draw_px.call(4.5, -9.5, 1.0, 19.0, c_gold_dark)
				draw_px.call(-4.5, 9.5, 9.0, 1.0, c_gold_dark)
				draw_px.call(-2.0, -9.5, 4.0, 1.0, c_outline)
				draw_px.call(3.0, -9.5, 1.0, 1.0, Color("#28e8ff"))
				draw_px.call(-4.5, -7.5, 9.0, 14.0, c_screen_bg)
				draw_px.call(-3.5, -6.5, 7.0, 3.0, Color("#18b8ff"))
				draw_px.call(-3.5, -3.5, 7.0, 3.0, Color("#30f098"))
				draw_px.call(-3.5, -0.5, 7.0, 3.0, Color("#ffcf24"))
				draw_px.call(-3.5, 2.5, 7.0, 3.0, Color("#ff4668"))
				draw_px.call(-1.5, -2.5, 3.0, 1.0, Color.WHITE)
				draw_px.call(-1.5, -1.5, 1.0, 1.0, Color.WHITE)
				draw_px.call(-1.5, -0.5, 3.0, 1.0, Color.WHITE)
				draw_px.call(0.5, 0.5, 1.0, 1.0, Color.WHITE)
				draw_px.call(-1.5, 1.5, 3.0, 1.0, Color.WHITE)
				draw_px.call(-3.5, -6.5, 2.0, 1.0, Color(1, 1, 1, 0.75))
				draw_px.call(-3.5, -5.5, 1.0, 2.0, Color(1, 1, 1, 0.75))
				draw_px.call(-1.5, 7.2, 3.0, 2.0, c_outline)
				draw_px.call(-1.0, 7.5, 2.0, 1.4, c_gold_light)
				draw_px.call(-3.5, 7.7, 1.0, 1.0, Color.WHITE)
				draw_px.call(2.5, 7.7, 1.0, 1.0, Color.WHITE)
			"experimental_gloves":
				for side in [-1.0, 1.0]:
					var s := float(side)
					var gx := s * 16.0
					draw_rect(Rect2(gx - 11.0, -15.0, 22.0, 30.0), Color(0.12, 0.26, 0.34, 0.98), true)
					draw_rect(Rect2(gx - 11.0, -15.0, 22.0, 30.0), col, false, 2.5)
					draw_rect(Rect2(gx - 8.0, -10.0, 16.0, 8.0), Color(0.38, 1.0, 0.78, 0.96), true)
					draw_circle(Vector2(gx, 5.0), 4.5, Color(1.0, 0.92, 0.35, 0.98))
			"memory_crystal":
				var left_f := PackedVector2Array([Vector2(0, -36), Vector2(0, 34), Vector2(-18, 16), Vector2(-22, -12)])
				var right_f := PackedVector2Array([Vector2(0, -36), Vector2(22, -12), Vector2(18, 16), Vector2(0, 34)])
				var core_f := PackedVector2Array([Vector2(0, -20), Vector2(10, -3), Vector2(0, 18), Vector2(-10, -3)])
				draw_colored_polygon(left_f, Color(0.48, 0.16, 0.82, 0.98))
				draw_colored_polygon(right_f, Color(0.78, 0.32, 1.0, 0.98))
				draw_colored_polygon(core_f, Color(0.55, 0.96, 1.0, 0.96))
				draw_circle(Vector2(0, -2), 5.0, Color.WHITE)
			"gold_chest":
				draw_rect(Rect2(-24.0, -16.0, 48.0, 32.0), Color(0.16, 0.22, 0.34, 0.98), true)
				draw_rect(Rect2(-24.0, -16.0, 48.0, 32.0), Color(1.0, 0.85, 0.25, 1.0), false, 2.8)
				draw_circle(Vector2.ZERO, 9.0, Color(1.0, 0.90, 0.32, 1.0))
				draw_circle(Vector2.ZERO, 4.5, Color.WHITE)
			_:
				# Default: Research Data Shard / Microchip
				var outer_pts := PackedVector2Array([
					Vector2(0.0, -28.0), Vector2(20.0, 0.0), Vector2(0.0, 28.0), Vector2(-20.0, 0.0)
				])
				var inner_pts := PackedVector2Array([
					Vector2(0.0, -16.0), Vector2(11.0, 0.0), Vector2(0.0, 16.0), Vector2(-11.0, 0.0)
				])
				draw_colored_polygon(outer_pts, Color(0.12, 0.65, 0.95, 0.92))
				draw_polyline(outer_pts + PackedVector2Array([outer_pts[0]]), Color(0.45, 1.0, 1.0, 1.0), 2.5)
				draw_colored_polygon(inner_pts, Color(1.0, 0.88, 0.25, 0.98))
				draw_circle(Vector2.ZERO, 4.5, Color.WHITE)

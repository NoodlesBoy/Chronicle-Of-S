extends Control

const MAIN_GAME_SCENE := "res://scenes/main/main.tscn"
const KEYART_TEX: Texture2D = preload("res://assets/ui/main_menu_keyart_pixel.png")
const LOGO_TEX: Texture2D = preload("res://assets/ui/chronicles_of_s_logo.png")

var _start_btn: Button
var _fx_layer: Control
var _fade_overlay: ColorRect
var _starting := false
var _ring_active := false
var _ring_progress := 0.0
var _ring_center := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if is_instance_valid(_start_btn):
		_start_btn.grab_focus()
		call_deferred("_update_btn_pivot")

func _build_ui() -> void:
	# 1. Fullscreen crisp pixel-art key art background
	var bg := TextureRect.new()
	bg.texture = KEYART_TEX
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# 2. Subtle top & bottom gradient scrim so Title and Start button have crisp readability
	var scrim := Control.new()
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.draw.connect(func() -> void:
		var sz := scrim.size
		for i in range(18):
			var t := float(i) / 18.0
			var h := sz.y * 0.28 / 18.0
			scrim.draw_rect(Rect2(0.0, t * sz.y * 0.28, sz.x, h + 1.0), Color(0.02, 0.04, 0.09, (1.0 - t) * 0.62), true)
		for i in range(14):
			var t := float(i) / 14.0
			var h := sz.y * 0.22 / 14.0
			scrim.draw_rect(Rect2(0.0, sz.y - (1.0 - t) * sz.y * 0.22, sz.x, h + 1.0), Color(0.02, 0.04, 0.09, t * 0.50), true)
	)
	add_child(scrim)

	# 3. Mega Man X-style Chronicles Of S title logo centered near the top
	var logo := TextureRect.new()
	logo.name = "GameTitleLogo"
	logo.texture = LOGO_TEX
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -280.0
	logo.offset_right = 280.0
	logo.offset_top = 14.0
	logo.offset_bottom = 228.0
	logo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)

	# 4. Prominent Start button centered in the lower zone with juicy press effect
	_start_btn = Button.new()
	_start_btn.name = "StartButton"
	_start_btn.text = "BẮT ĐẦU"
	_start_btn.custom_minimum_size = Vector2(280, 68)
	_start_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_start_btn.offset_left = -140.0
	_start_btn.offset_right = 140.0
	_start_btn.offset_top = -126.0
	_start_btn.offset_bottom = -58.0
	_start_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_start_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_start_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_start_btn.add_theme_font_size_override("font_size", 28)
	_start_btn.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0))
	_start_btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	_start_btn.add_theme_color_override("font_focus_color", Color(1.0, 1.0, 1.0, 1.0))
	_start_btn.add_theme_color_override("font_pressed_color", Color(0.75, 0.98, 1.0, 1.0))
	_start_btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.06, 0.16, 0.30, 0.90), Color(0.32, 0.84, 1.0, 0.95), 2, 12))
	_start_btn.add_theme_stylebox_override("hover", _make_btn_style(Color(0.12, 0.34, 0.58, 0.96), Color(0.68, 0.96, 1.0, 1.0), 3, 18))
	_start_btn.add_theme_stylebox_override("focus", _make_btn_style(Color(0.10, 0.28, 0.50, 0.95), Color(0.55, 0.94, 1.0, 1.0), 3, 16))
	_start_btn.add_theme_stylebox_override("pressed", _make_btn_style(Color(0.22, 0.62, 0.88, 1.0), Color(1.0, 1.0, 1.0, 1.0), 3, 24))
	_start_btn.mouse_entered.connect(_on_btn_hover_in)
	_start_btn.mouse_exited.connect(_on_btn_hover_out)
	_start_btn.button_down.connect(_on_btn_down)
	_start_btn.pressed.connect(_on_start_pressed)
	add_child(_start_btn)

	# 5. Shockwave FX overlay for Start button press
	_fx_layer = Control.new()
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.draw.connect(_draw_fx)
	add_child(_fx_layer)

	# 6. Fade-to-black overlay for smooth scene transition
	_fade_overlay = ColorRect.new()
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_overlay.color = Color(0.015, 0.03, 0.06, 0.0)
	_fade_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade_overlay)

func _update_btn_pivot() -> void:
	if is_instance_valid(_start_btn):
		_start_btn.pivot_offset = _start_btn.size * 0.5

func _make_btn_style(bg: Color, border: Color, bw: int, shadow_sz: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_right = 10
	sb.corner_radius_bottom_left = 10
	sb.shadow_color = Color(0.22, 0.82, 1.0, 0.36)
	sb.shadow_size = shadow_sz
	return sb

func _on_btn_hover_in() -> void:
	if _starting or not is_instance_valid(_start_btn):
		return
	_update_btn_pivot()
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_start_btn, "scale", Vector2(1.06, 1.06), 0.14)

func _on_btn_hover_out() -> void:
	if _starting or not is_instance_valid(_start_btn):
		return
	_update_btn_pivot()
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_start_btn, "scale", Vector2.ONE, 0.14)

func _on_btn_down() -> void:
	if _starting or not is_instance_valid(_start_btn):
		return
	_update_btn_pivot()
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_start_btn, "scale", Vector2(0.92, 0.90), 0.07)

func _on_start_pressed() -> void:
	if _starting:
		return
	_starting = true
	_update_btn_pivot()
	_ring_center = _start_btn.global_position + _start_btn.size * 0.5
	_ring_active = true
	_ring_progress = 0.0

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", "terminal_activate", 0.04)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_start_btn, "scale", Vector2(1.12, 1.12), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_start_btn, "modulate", Color(1.5, 1.8, 2.0, 1.0), 0.12)
	tw.tween_method(func(t: float) -> void:
		_ring_progress = t
		if is_instance_valid(_fx_layer):
			_fx_layer.queue_redraw()
	, 0.0, 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_fade_overlay, "color:a", 1.0, 0.34).set_delay(0.10)
	await tw.finished
	get_tree().change_scene_to_file(MAIN_GAME_SCENE)

func _draw_fx() -> void:
	if not _ring_active:
		return
	var alpha := maxf(0.0, 1.0 - _ring_progress)
	var radius := lerpf(36.0, 220.0, _ring_progress)
	_fx_layer.draw_arc(_ring_center, radius, 0.0, TAU, 48, Color(0.45, 0.94, 1.0, alpha * 0.90), lerpf(6.0, 1.5, _ring_progress), true)
	_fx_layer.draw_arc(_ring_center, radius * 0.72, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, alpha * 0.65), lerpf(3.0, 1.0, _ring_progress), true)

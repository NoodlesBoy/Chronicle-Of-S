@tool
extends Area2D
class_name CoastalStationBase

## Shared interactive KCC/KCD station booth, hologram screen, NPC sprite, quiz & dialogue helper.
const QUIZ_SCENE = preload("res://scenes/progression/upgrades/quiz_panel.tscn")
const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const SHOWCASE_SCRIPT = preload("res://scenes/levels/danang_coastal/mechanics/item_pickup_showcase.gd")
const TEX_KIEN_SPRITE: Texture2D = preload("res://assets/characters/npc_kien/kien_cun_con.png")
const TEX_KIEN_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")

var _player_near: Node2D = null
var _busy := false
var _npc_visible := false
var _quiz_passed := false
var _npc_sprite: Sprite2D = null
var _time := 0.0
var _redraw_accum := 0.0

@onready var prompt_label: Label = $PromptLabel

func _setup_station_sprite(sprite_name: String, initially_visible: bool) -> void:
	_npc_sprite = Sprite2D.new()
	_npc_sprite.name = sprite_name
	_npc_sprite.texture = TEX_KIEN_SPRITE
	_npc_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_npc_sprite.position = Vector2(42.0, -60.2)
	_npc_sprite.scale = Vector2(0.12992, 0.12992)
	_npc_visible = initially_visible
	_npc_sprite.visible = Engine.is_editor_hint() or _npc_visible
	add_child(_npc_sprite)
	if prompt_label:
		prompt_label.visible = false
	if Engine.is_editor_hint():
		set_process(false)
		queue_redraw()
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_process(false)
	queue_redraw()

func _set_npc_shown(shown: bool) -> void:
	_npc_visible = shown
	if is_instance_valid(_npc_sprite):
		_npc_sprite.visible = shown
		if shown:
			_npc_sprite.modulate = Color.WHITE
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	_redraw_accum += delta
	if _redraw_accum >= 0.08:
		_redraw_accum = 0.0
		queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_near = body
		set_process(true)
		_update_prompt()
		_on_player_entered_station()

func _on_body_exited(body: Node2D) -> void:
	if body == _player_near:
		_player_near = null
		set_process(false)
		if prompt_label:
			prompt_label.visible = false

func _on_player_entered_station() -> void:
	pass

func _update_prompt() -> void:
	pass

func _try_open_service() -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _busy or not is_instance_valid(_player_near):
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("attack"):
		_try_open_service()

func _open_dialogue(speaker: String, lines: PackedStringArray, final_btn: String, on_closed: Callable = Callable()) -> void:
	if not is_inside_tree():
		return
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = final_btn
	get_tree().root.add_child(box)
	box.open_dialogue(speaker, lines, TEX_KIEN_PORTRAIT, _player_near)
	if on_closed.is_valid():
		box.closed.connect(on_closed)

func _open_station_quiz(
	gm: Node, skill_id: String, title_txt: String, q_text: String, ans: PackedStringArray,
	correct_idx: int, success_msg: String, done_meta: String,
	on_closed_cb: Callable, custom_title: String = "", custom_sub: String = ""
) -> void:
	_busy = true
	gm.upgrade_dialog_open = true
	var q := UpgradeQuestion.new()
	q.skill = skill_id
	q.skill_title = title_txt
	q.question = q_text
	q.answers = ans
	q.correct_answer = clampi(correct_idx, 1, maxi(1, ans.size()))
	q.success_message = success_msg
	var panel := QUIZ_SCENE.instantiate()
	get_tree().root.add_child(panel)
	_quiz_passed = false
	var on_correct := func():
		_quiz_passed = true
		gm.set_meta(done_meta, true)
		_set_npc_shown(true)
		var tw_close := panel.create_tween()
		tw_close.tween_interval(0.35)
		tw_close.tween_callback(func():
			if is_instance_valid(panel):
				panel.close()
		)
	if custom_title.is_empty():
		panel.open_checkpoint(q, _player_near, on_correct)
	else:
		panel.open_checkpoint(q, _player_near, on_correct, custom_title, custom_sub)
	panel.closed.connect(func():
		_busy = false
		gm.upgrade_dialog_open = false
		_update_prompt()
		if on_closed_cb.is_valid():
			on_closed_cb.call()
	)

func _draw_station_shell(is_done: bool, sign_text: String, sign_w: float, sign_font_size: int, done_draw_cb: Callable) -> void:
	draw_rect(Rect2(-64, -92, 128, 92), Color(0.12, 0.16, 0.23, 0.98), true)
	draw_rect(Rect2(-68, -98, 136, 10), Color(0.24, 0.30, 0.39), true)
	draw_rect(Rect2(-64, -92, 128, 92), Color(0.35, 0.85, 1.0, 0.85), false, 2.2)
	draw_rect(Rect2(-64, 0, 128, 6), Color(0.18, 0.24, 0.32, 0.98), true)
	draw_rect(Rect2(-64, 0, 128, 6), Color(0.35, 0.75, 0.95, 0.85), false, 1.5)
	var font := ThemeDB.fallback_font
	var pulse := 0.70 + 0.30 * sin(_time * 4.2)
	var screen_rect := Rect2(-56, -82, 54, 54)
	draw_rect(screen_rect, Color(0.03, 0.08, 0.16, 0.98), true)
	draw_rect(screen_rect, Color(0.20, 0.90, 1.0, 0.85 * pulse), false, 2.2)
	var corner_c := Color(1.0, 0.88, 0.35, 0.95)
	draw_line(Vector2(-56, -82), Vector2(-44, -82), corner_c, 2.6)
	draw_line(Vector2(-56, -82), Vector2(-56, -70), corner_c, 2.6)
	draw_line(Vector2(-2, -82), Vector2(-14, -82), corner_c, 2.6)
	draw_line(Vector2(-2, -82), Vector2(-2, -70), corner_c, 2.6)
	draw_rect(Rect2(-56, -96, 54, 12), Color(0.06, 0.14, 0.24, 0.95), true)
	draw_rect(Rect2(-56, -96, 54, 12), Color(1.0, 0.85, 0.25, 0.90 * pulse), false, 1.4)
	if font:
		draw_string(font, Vector2(-55, -87), Loc.t("TRẢ LỜI CÂU HỎI"), HORIZONTAL_ALIGNMENT_CENTER, 52, 6, Color(1.0, 0.92, 0.35, 0.95))
	var scan_y: float = lerpf(-80.0, -30.0, fmod(_time * 0.75, 1.0))
	draw_line(Vector2(-54, scan_y), Vector2(-4, scan_y), Color(0.35, 0.95, 1.0, 0.45), 1.5)
	if not is_done:
		draw_circle(Vector2(-29, -55), 15.0, Color(0.18, 0.85, 1.0, 0.20 * pulse))
		if font:
			draw_string(font, Vector2(-36, -44), "?", HORIZONTAL_ALIGNMENT_CENTER, 14, 20, Color(1.0, 0.88, 0.25, 0.98 * pulse))
		var arr_y := -105.0 + sin(_time * 4.5) * 3.5
		draw_colored_polygon([Vector2(-29, arr_y + 7.0), Vector2(-35, arr_y), Vector2(-23, arr_y)], Color(1.0, 0.85, 0.25, 0.95 * pulse))
		draw_rect(Rect2(-48, 1, 38, 4), Color(1.0, 0.85, 0.25, 0.85 * pulse), true)
		draw_rect(Rect2(-48, 1, 38, 4), Color(0.20, 0.88, 1.0, 0.95), false, 1.2)
	elif done_draw_cb.is_valid():
		done_draw_cb.call(font, pulse)
	draw_rect(Rect2(6, -62, 46, 62), Color(0.07, 0.10, 0.14), true)
	draw_rect(Rect2(6, -62, 46, 62), Color(0.26, 0.36, 0.48), false, 1.5)
	var sx := -sign_w * 0.5
	draw_rect(Rect2(sx, -118, sign_w, 22), Color(0.05, 0.11, 0.20), true)
	draw_rect(Rect2(sx, -118, sign_w, 22), Color(0.35, 0.9, 1.0), false, 2.0)
	if font:
		draw_string(font, Vector2(sx + 4.0, -102), Loc.t(sign_text), HORIZONTAL_ALIGNMENT_CENTER, sign_w - 8.0, sign_font_size, Color(0.45, 0.96, 1.0))
	if _npc_visible or Engine.is_editor_hint():
		draw_circle(Vector2(42.0, -34.0), 28.0, Color(0.22, 0.92, 0.85, 0.16))
		if font:
			draw_string(font, Vector2(-12.0, -124.0), Loc.t("Kiên Cún Con"), HORIZONTAL_ALIGNMENT_CENTER, 108, 12, Color(0.42, 0.98, 0.92))

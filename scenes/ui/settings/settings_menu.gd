extends CanvasLayer

var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref
@onready var settings_button: TextureButton = $SettingsUI/SettingsButton
@onready var panel: PanelContainer = $SettingsUI/SettingsPanel
@onready var audio_toggle: Button = $SettingsUI/SettingsPanel/MarginContainer/VBoxContainer/AudioToggle
@onready var touch_toggle: Button = $SettingsUI/SettingsPanel/MarginContainer/VBoxContainer/TouchToggle
@onready var hud_toggle: Button = $SettingsUI/SettingsPanel/MarginContainer/VBoxContainer/HUDToggle
@onready var unlock_all_button: Button = $SettingsUI/SettingsPanel/MarginContainer/VBoxContainer/UnlockAllSkillsButton
@onready var retry_button: Button = $SettingsUI/SettingsPanel/MarginContainer/VBoxContainer/RetryButton
@onready var close_button: Button = $SettingsUI/SettingsPanel/MarginContainer/VBoxContainer/CloseButton
var previous_pause := false
var selected_index := 0
var buttons: Array[Button] = []

func _ready() -> void:
	set_process(false)
	settings_button.pressed.connect(toggle_settings)
	audio_toggle.pressed.connect(func(): progression.set_audio_enabled(not progression.audio_enabled))
	touch_toggle.pressed.connect(func(): progression.set_touch_controls_enabled(not progression.touch_controls_enabled))
	hud_toggle.pressed.connect(func(): progression.set_hud_text_enabled(not progression.hud_text_enabled))
	unlock_all_button.pressed.connect(toggle_god_mode)
	retry_button.pressed.connect(retry_level)
	close_button.pressed.connect(close_settings)
	progression.settings_changed.connect(update_labels)
	progression.skills_changed.connect(update_labels)
	buttons = [audio_toggle, touch_toggle, hud_toggle, unlock_all_button, retry_button, close_button]
	for i in range(buttons.size()):
		buttons[i].focus_entered.connect(func(): selected_index = i)
	progression.set_audio_enabled(progression.audio_enabled)
	update_labels()

func _process(_dt: float) -> void:
	settings_button.disabled = progression.upgrade_dialog_open and not panel.visible

func toggle_god_mode() -> void:
	progression.set_god_mode_enabled(not progression.god_mode_enabled)
	update_labels()

func toggle_settings() -> void:
	if panel.visible:
		close_settings()
		return
	if get_tree().paused or progression.upgrade_dialog_open: return
	previous_pause = get_tree().paused
	var player := get_tree().get_first_node_in_group("player")
	progression.isolate_menu_input(player)
	panel.show()
	settings_button.disabled = false
	add_to_group("gameplay_modal")
	get_tree().paused = true
	selected_index = 0
	audio_toggle.grab_focus()

func close_settings() -> void:
	if not panel.visible: return
	panel.hide()
	settings_button.disabled = progression.upgrade_dialog_open
	remove_from_group("gameplay_modal")
	progression.isolate_menu_input(get_tree().get_first_node_in_group("player"))
	get_viewport().gui_release_focus()
	get_tree().paused = previous_pause

func update_labels() -> void:
	Loc.translate_tree(panel)
	unlock_all_button.tooltip_text = Loc.t("God Mode: vô hạn máu, đủ kỹ năng và bám/nhảy tường; tốc độ di chuyển giữ nguyên.")
	settings_button.disabled = progression.upgrade_dialog_open and not panel.visible
	hud_toggle.text = Loc.t("Thông tin màn hình (F4): ") + Loc.t("BẬT" if progression.hud_text_enabled else "TẮT")
	audio_toggle.text = Loc.t("Âm thanh: BẬT" if progression.audio_enabled else "Âm thanh: TẮT")
	touch_toggle.text = Loc.t("Điều khiển cảm ứng (F3): BẬT" if progression.touch_controls_enabled else "Điều khiển cảm ứng (F3): TẮT")
	if is_instance_valid(unlock_all_button):
		unlock_all_button.text = Loc.t("God Mode: BẬT" if progression.god_mode_enabled else "God Mode: TẮT")

func navigate_touch(direction: Vector2) -> void:
	var step := int(signf(direction.y)) if absf(direction.y) >= absf(direction.x) else int(signf(direction.x))
	selected_index = wrapi(selected_index + step, 0, buttons.size())
	buttons[selected_index].grab_focus()

func retry_level() -> void:
	close_settings()
	progression.reset_level_progress()
	# Reload the same entry point, rebuilding map, targets and checkpoints too.
	var game := get_parent()
	if not game.scene_file_path.is_empty():
		get_tree().call_deferred("change_scene_to_file", game.scene_file_path)
	else:
		get_tree().call_deferred("reload_current_scene")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_hud_text"):
		progression.set_hud_text_enabled(not progression.hud_text_enabled)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if panel.visible or (not get_tree().paused and not progression.upgrade_dialog_open):
			toggle_settings()
			get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if panel != null and panel.visible:
		get_tree().paused = previous_pause

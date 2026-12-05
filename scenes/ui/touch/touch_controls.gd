@tool
extends Control

@export var show_controls := true
var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref
var joystick_finger := -1
var joystick_value := Vector2.ZERO
var camera_look_finger := -1
var camera_look_value := Vector2.ZERO
var camera_rig: Node
var fingers: Dictionary = {}
var axis_actions: Dictionary = {}
var menu_finger := -1
var menu_direction := Vector2.ZERO
var menu_repeat := 0.0
var _cached_stick_center := Vector2.ZERO
var _cached_camera_center := Vector2.ZERO
var _cached_button_centers: Dictionary = {}
var _centers_dirty := true
@onready var movement_analog: Control = $MoveAnalog
@onready var camera_analog: Control = $CameraAnalog
@onready var attack_button: Control = $ActionButtons/ShootButton
@onready var jump_button: Control = $ActionButtons/JumpButton
@onready var dash_button: Control = $ActionButtons/DashButton

func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		return
	add_to_group("touch_controls_input")
	get_viewport().size_changed.connect(update_layout)
	progression.skills_changed.connect(update_locks)
	progression.energy_changed.connect(func(_current: int, _maximum: int) -> void: update_locks())
	update_layout()
	update_locks()
	visible = show_controls and progression.touch_controls_enabled
	set_process(visible)
	call_deferred("setup_camera_rig")

func update_layout() -> void:
	release_all()
	var viewport_size := get_viewport_rect().size
	var factor := maxf(0.1, minf(viewport_size.x / 640.0, viewport_size.y / 360.0))
	scale = Vector2.ONE * factor
	size = viewport_size / factor
	position = Vector2.ZERO
	_centers_dirty = true

func _ensure_centers() -> void:
	if not _centers_dirty:
		return
	_cached_stick_center = center_of(movement_analog)
	_cached_camera_center = center_of(camera_analog)
	_cached_button_centers = {
		"jump": center_of(jump_button),
		"attack": center_of(attack_button),
		"dash": center_of(dash_button),
		"f_skill": center_of($ActionButtons/F),
		"neo_skill": center_of($ActionButtons/Neo)
	}
	_centers_dirty = false

func update_locks() -> void:
	dash_button.set_locked(not progression.has_skill("dash"))
	$ActionButtons/F.set_locked(not progression.is_f_ready())
	$ActionButtons/Neo.set_locked(true)

func set_controls_enabled(enabled: bool) -> void:
	if not enabled: release_all()
	visible = enabled and show_controls
	set_process(visible and not Engine.is_editor_hint())

func center_of(control: Control) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * (control.get_global_transform_with_canvas() * (control.size * 0.5))

func stick_center() -> Vector2:
	_ensure_centers()
	return _cached_stick_center

func camera_stick_center() -> Vector2:
	_ensure_centers()
	return _cached_camera_center

func button_centers() -> Dictionary:
	_ensure_centers()
	return _cached_button_centers

func button_node(action: String) -> Control:
	match action:
		"jump": return jump_button
		"attack": return attack_button
		"dash": return dash_button
		"f_skill": return $ActionButtons/F
		"neo_skill": return $ActionButtons/Neo
	return attack_button

func hit_button(action: String, point: Vector2) -> bool:
	_ensure_centers()
	var button := button_node(action)
	var c: Vector2 = _cached_button_centers.get(action, center_of(button))
	var radius := minf(button.size.x, button.size.y) * 0.5
	return button.visible and point.distance_squared_to(c) <= radius * radius

func _process(dt: float) -> void:
	if Engine.is_editor_hint(): return
	if not visible:
		release_all()
		set_process(false)
		return
	if get_tree().paused:
		release_all()
		if menu_finger != -1 and menu_direction != Vector2.ZERO:
			menu_repeat -= dt
			if menu_repeat <= 0.0:
				navigate_menu()
				menu_repeat = 0.22
	elif menu_finger != -1:
		reset_menu_stick()

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not visible: return
	var point := Vector2.ZERO
	var index := -1
	var pressed := false
	var drag := false
	if event is InputEventScreenTouch:
		point = event.position
		index = event.index
		pressed = event.pressed and not event.canceled
	elif event is InputEventScreenDrag:
		point = event.position
		index = event.index
		drag = true
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		point = event.position
		index = -2
		pressed = event.pressed
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		point = event.position
		index = -2
		drag = true
	else: return
	point = get_global_transform_with_canvas().affine_inverse() * point
	if get_tree().paused:
		if drag and index == menu_finger:
			update_menu_stick(point)
			get_viewport().set_input_as_handled()
		elif not drag:
			menu_touch(index, point, pressed)
		return
	var captured := false
	if drag:
		captured = index == joystick_finger or index == camera_look_finger or fingers.has(index)
		drag_finger(index, point)
	elif pressed:
		captured = press_finger(index, point)
	else:
		captured = index == joystick_finger or index == camera_look_finger or fingers.has(index)
		release_finger(index)
	if captured:
		get_viewport().set_input_as_handled()

func press_finger(index: int, point: Vector2) -> bool:
	if joystick_finger == -1 and point.distance_squared_to(stick_center()) <= 3600.0:
		joystick_finger = index
		drag_finger(index, point)
		return true
	if camera_look_finger == -1 and point.distance_squared_to(camera_stick_center()) <= 841.0:
		camera_look_finger = index
		drag_finger(index, point)
		return true
	for action in button_centers():
		if not hit_button(action, point): continue
		if action == "f_skill":
			if progression.is_f_ready():
				var p := get_tree().get_first_node_in_group("player")
				progression.activate_f_heal(p)
			else:
				progression.notice.emit("Mana chưa đầy (5/5) để kích hoạt F hồi máu.")
			return true
		if action == "neo_skill":
			progression.notice.emit("Neo chưa tích hợp trong bản test này.")
			return true
		if action == "dash" and not progression.has_skill("dash"):
			return true
		fingers[index] = action
		Input.action_press(action)
		button_node(action).set_pressed_visual(true)
		if action == "attack":
			var event := InputEventAction.new()
			event.action = "attack"
			event.pressed = true
			Input.parse_input_event(event)
		return true
	return false

func _apply_axis_action(action: StringName, strength: float) -> void:
	if strength > 0.22:
		var pressed_strength := 1.0 if (action == &"left" or action == &"right") else strength
		Input.action_press(action, pressed_strength)
		axis_actions[action] = true
	elif axis_actions.has(action):
		Input.action_release(action)
		axis_actions.erase(action)

func drag_finger(index: int, point: Vector2) -> void:
	if index == camera_look_finger:
		camera_look_value = ((point - camera_stick_center()) / 23.0).limit_length(1.0)
		camera_analog.set_value(camera_look_value)
		update_camera_look()
		return
	if index != joystick_finger: return
	joystick_value = ((point - stick_center()) / 44.0).limit_length(1.0)
	movement_analog.set_value(joystick_value)
	_apply_axis_action(&"left", maxf(-joystick_value.x, 0.0))
	_apply_axis_action(&"right", maxf(joystick_value.x, 0.0))
	_apply_axis_action(&"look_up", maxf(-joystick_value.y, 0.0))
	_apply_axis_action(&"look_down", maxf(joystick_value.y, 0.0))

func release_finger(index: int) -> void:
	if index == joystick_finger:
		joystick_finger = -1
		joystick_value = Vector2.ZERO
		if is_instance_valid(movement_analog): movement_analog.set_value(Vector2.ZERO)
		for action in axis_actions: Input.action_release(action)
		axis_actions.clear()
	if index == camera_look_finger:
		camera_look_finger = -1
		camera_look_value = Vector2.ZERO
		if is_instance_valid(camera_analog): camera_analog.set_value(Vector2.ZERO)
		update_camera_look()
	if fingers.has(index):
		var action: String = fingers[index]
		fingers.erase(index)
		if not fingers.values().has(action):
			Input.action_release(action)
			button_node(action).set_pressed_visual(false)

func release_all() -> void:
	if fingers.is_empty() and joystick_finger == -1 and camera_look_finger == -1 and axis_actions.is_empty(): return
	for index in fingers.keys(): release_finger(index)
	if joystick_finger != -1: release_finger(joystick_finger)
	if camera_look_finger != -1: release_finger(camera_look_finger)

func setup_camera_rig() -> void:
	_centers_dirty = true
	camera_rig = get_tree().get_first_node_in_group("camera_rig")
	update_camera_look()

func update_camera_look() -> void:
	if is_instance_valid(camera_rig):
		camera_rig.set_touch_look(camera_look_value)

func menu_touch(index: int, point: Vector2, pressed: bool) -> void:
	if not pressed:
		if index == menu_finger:
			reset_menu_stick()
			get_viewport().set_input_as_handled()
		return
	if point.distance_squared_to(stick_center()) <= 3600.0:
		menu_finger = index
		menu_repeat = 0.35
		update_menu_stick(point)
		get_viewport().set_input_as_handled()
	elif hit_button("attack", point):
		var focused := get_viewport().gui_get_focus_owner()
		if focused is BaseButton and not focused.disabled:
			focused.pressed.emit()
		get_viewport().set_input_as_handled()

func update_menu_stick(point: Vector2) -> void:
	var value := ((point - stick_center()) / 44.0).limit_length(1.0)
	movement_analog.set_value(value)
	var direction := Vector2.ZERO
	if value.length_squared() > 0.16:
		if absf(value.x) > absf(value.y): direction.x = signf(value.x)
		else: direction.y = signf(value.y)
	if direction != menu_direction:
		menu_direction = direction
		menu_repeat = 0.35
		if direction != Vector2.ZERO: navigate_menu()

func navigate_menu() -> void:
	var modal := get_tree().get_first_node_in_group("gameplay_modal")
	if modal != null and modal.has_method("navigate_touch"):
		modal.navigate_touch(menu_direction)

func reset_menu_stick() -> void:
	menu_finger = -1
	menu_direction = Vector2.ZERO
	if is_instance_valid(movement_analog): movement_analog.set_value(Vector2.ZERO)

func _notification(what: int) -> void:
	if Engine.is_editor_hint(): return
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_all()
		reset_menu_stick()

func _exit_tree() -> void:
	if not Engine.is_editor_hint(): release_all()

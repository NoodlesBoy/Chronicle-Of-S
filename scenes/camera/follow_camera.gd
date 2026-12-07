extends Camera2D

# Nine Sols CameraCore (PID=78971) + ProCamera2D (PID=65009) + ProCamera2DForwardFocus (PID=1964)
# See docs/nine_sols/NineSols-PlayerCameraCombat-Study.md.
const BODY_U := 1.80
const WORLD_U := 2.95

@export var target: CharacterBody2D
@export var target_anchor: Node2D

@export_group("Nine Sols Perspective Projection (Z = -240 u)")
@export var camera_distance_u := 240.0
@export_range(40.0, 90.0, 0.5) var fov_degrees := 68.0:
	set(value):
		fov_degrees = clampf(value, 40.0, 90.0)
		_update_zoom_from_fov()
@export_range(0.5, 3.0, 0.05) var zoom_multiplier := 1.0:
	set(value):
		zoom_multiplier = value
		_update_zoom_from_fov()

@export_group("ProCamera2D Follow Smoothness (SmoothDamp)")
@export var horizontal_follow_smoothness := 0.07
@export var vertical_follow_smoothness := 0.07

@export_group("ProCamera2DForwardFocus Look-Ahead")
@export var transition_smoothness := 0.20
@export var left_focus := 0.05
@export var right_focus := 0.05
@export var top_focus := 0.10
@export var bottom_focus := 0.001
@export var maintain_influence_on_stop := true

@export_group("Manual Pan & Soft Room Boundaries")
@export var look_delay := 0.45
@export var max_manual_pan_u := 96.0
@export var use_soft_boundaries := true
@export var boundary_softness := 0.50
@export var soft_area_size := 0.10
@export var room := Rect2(0, -600, 3600, 1440)

var touch_look := Vector2.ZERO
@export var touch_look_distance := Vector2(160, 160)

var camera_velocity := Vector2.ZERO
var focus_offset := Vector2.ZERO
var focus_velocity := Vector2.ZERO
var _latched_h_focus_dir := 1.0
var previous_anchor := Vector2.ZERO
var current_anchor := Vector2.ZERO
var look_timer := 0.0
var previous_look := 0.0

# Separate impulse/shake channel (never corrupts base SmoothDamp trajectory)
var _shake_strength := 0.0
var _shake_duration := 0.0
var _shake_timer := 0.0
var _shake_phase := 0.0
var _shake_axis := Vector2(1.0,0.4).normalized()

var _cinematic_active := false
var _cinematic_target := Vector2.ZERO
var _cinematic_zoom_mult := 1.0

func set_cinematic_focus(world_pos: Vector2, target_zoom_mult: float = 1.35) -> void:
	_cinematic_active = true
	_cinematic_target = world_pos
	_cinematic_zoom_mult = clampf(target_zoom_mult, 0.5, 3.0)

func clear_cinematic_focus() -> void:
	_cinematic_active = false
	_cinematic_zoom_mult = 1.0
	_update_zoom_from_fov()

func set_touch_look(value: Vector2) -> void:
	touch_look = value.limit_length(1.0)

func get_visible_height_u() -> float:
	# Nine Sols Perspective FOV formula: visible_height = 2 * |Z| * tan(FOV / 2)
	return 2.0 * camera_distance_u * tan(deg_to_rad(fov_degrees * 0.5))

func get_visible_width_u(aspect_ratio := 16.0 / 9.0) -> float:
	return get_visible_height_u() * aspect_ratio

func _update_zoom_from_fov() -> void:
	var visible_h_u := get_visible_height_u()
	# Scale so Sam's 39.0 u (70.2 px) standing pose occupies the exact Nine Sols screen-height ratio (39.0 / visible_h_u = 12.05% at 68 deg, 11.18% at 72 deg)
	var visible_height_px := visible_h_u * BODY_U
	zoom = Vector2.ONE * (720.0 / maxf(64.0, visible_height_px)) * zoom_multiplier

func trigger_impulse(strength_px: float = 9.0, duration: float = 0.14, direction: Vector2 = Vector2.ZERO) -> void:
	if direction != Vector2.ZERO:
		_shake_axis = direction.normalized()
	_shake_strength = maxf(_shake_strength, strength_px)
	_shake_duration = maxf(0.01, duration)
	_shake_timer = _shake_duration
	set_process(true)

func _ready() -> void:
	add_to_group("camera_rig")
	process_physics_priority = 10
	_update_zoom_from_fov()
	position_smoothing_enabled = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	set_process(false)
	if target != null:
		var init_pos := target_anchor.global_position if is_instance_valid(target_anchor) else target.global_position
		snap_to_target(init_pos)

func smooth_axis(current: float, goal: float, speed: float, time: float, dt: float) -> Vector2:
	# Exact Unity SmoothDamp / ProCamera2D critically damped 4th-order Padé approximation
	var omega := 2.0 / maxf(0.0001, time)
	var x := omega * dt
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := current - goal
	var temp := (speed + omega * change) * dt
	var new_speed := (speed - omega * temp) * decay
	var value := goal + (change + temp) * decay
	if (goal - current > 0.0) == (value > goal):
		value = goal
		new_speed = 0.0
	return Vector2(value, new_speed)

func _physics_process(dt: float) -> void:
	if _cinematic_active:
		var base_zoom := (720.0 / maxf(64.0, get_visible_height_u() * BODY_U)) * zoom_multiplier
		zoom = zoom.lerp(Vector2.ONE * base_zoom * _cinematic_zoom_mult, minf(1.0, dt * 6.0))
		var half := get_viewport_rect().size / zoom * 0.5
		var min_b := room.position + half
		var max_b := room.end - half
		var clamped := _cinematic_target
		if min_b.x <= max_b.x:
			clamped.x = clampf(clamped.x, min_b.x, max_b.x)
		if min_b.y <= max_b.y:
			clamped.y = clampf(clamped.y, min_b.y, max_b.y)
		global_position = global_position.lerp(clamped, minf(1.0, dt * 6.5))
		return
	if not is_instance_valid(target):
		return
	previous_anchor = current_anchor
	current_anchor = target_anchor.global_position if is_instance_valid(target_anchor) else target.global_position
	if previous_anchor.distance_squared_to(current_anchor) > 810000.0:
		previous_anchor = current_anchor
	follow_step(current_anchor, dt)

func _process(dt: float) -> void:
	_update_shake_offset(dt)

func _update_shake_offset(dt: float) -> void:
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - dt)
		_shake_phase += dt * 58.0
		var ratio := _shake_timer / maxf(0.01, _shake_duration)
		var amp := _shake_strength * ratio
		offset = _shake_axis * cos(_shake_phase) * amp + _shake_axis.orthogonal() * sin(_shake_phase * 1.37) * amp * 0.22
		if _shake_timer <= 0.0:
			_shake_strength = 0.0
			offset = Vector2.ZERO
			set_process(false)
	else:
		offset = Vector2.ZERO
		set_process(false)

func snap_to_target(anchor_position: Vector2) -> void:
	var half := get_viewport_rect().size / zoom / 2.0
	if room.size.x > half.x * 2.0 and room.size.y > half.y * 2.0:
		global_position = anchor_position.clamp(room.position + half, room.end - half)
	else:
		global_position = anchor_position
	camera_velocity = Vector2.ZERO
	focus_offset = Vector2.ZERO
	focus_velocity = Vector2.ZERO
	if is_instance_valid(target):
		_latched_h_focus_dir = target.facing
	look_timer = 0.0
	previous_look = 0.0
	previous_anchor = anchor_position
	current_anchor = anchor_position
	offset = Vector2.ZERO
	reset_physics_interpolation()

func follow_step(anchor_position: Vector2, dt: float) -> void:
	if not is_instance_valid(target) or dt <= 0.0:
		return
	if global_position.distance_squared_to(anchor_position) > 1440000.0:
		snap_to_target(anchor_position)
		return

	var viewport_world := get_viewport_rect().size / zoom
	var half := viewport_world * 0.5

	# 1. ProCamera2DForwardFocus progressive look-ahead
	var max_run_px := maxf(100.0, float(target.get("run_speed")))
	var vx_ratio := clampf(target.velocity.x / max_run_px, -1.0, 1.0)
	if absf(vx_ratio) > 0.05:
		_latched_h_focus_dir = signf(vx_ratio)
	elif not maintain_influence_on_stop:
		_latched_h_focus_dir = 0.0
	else:
		_latched_h_focus_dir = target.facing

	var h_focus_frac := right_focus if _latched_h_focus_dir >= 0.0 else -left_focus
	var h_influence := h_focus_frac * viewport_world.x
	if not maintain_influence_on_stop:
		h_influence *= absf(vx_ratio)

	var v_influence := 0.0
	if target.velocity.y < -40.0:
		var up_ratio := clampf(-target.velocity.y / (216.0 * WORLD_U), 0.0, 1.0)
		v_influence = -top_focus * viewport_world.y * up_ratio
	elif target.velocity.y > 40.0:
		var down_ratio := clampf(target.velocity.y / (276.0 * WORLD_U), 0.0, 1.0)
		v_influence = bottom_focus * viewport_world.y * down_ratio

	# 2. Manual look up/down pan (±96.0 u)
	var look := Input.get_axis("look_up", "look_down")
	if look == previous_look and look != 0.0 and target.is_on_floor() and absf(target.velocity.x) < 15.0:
		look_timer += dt
	else:
		look_timer = 0.0
	previous_look = look

	var manual_pan := Vector2.ZERO
	if look_timer >= look_delay:
		manual_pan.y = look * (max_manual_pan_u * BODY_U)
	manual_pan += touch_look * touch_look_distance

	var desired_focus := Vector2(h_influence, v_influence) + manual_pan
	var fx := smooth_axis(focus_offset.x, desired_focus.x, focus_velocity.x, transition_smoothness, dt)
	var fy := smooth_axis(focus_offset.y, desired_focus.y, focus_velocity.y, transition_smoothness, dt)
	focus_offset = Vector2(fx.x, fy.x)
	focus_velocity = Vector2(fx.y, fy.y)

	var desired := anchor_position + focus_offset

	# 3. ProCamera2DNumericBoundaries (with SoftAreaSize = 0.10 & Softness = 0.50)
	var min_bound := room.position + half
	var max_bound := room.end - half
	if min_bound.x <= max_bound.x:
		if use_soft_boundaries:
			var soft_w := viewport_world.x * soft_area_size
			if desired.x < min_bound.x + soft_w:
				desired.x = lerpf(desired.x, maxf(min_bound.x, desired.x), boundary_softness)
			elif desired.x > max_bound.x - soft_w:
				desired.x = lerpf(desired.x, minf(max_bound.x, desired.x), boundary_softness)
		desired.x = clampf(desired.x, min_bound.x, max_bound.x)
	else:
		desired.x = room.get_center().x

	if min_bound.y <= max_bound.y:
		if use_soft_boundaries:
			var soft_h := viewport_world.y * soft_area_size
			if desired.y < min_bound.y + soft_h:
				desired.y = lerpf(desired.y, maxf(min_bound.y, desired.y), boundary_softness)
			elif desired.y > max_bound.y - soft_h:
				desired.y = lerpf(desired.y, minf(max_bound.y, desired.y), boundary_softness)
		desired.y = clampf(desired.y, min_bound.y, max_bound.y)
	else:
		desired.y = room.get_center().y

	# 4. Base SmoothDamp (HorizontalFollowSmoothness = 0.07s, VerticalFollowSmoothness = 0.07s)
	var sx := smooth_axis(global_position.x, desired.x, camera_velocity.x, horizontal_follow_smoothness, dt)
	var sy := smooth_axis(global_position.y, desired.y, camera_velocity.y, vertical_follow_smoothness, dt)
	var next_pos := Vector2(sx.x, sy.x)
	if min_bound.x <= max_bound.x:
		next_pos.x = clampf(next_pos.x, min_bound.x, max_bound.x)
	if min_bound.y <= max_bound.y:
		next_pos.y = clampf(next_pos.y, min_bound.y, max_bound.y)
	global_position = next_pos
	camera_velocity = Vector2(sx.y, sy.y)
	if not is_equal_approx(global_position.x, sx.x):
		camera_velocity.x = 0.0
	if not is_equal_approx(global_position.y, sy.x):
		camera_velocity.y = 0.0

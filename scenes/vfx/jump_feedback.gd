extends Node2D
## Accepted launches only. Ground jumps use dust from the movement adapter.
const Brush := preload("res://scenes/vfx/brush_stroke.gd")
const Particles := preload("res://scenes/vfx/particles/particle_factory.gd")
const DETACH_AGE := 0.116
const CHARGE_LIFE := 0.37
const IGNITION_ROOM := "Hanoi_R04"
const IGNITION_TRIAL := "Trial_double_jump"
@export var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
@export var enabled := true
var events: Array[Dictionary] = []
var launches := 0
var last_air := false
var _actor: CharacterBody2D
var _boots: Array[Node2D] = []
var _progression: Node
var _ignition_armed := false
var _charge_origin := Vector2.ZERO
var _charge_age := CHARGE_LIFE
var _charge_layer: Node2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	top_level = true
	global_position = Vector2.ZERO
	z_index = -1
	_actor = get_parent() as CharacterBody2D
	_progression = get_node_or_null("/root/GameManager")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var paint := CanvasItemMaterial.new()
	paint.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = paint
	for pair in [["F", "R"], ["B", "L"]]:
		var found: Node2D = null
		for side in pair:
			var leg := "Visuals/SamJump/Skeleton2D/Root/Pelvis/Thigh_%s/Shin_%s/Foot_%s" % [side, side, side]
			found = _actor.get_node_or_null(leg) as Node2D
			if found != null:
				break
		_boots.append(found)
	set_process(false)

func play_upgrade_charge(source: Vector2) -> void:
	if not enabled or style.air_jump_gain <= 0.0 or not is_instance_valid(_actor):
		return
	if _progression == null or _progression.current_room_id != IGNITION_ROOM:
		return
	if _charge_layer == null:
		_charge_layer = Node2D.new()
		_charge_layer.name = "UpgradeCharge"
		_charge_layer.z_as_relative = false
		_charge_layer.z_index = 2
		_charge_layer.use_parent_material = true
		_charge_layer.draw.connect(_draw_upgrade_charge)
		add_child(_charge_layer)
	_ignition_armed = true
	_charge_origin = source
	_charge_age = 0.0
	set_process(true)


func _in_award_trial() -> bool:
	return _progression != null and _progression.current_room_id == IGNITION_TRIAL \
		and _progression.in_skill_trial and _progression.trial_skill == "double_jump" \
		and _progression.trial_return_room_id == IGNITION_ROOM


func _in_ignition_context() -> bool:
	return _progression != null and bool(_progression.unlocked_skills.get("double_jump", false)) \
		and (_progression.current_room_id == IGNITION_ROOM or _in_award_trial())


func play_jump(air: bool = false) -> void:
	if not enabled or get_tree().paused or not is_instance_valid(_actor) or _actor.is_dead: return
	var strength: float = style.air_jump_gain if air else style.jump_gain
	var ignition := air and _ignition_armed and _in_ignition_context()
	if ignition:
		_ignition_armed = false
	if strength <= 0.0: return
	if events.size() >= 4: events.pop_front()
	var nozzles := PackedVector2Array([_boot_nozzle(0), _boot_nozzle(1)])
	events.append({
		"air": air, "age": 0.0, "life": 0.28 if air else 0.22, "gain": strength,
		"anchors": nozzles, "ignition": ignition,
	})
	if air:
		var exhaust := Particles.air_jump_exhaust()
		exhaust.self_modulate.a = minf(strength * 1.33, 1.0)
		Particles.spawn(self, exhaust, (nozzles[0] + nozzles[1]) * 0.5)
	launches += 1; last_air = air
	set_process(true); queue_redraw()

func reset_feedback() -> void:
	events.clear()
	_charge_age = CHARGE_LIFE
	if _charge_layer != null:
		_charge_layer.queue_redraw()
	# The station's authored trial entry respawns the same Sam during the vortex.
	_ignition_armed = _ignition_armed and is_instance_valid(_actor) and not _actor.is_dead \
		and _in_award_trial() and _progression.transition_playing
	set_process(_ignition_armed)
	queue_redraw()
	for child in get_children():
		if child is GPUParticles2D:
			child.queue_free()

func _process(dt: float) -> void:
	if not enabled or not is_instance_valid(_actor) or _actor.is_dead:
		reset_feedback(); return
	var charge_playing := _charge_age < CHARGE_LIFE
	if _ignition_armed and not _in_ignition_context():
		_ignition_armed = false
		_charge_age = CHARGE_LIFE
	_charge_age = minf(_charge_age + dt, CHARGE_LIFE)
	if charge_playing:
		_charge_layer.queue_redraw()
	for i in range(events.size()-1,-1,-1):
		events[i].age += dt
		if events[i].age >= events[i].life:
			events.remove_at(i)
		elif events[i].air and events[i].age <= DETACH_AGE:
			events[i].anchors = PackedVector2Array([_boot_nozzle(0), _boot_nozzle(1)])
	if events.is_empty() and not _ignition_armed and _charge_age >= CHARGE_LIFE:
		set_process(false)
	queue_redraw()

func _boot_nozzle(index: int) -> Vector2:
	var boot := _boots[index]
	if is_instance_valid(boot) and boot.is_visible_in_tree():
		return boot.global_position + Vector2.DOWN * 5.0
	return _actor.global_position + Vector2(-7.0 + index * 14.0, 49.0)

func _draw_upgrade_charge() -> void:
	if _charge_age <= 0.0 or _charge_age >= CHARGE_LIFE or _progression.current_room_id != IGNITION_ROOM:
		return
	var start := to_local(_charge_origin)
	# The jump skeleton is hidden at the station. Its fallback shares Sam's heel height.
	var heel := to_local(_boot_nozzle(1)) + Vector2(-_actor.facing * 8.0, -2.0)
	var control := (start + heel) * 0.5 + Vector2(-_actor.facing * 24.0, -24.0)
	var progress := clampf(_charge_age / 0.22, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.24, CHARGE_LIFE, _charge_age)
	var points := PackedVector2Array()
	var halo := PackedColorArray()
	var filament := PackedColorArray()
	for i in range(7):
		var fraction := float(i) / 6.0
		var t := lerpf(maxf(0.0, progress - 0.56), progress, fraction)
		points.append(start.lerp(control, t).lerp(control.lerp(heel, t), t))
		halo.append(Color(0.26, 0.82, 1.0, fraction * fade * 0.54))
		filament.append(Color(0.85, 0.98, 1.0, fraction * fade * 0.94))
	_charge_layer.draw_polyline_colors(points, halo, 5.4, true)
	_charge_layer.draw_polyline_colors(points, filament, 2.1, true)
	_charge_layer.draw_circle(points[-1], 3.6, Color(0.94, 1.0, 1.0, fade * 0.95), true, -1.0, true)
	if progress > 0.9:
		_charge_layer.draw_arc(heel, 7.0 + 8.0 * (1.0 - fade), -0.25, 2.6, 14,
			Color(0.67, 0.95, 1.0, fade * 0.86), 1.6, true)


func _draw_first_ignition(event: Dictionary) -> void:
	var age: float = event.age
	var phase := clampf(age / 0.24, 0.0, 1.0)
	var alpha: float = (1.0 - smoothstep(0.04, 1.0, phase)) * minf(event.gain * 2.0, 1.0)
	var center := to_local((event.anchors[0] + event.anchors[1]) * 0.5)
	var edge := Color(0.89, 0.98, 1.0, alpha)
	# Broken expanding chevrons distinguish the first ignition from normal exhaust.
	for side in [-1.0, 1.0]:
		var root := center + Vector2(side * (7.0 + phase * 24.0), 10.0 + phase * 24.0)
		draw_polyline(PackedVector2Array([
			root + Vector2(side * 12.0, -9.0), root, root + Vector2(side * 11.0, 7.0)
		]), edge, 2.2, true)
		draw_line(root + Vector2(side * 15.0, 8.0), root + Vector2(side * 19.0, 11.0),
			Color(0.32, 0.86, 1.0, alpha * 0.68), 1.5, true)


func _draw() -> void:
	if not enabled:
		return
	var size_gain: float = clampf(style.jump_size, 0.5, 1.8)
	var width_gain: float = clampf(style.jump_stroke_width, 0.65, 1.4)
	for event in events:
		if not event.air:
			continue
		if event.ignition:
			_draw_first_ignition(event)
		var age: float = event.age
		var fallout := maxf(0.0, age - DETACH_AGE)
		var fade := 1.0 - smoothstep(0.086, 0.24, age)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var axis := Vector2.UP.rotated(-side * 0.12)
			var foot := _boot_nozzle(i)
			if fallout > 0.0:
				foot = event.anchors[i] + Vector2(side * 27.0, 132.0) * fallout
			var length := (98.0 - i * 13.0) * size_gain
			var width := (15.4 - i * 1.5) * width_gain
			var gain: float = event.gain * 1.84 * fade
			Brush.jump_impulse(self, to_local(foot), axis, length, width, gain, maxf(0.0, age - i * 0.008))
			var flash: float = (1.0 - smoothstep(0.010, 0.050, age)) * minf(event.gain * 1.84, 1.0)
			if flash > 0.0:
				var point := to_local(foot)
				var prong := Vector2(side * 13.0, 4.0) * width_gain
				draw_line(point, point + prong, Color(0.35, 0.88, 1.0, flash * 0.40), 4.0, true)
				draw_line(point, point + prong, Color(0.96, 1.0, 1.0, flash * 0.90), 1.7, true)

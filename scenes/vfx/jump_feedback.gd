extends Node2D
## Accepted launches only. Ground jumps use dust from the movement adapter.
const Brush := preload("res://scenes/vfx/brush_stroke.gd")
const Particles := preload("res://scenes/vfx/particles/particle_factory.gd")
const DETACH_AGE := 0.116
@export var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
@export var enabled := true
var events: Array[Dictionary] = []
var launches := 0
var last_air := false
var _actor: CharacterBody2D
var _boots: Array[Node2D] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	top_level = true
	global_position = Vector2.ZERO
	z_index = -1
	_actor = get_parent() as CharacterBody2D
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

func play_jump(air: bool = false) -> void:
	if not enabled or get_tree().paused or not is_instance_valid(_actor) or _actor.is_dead: return
	var strength: float = style.air_jump_gain if air else style.jump_gain
	if strength <= 0.0: return
	if events.size() >= 4: events.pop_front()
	var nozzles := PackedVector2Array([_boot_nozzle(0), _boot_nozzle(1)])
	events.append({
		"air": air, "age": 0.0, "life": 0.28 if air else 0.22, "gain": strength,
		"anchors": nozzles,
	})
	if air:
		var exhaust := Particles.air_jump_exhaust()
		exhaust.self_modulate.a = minf(strength * 1.33, 1.0)
		Particles.spawn(self, exhaust, (nozzles[0] + nozzles[1]) * 0.5)
	launches += 1; last_air = air
	set_process(true); queue_redraw()

func reset_feedback() -> void:
	events.clear(); set_process(false); queue_redraw()
	for child in get_children():
		if child is GPUParticles2D:
			child.queue_free()

func _process(dt: float) -> void:
	if not enabled or not is_instance_valid(_actor) or _actor.is_dead:
		reset_feedback(); return
	for i in range(events.size()-1,-1,-1):
		events[i].age += dt
		if events[i].age >= events[i].life:
			events.remove_at(i)
		elif events[i].air and events[i].age <= DETACH_AGE:
			events[i].anchors = PackedVector2Array([_boot_nozzle(0), _boot_nozzle(1)])
	if events.is_empty(): set_process(false)
	queue_redraw()

func _boot_nozzle(index: int) -> Vector2:
	var boot := _boots[index]
	if is_instance_valid(boot) and boot.is_visible_in_tree():
		return boot.global_position + Vector2.DOWN * 5.0
	return _actor.global_position + Vector2(-7.0 + index * 14.0, 49.0)

func _draw() -> void:
	if not enabled:
		return
	var size_gain: float = clampf(style.jump_size, 0.5, 1.8)
	var width_gain: float = clampf(style.jump_stroke_width, 0.65, 1.4)
	for event in events:
		if not event.air:
			continue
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

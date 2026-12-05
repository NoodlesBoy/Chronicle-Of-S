extends Node2D
## Short-range, read-only ground cues. The markers never predict a jump trajectory.

const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const READY := Color("#91e5ff")
const SPENT := Color("#b3bac9")
const LANDING := Color("#cfffea")
const LEDGE := Color("#ffe1aa")
const PROBE_INTERVAL := 0.045
const LAND_DEPTH := 207.0

@onready var _sam: CharacterBody2D = get_parent() as CharacterBody2D
@onready var _body: CollisionShape2D = _sam.get_node("CollisionShape2D")
var _probe := PhysicsRayQueryParameters2D.new()
var _probe_wait := 0.0
var _air_ready := false
var _air_spent := false
var _spend_pulse := 1.0
var _edge := Vector2.INF
var _landing := Vector2.INF
var _landing_depth := 0.0
var _gain := 1.0
var _had_draw := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	material = ART.additive_material()
	_probe.collision_mask = _sam.collision_mask
	_sam.connect("jump_started", _on_jump)
	_sam.connect("respawned", clear_visuals)

func _on_jump(air: bool) -> void:
	_edge = Vector2.INF
	_landing = Vector2.INF
	_probe_wait = 0.0
	if air:
		_spend_pulse = 0.0

func clear_visuals() -> void:
	_air_ready = false
	_air_spent = false
	_spend_pulse = 1.0
	_edge = Vector2.INF
	_landing = Vector2.INF
	_probe_wait = 0.0
	queue_redraw()

func _physics_process(dt: float) -> void:
	_gain = _sam.platform_hint_gain
	if _gain <= 0.0 or _sam.is_dead or _sam.is_hurt or _sam.menu_input_lock > 0.0 or _sam.entry_axis_left > 0.0 or _sam.dash_left > 0.0:
		clear_visuals()
		return
	var gm: Node = _sam.progression
	var has_jump: bool = bool(_sam.double_jump_enabled) or (gm != null and bool(gm.has_skill("double_jump"))) or _sam.is_god_mode()
	var airborne: bool = not _sam.is_on_floor() and _sam.ledge_time_left <= 0.0
	_air_ready = has_jump and airborne and not _sam.doubled
	_air_spent = has_jump and airborne and _sam.doubled
	_spend_pulse = minf(1.0, _spend_pulse + dt)
	if _sam.is_on_floor() or _sam.velocity.y < 35.0:
		_landing = Vector2.INF
	if not _sam.is_on_floor():
		_edge = Vector2.INF
	_probe_wait -= dt
	if _probe_wait <= 0.0:
		_probe_wait = PROBE_INTERVAL
		_update_markers()
	var wants_draw := _edge.is_finite() or _landing.is_finite() or _air_ready or _air_spent
	if wants_draw or _had_draw:
		_had_draw = wants_draw
		queue_redraw()

func _feet() -> Vector2:
	return _body.to_global(Vector2(0.0, _body.shape.get_rect().end.y))

func _update_markers() -> void:
	var foot := _feet()
	var excluded: Array[RID] = [_sam.get_rid()]
	for body in _sam.get_collision_exceptions():
		excluded.append(body.get_rid())
	_probe.exclude = excluded
	if _sam.is_on_floor():
		_edge = Vector2.INF
		var axis := Input.get_axis(&"left", &"right")
		if absf(axis) < 0.05 and absf(_sam.velocity.x) < 62.0:
			return
		var direction := signf(axis) if absf(axis) >= 0.05 else signf(_sam.velocity.x)
		_edge = _find_edge(foot, direction)
	elif _sam.velocity.y >= 35.0:
		_landing = Vector2.INF
		var surface := _surface_below(foot, LAND_DEPTH)
		if not surface.is_finite() or _near_hazard(surface):
			return
		var left := _surface_below(foot - Vector2(10.0, 0.0), LAND_DEPTH)
		var right := _surface_below(foot + Vector2(10.0, 0.0), LAND_DEPTH)
		if left.is_finite() and right.is_finite() and absf(left.y - surface.y) < 14.0 and absf(right.y - surface.y) < 14.0:
			_landing = surface
			_landing_depth = clampf((surface.y - foot.y) / LAND_DEPTH, 0.0, 1.0)

func _find_edge(foot: Vector2, direction: float) -> Vector2:
	var inside := _surface_below(foot, 24.0)
	var outside := _surface_below(foot + Vector2(direction * 51.0, 0.0), 24.0)
	if not inside.is_finite() or outside.is_finite() or absf(inside.y - foot.y) > 9.0:
		return Vector2.INF
	var low := 0.0
	var high := 51.0
	for _index in range(4):
		var middle := (low + high) * 0.5
		var sample := _surface_below(foot + Vector2(direction * middle, 0.0), 24.0)
		if sample.is_finite() and absf(sample.y - inside.y) < 16.0:
			inside = sample
			low = middle
		else:
			high = middle
	return Vector2.INF if _near_hazard(inside) else inside

func _surface_below(foot: Vector2, length: float) -> Vector2:
	_probe.from = foot - Vector2(0.0, 4.0)
	_probe.to = foot + Vector2(0.0, length)
	var hit := get_world_2d().direct_space_state.intersect_ray(_probe)
	if hit.is_empty() or (hit.normal as Vector2).dot(Vector2.UP) < 0.72:
		return Vector2.INF
	var body := hit.collider as PhysicsBody2D
	if not is_instance_valid(body) or body.has_method("receive_hit"):
		return Vector2.INF
	var tag := String(body.name).to_lower()
	for blocked in ["pit", "spikebase", "deadzone", "hazard", "gate", "door", "boundary"]:
		if blocked in tag:
			return Vector2.INF
	return hit.position

func _near_hazard(surface: Vector2) -> bool:
	# Gameplay hazards often have collision layer 0, so a ray alone cannot see a live trap.
	var stance := Rect2(surface - Vector2(15.0, 78.0), Vector2(30.0, 81.0))
	for node in get_tree().get_nodes_in_group(&"stance_hazard"):
		var area := node as Area2D
		if not is_instance_valid(area) or not area.monitoring or (area.collision_mask & _sam.collision_layer) == 0:
			continue
		var shape := area.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape == null or shape.shape == null:
			continue
		if shape.disabled and not ("_in_warning" in area and bool(area.get("_in_warning"))):
			continue
		if stance.intersects(shape.global_transform * shape.shape.get_rect()):
			return true
	return false

func _draw() -> void:
	if _edge.is_finite():
		var at := to_local(_edge) - Vector2(0.0, 2.0)
		var direction: float = signf(_edge.x - _sam.global_position.x)
		var back := at - Vector2(direction * 18.0, 0.0)
		draw_polyline(PackedVector2Array([back, at, at + Vector2(0.0, -6.0)]), Color(LEDGE, 0.84 * _gain), 1.7, true)
		ART.draw_optical_flare(self, at - Vector2(0.0, 1.0), Vector2(38.0, 14.0), 0.0, LEDGE, _gain * 0.39)
	if _landing.is_finite():
		var at := to_local(_landing) - Vector2(0.0, 2.0)
		var alpha := lerpf(0.92, 0.57, _landing_depth) * _gain
		for side in [-1.0, 1.0]:
			var edge := at + Vector2(side * 14.0, 0.0)
			draw_polyline(PackedVector2Array([edge - Vector2(side * 7.0, 0.0), edge, edge - Vector2(0.0, 6.0)]),
				Color(LANDING, alpha), 1.8, true)
		ART.draw_optical_flare(self, at, Vector2(42.0, 14.0), 0.0, LANDING, alpha * 0.36)
	if _air_ready or _air_spent:
		var at := to_local(_feet()) + Vector2(-_sam.facing * 9.0, 1.0)
		var points := PackedVector2Array([at - Vector2(5.0, 3.0), at + Vector2(0.0, 2.0), at + Vector2(5.0, -3.0)])
		draw_polyline(points, Color(READY if _air_ready else SPENT, _gain * (0.94 if _air_ready else 0.38)), 1.55, true)
		if _air_ready:
			draw_rect(Rect2(at - Vector2(1.25, 5.0), Vector2(2.5, 3.0)), Color(READY.lightened(0.36), _gain * 0.90))
		if _spend_pulse < 0.16:
			var feed := 1.0 - smoothstep(0.01, 0.16, _spend_pulse)
			ART.draw_optical_flare(self, at, Vector2(26.0, 15.0), 0.0, READY, feed * 0.66 * _gain)

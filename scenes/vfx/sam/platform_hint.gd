extends Node2D
## Short-range, read-only airborne jump-readiness cues.

const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const READY := Color("#91e5ff")
const SPENT := Color("#b3bac9")

@onready var _sam: CharacterBody2D = get_parent() as CharacterBody2D
@onready var _body: CollisionShape2D = _sam.get_node("CollisionShape2D")
var _air_ready := false
var _air_spent := false
var _spend_pulse := 1.0
var _gain := 1.0
var _had_draw := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	material = ART.additive_material()
	_sam.connect("jump_started", _on_jump)
	_sam.connect("respawned", clear_visuals)

func _on_jump(air: bool) -> void:
	if air:
		_spend_pulse = 0.0

func clear_visuals() -> void:
	_air_ready = false
	_air_spent = false
	_spend_pulse = 1.0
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
	var wants_draw := _air_ready or _air_spent
	if wants_draw or _had_draw:
		_had_draw = wants_draw
		queue_redraw()

func _feet() -> Vector2:
	return _body.to_global(Vector2(0.0, _body.shape.get_rect().end.y))

func _draw() -> void:
	if _air_ready or _air_spent:
		var at := to_local(_feet()) + Vector2(-_sam.facing * 9.0, 1.0)
		var points := PackedVector2Array([at - Vector2(5.0, 3.0), at + Vector2(0.0, 2.0), at + Vector2(5.0, -3.0)])
		draw_polyline(points, Color(READY if _air_ready else SPENT, _gain * (0.94 if _air_ready else 0.38)), 1.55, true)
		if _air_ready:
			draw_rect(Rect2(at - Vector2(1.25, 5.0), Vector2(2.5, 3.0)), Color(READY.lightened(0.36), _gain * 0.90))
		if _spend_pulse < 0.16:
			var feed := 1.0 - smoothstep(0.01, 0.16, _spend_pulse)
			ART.draw_optical_flare(self, at, Vector2(26.0, 15.0), 0.0, READY, feed * 0.66 * _gain)

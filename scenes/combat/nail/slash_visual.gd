extends Node2D
## Pooled strokes for attacks that rely on a separate swing effect.

const HORIZONTAL_SLASH := preload("res://scenes/combat/nail/horizontal_slash.gd")
const STROKE_POOL_SIZE := 3

var playing := false
var active_weapon := 0
var _horizontal_pool: Array[MeshInstance2D] = []
var _next_stroke := 0
var _active_stroke: MeshInstance2D

func _ready() -> void:
	for i in range(STROKE_POOL_SIZE):
		var stroke := MeshInstance2D.new()
		stroke.set_script(HORIZONTAL_SLASH)
		stroke.name = "FlowStroke%d" % i
		add_child(stroke)
		_horizontal_pool.append(stroke)
	set_process(false)

func play_slash(direction: Vector2, alt: bool, slash_style: String = "NORMAL", custom_duration: float = 0.16, startup_delay: float = 0.0) -> void:
	var torn := slash_style == "THIRD"
	var gm := get_node_or_null("/root/GameManager")
	if gm != null: gm.play_sfx("slash_3" if slash_style in ["THIRD","CHARGED","COUNTER"] else ("slash_2" if alt else "slash_1"),0.025)
	var combat := get_parent()
	active_weapon = int(combat.slash_weapon()) if combat.has_method("slash_weapon") else 0
	# The sword's Attack2/Pierce rigs carry their own horizontal swing VFX.
	if active_weapon == 2 and is_zero_approx(direction.y) and slash_style in ["CLEAN_FIRST", "SECOND", "THIRD", "AIR", "CHARGED"]:
		stop()
		return
	var stroke := _horizontal_pool[_next_stroke]
	_next_stroke = (_next_stroke + 1) % STROKE_POOL_SIZE
	stroke.begin(global_position, direction, alt, slash_style, custom_duration, startup_delay, torn, active_weapon)
	_active_stroke = stroke
	playing = true
	visible = true
	set_process(true)

func stop() -> void:
	playing = false
	_active_stroke = null
	for stroke in _horizontal_pool:
		stroke.cancel()
	set_process(false)
	visible = false

func _process(dt: float) -> void:
	var has_strokes := false
	for stroke in _horizontal_pool:
		stroke.advance(dt, global_position)
		has_strokes = has_strokes or stroke.live
	playing = has_strokes
	if not playing:
		set_process(false)
		visible = false

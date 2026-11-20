extends Node
## Distance-driven motion cues observe actual movement; no input or physics writes.
var monster := false
var _last := Vector2.ZERO
var _distance := 0.0
var _step := 0
var _actor: CharacterBody2D
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 10
	_actor = get_parent() as CharacterBody2D
	_last = _actor.global_position
	if _actor.has_signal("respawned"): _actor.connect("respawned",reset)
func reset() -> void:
	_distance = 0.0
	if is_instance_valid(_actor): _last = _actor.global_position
func _physics_process(_dt: float) -> void:
	var delta := _actor.global_position-_last
	_last = _actor.global_position
	if delta.length() > 180.0 or not _actor.is_on_floor() or ("is_dead" in _actor and _actor.is_dead) or ("dash_left" in _actor and _actor.dash_left > 0.0):
		_distance = 0.0; return
	if absf(_actor.velocity.x) < 20.0: _distance = 0.0; return
	_distance += absf(delta.x)
	if _distance < (60.0 if monster else 52.0): return
	_distance = 0.0
	_step = (_step+1)%3
	var gm := get_node_or_null("/root/GameManager")
	if gm != null: gm.play_sfx("monster_step" if monster else "step_%d"%(_step+1),0.035,_actor.global_position)

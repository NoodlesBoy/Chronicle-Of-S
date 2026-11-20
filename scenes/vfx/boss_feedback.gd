extends Node
## Observes accepted state changes; does not write boss AI, health or timing.
const FX := preload("res://scenes/vfx/event_vfx.gd")
var boss: Node
var _profile: Resource
var _health := -1.0
var _phase := 1
var _done := false
var last_position := Vector2.ZERO
var counts := {"boss_hit":0,"boss_phase":0,"boss_defeat":0}

static func attach(source: Node) -> Node:
	if Engine.is_editor_hint() or source == null or source.is_queued_for_deletion(): return null
	var existing := source.get_node_or_null("BossVFX")
	if existing != null: return existing
	var observer := Node.new()
	observer.set_script(load("res://scenes/vfx/boss_feedback.gd"))
	observer.name = "BossVFX"
	source.add_child(observer)
	return observer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	boss = get_parent()
	_profile = load("res://assets/vfx/world/polished_world.tres")
	_health = float(boss.get("health"))
	_phase = int(boss.get("current_phase")) if "current_phase" in boss else 1
	_done = _health <= 0.0
	for event in ["damaged","phase_changed"]:
		if boss.has_signal(event): boss.connect(event,_on_changed)
	if boss.has_signal("defeated"): boss.connect("defeated",_on_defeated)

func _on_changed(_value: Variant = null) -> void:
	_observe()

func _process(_dt: float) -> void:
	_observe()

func _observe() -> void:
	if not is_instance_valid(boss) or boss.is_queued_for_deletion(): return
	var hp := float(boss.get("health"))
	var phase := int(boss.get("current_phase")) if "current_phase" in boss else 1
	if hp > _health and hp > 0.0: _done = false
	if not _done:
		if hp <= 0.0 and _health > 0.0:
			_on_defeated()
		elif hp < _health:
			_emit("boss_hit")
		if phase > _phase and hp > 0.0: _emit("boss_phase")
	_health = hp
	_phase = phase

func _on_defeated() -> void:
	if _done: return
	_done = true
	_emit("boss_defeat")

func _anchor(kind: String) -> Vector2:
	for path in ["Boss/Hurtbox/CollisionShape2D","Hurtbox/CollisionShape2D"]:
		var body := boss.get_node_or_null(path) as Node2D
		if body != null:
			var at := body.global_position
			if kind != "boss_hit" and body is CollisionShape2D and body.shape != null:
				at += body.global_transform.basis_xform(Vector2(0,-body.shape.get_rect().size.y*0.3))
			return at
	if "drones" in boss:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		var best: Node2D
		var distance := INF
		for drone in boss.get("drones"):
			if not is_instance_valid(drone): continue
			var d: float = drone.global_position.distance_squared_to(player.global_position) if player != null else float(drone.get_index())
			if d < distance:
				distance = d
				best = drone
		if best != null: return best.global_position+Vector2(0,-12)
	return (boss as Node2D).global_position+Vector2(0,-30)

func _emit(kind: String) -> void:
	last_position = _anchor(kind)
	var parent: Node = boss if boss == get_tree().current_scene or boss.has_node("Boss") or "drones" in boss else boss.get_parent()
	var radius := float(_profile.boss_radius)
	var fx := FX.spawn(parent,last_position,kind,Vector2(radius,radius*1.2))
	if fx != null: counts[kind] += 1

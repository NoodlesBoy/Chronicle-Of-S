extends Node
## Observes accepted state changes; does not write boss AI, health or timing.
const FX := preload("res://scenes/vfx/event_vfx.gd")
var boss: Node
var _profile: Resource
var _health := -1.0
var _phase := 1
var _done := false
var _last_hit: Node2D
var _loss_serial := 0
var _last_hit_serial := -1
var last_contact: Node2D
var last_position := Vector2.ZERO
var counts := {"boss_hit":0,"boss_phase":0,"boss_defeat":0,"boss_contact":0}

static func attach(source: Node) -> Node:
	if Engine.is_editor_hint() or source == null or source.is_queued_for_deletion(): return null
	var existing := source.get_node_or_null("BossVFX")
	if existing != null: return existing
	var observer := Node.new()
	observer.set_script(load("res://scenes/vfx/boss_feedback.gd"))
	observer.name = "BossVFX"
	source.add_child(observer)
	if not "drones" in source:
		preload("res://scenes/vfx/combat_actor_vfx.gd").attach(source)
	return observer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	boss = get_parent()
	_profile = load("res://assets/vfx/world/polished_world.tres")
	_health = float(boss.get("health"))
	_phase = maxi(1,int(boss.get("current_phase"))) if "current_phase" in boss else 1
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
	var phase := maxi(1,int(boss.get("current_phase"))) if "current_phase" in boss else 1
	if hp < _health: _loss_serial += 1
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
	if kind == "boss_hit":
		_last_hit = fx; _last_hit_serial = _loss_serial
	if fx != null: counts[kind] += 1

static func capture_contact(receiver: Node) -> Dictionary:
	# Capture before receive_hit: a true return can also mean a shield or counter.
	var actor: Node = receiver.get("receiver") if "receiver" in receiver else receiver.get_parent()
	if not is_instance_valid(actor) or not "health" in actor: return {}
	var source: Node = actor
	while source != null and not source.has_node("BossVFX"): source = source.get_parent()
	if source == null: return {}
	return {"actor":weakref(actor),"observer":weakref(source.get_node("BossVFX")),"hp":float(actor.get("health")),"used":false}

static func confirm_contact(snapshot: Dictionary, receiver: Node, aim: Vector2, point: Vector2, attack: String) -> void:
	if snapshot.is_empty() or snapshot.used: return
	snapshot.used = true
	var actor: Node = snapshot.actor.get_ref()
	var observer: Node = snapshot.observer.get_ref()
	if not is_instance_valid(actor) or not is_instance_valid(observer): return
	if float(actor.get("health")) >= float(snapshot.hp): return
	observer._present_contact(receiver,aim,point,attack)

func _present_contact(receiver: Node, aim: Vector2, point: Vector2, attack: String) -> void:
	_observe()
	if float(_profile.boss_hit_gain) <= 0.0: return
	var shape := receiver.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape == null or shape.shape == null: return
	var direction := aim.normalized() if aim.length_squared() > 0.001 else Vector2.RIGHT
	var local_direction := shape.to_local(shape.global_position+direction)
	var surface := shape.to_local(point)
	if shape.shape is CircleShape2D:
		surface = -local_direction.normalized()*shape.shape.radius
	else:
		var rect := shape.shape.get_rect()
		surface = surface.clamp(rect.position,rect.end)
		if absf(local_direction.x) >= absf(local_direction.y):
			surface.x = rect.position.x if local_direction.x > 0.0 else rect.end.x
		else: surface.y = rect.position.y if local_direction.y > 0.0 else rect.end.y
	var at := shape.to_global(surface)
	# Upgrade this loss's existing finite cue instead of stacking another hit flash.
	var cue: Node2D = _last_hit if _last_hit_serial == _loss_serial and is_instance_valid(_last_hit) and not _last_hit.is_queued_for_deletion() else null
	if cue == null:
		var parent: Node = boss if boss.has_node("Boss") or "drones" in boss else boss.get_parent()
		cue = FX.spawn(parent,at,"boss_hit",Vector2.ONE*float(_profile.boss_radius))
	if cue == null: return
	var step := 3 if attack in ["ATTACK3","CHARGED_ATTACK","UNBOUNDED_COUNTER"] else (2 if attack == "ATTACK2" else 1)
	var role: String = boss.get_script().resource_path.get_file().get_basename()
	cue.upgrade_boss_contact(shape,at,direction,step,role)
	_last_hit = null
	last_contact = cue
	last_position = at
	counts.boss_contact += 1

extends Node
class_name HitFeedback

# Hollow Knight-style attack feedback (see "Hollow Knight VFX Analysis", group A):
#   A1 Hit-stop (freeze frames)      A3 Screen shake scaled to damage
#   A2 Hit flash (enemies already flash on receive_hit)
#   A4 Two-way knockback (enemy recoil + attacker recoil are handled in NailCombat/enemies)
#   A5 Impact burst (sparks + slash flash at the contact point)
# Attach as a child of NailCombat; it listens to hit_confirmed.

const CUE := preload("res://scenes/vfx/transient_cue.gd")
const WORLD_STYLE := preload("res://assets/vfx/world/polished_world.tres")
const STYLE := preload("res://assets/vfx/sam/hollow_knight_style.tres")
const FLASH_SHADER := preload("res://scenes/vfx/hit_flash.gdshader")
const IMPACT := preload("res://scenes/combat/nail/flow_impact.gd")

const FRAME_SEC := 1.0 / 60.0
const FROZEN_SCALE := 0.02
const MAX_HITSTOP_SEC := 0.12
const IMPACT_POOL_SIZE := 6

var combat: Node
var _stop_until_ms := 0
var _frozen := false
var _saved_time_scale := 1.0
var _applied_time_scale := 0.02
var _stop_started_ms := 0
var _flashes: Array[Dictionary] = []
var _flash_mat_pool: Array[ShaderMaterial] = []
var _hit_serial := 0
var _impact_pool: Array[MeshInstance2D] = []
var _pool_cursor := 0
var _death_seen: Array[int] = []

func _ready() -> void:
	combat = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if combat != null and combat.has_signal("hit_confirmed"):
		combat.connect("hit_confirmed", _on_hit_confirmed)
	_init_pool()
	set_process(false)

func _init_pool() -> void:
	for i in range(IMPACT_POOL_SIZE):
		var fx := _create_pooled_impact()
		add_child(fx)
		_impact_pool.append(fx)

func _create_pooled_impact() -> MeshInstance2D:
	var fx := MeshInstance2D.new()
	fx.set_script(IMPACT)
	fx.pooled = true
	fx.ray_count = 0
	fx.init_resources()
	fx.visible = false
	fx.set_process(false)
	fx.name = "SamHitBurst"
	fx.add_to_group("sam_hit_bursts")
	return fx

func _exit_tree() -> void:
	_release()
	_clear_flashes()
	for fx in _impact_pool:
		if is_instance_valid(fx):
			if fx.get_parent() == null:
				fx.free()
			else:
				fx.queue_free()
	_impact_pool.clear()

func _process(_dt: float) -> void:
	if _frozen and (get_tree().paused or Time.get_ticks_msec() >= _stop_until_ms):
		_release()
	var now := Time.get_ticks_msec()
	for i in range(_flashes.size() - 1, -1, -1):
		var entry: Dictionary = _flashes[i]
		if not is_instance_valid(entry.node):
			_flash_mat_pool.append(entry.ink)
			_flashes.remove_at(i)
			continue
		var node: CanvasItem = entry.node
		var phase := float(now - int(entry.started)) / maxf(STYLE.flash_duration * 1000.0, 1.0)
		if phase >= 1.0:
			if node.material == entry.ink: node.material = entry.previous
			_flash_mat_pool.append(entry.ink)
			_flashes.remove_at(i)
		else:
			entry.ink.set_shader_parameter("white_flash", STYLE.flash_gain * (1.0 - smoothstep(0.45, 1.0, phase)))
	if not _frozen and _flashes.is_empty():
		set_process(false)

func _clear_flashes() -> void:
	for entry in _flashes:
		if is_instance_valid(entry.node) and entry.node.material == entry.ink:
			entry.node.material = entry.previous
		_flash_mat_pool.append(entry.ink)
	_flashes.clear()

func reset_feedback() -> void:
	# A discontinuity must not carry a contact flash or hit-stop into the next life/room.
	_release()
	_clear_flashes()
	set_process(false)
	for fx in _impact_pool:
		if is_instance_valid(fx): fx.cancel()
	_death_seen.clear()

func _release() -> void:
	if _frozen:
		_frozen = false
		# Restore only our own change; do not overwrite another system's slow motion.
		if is_equal_approx(Engine.time_scale, _applied_time_scale):
			Engine.time_scale = _saved_time_scale

func _on_hit_confirmed(receiver: Node, direction: Vector2) -> void:
	var target := receiver
	while target != null and not target.is_in_group("enemies"):
		target = target.get_parent()
	if target == null:
		return
	var boss_specific := not preload("res://scenes/vfx/boss_feedback.gd").capture_contact(receiver).is_empty()
	var state_name := str(combat.get("current_state_name"))
	var heavy := state_name in ["ATTACK3", "CHARGED_ATTACK"]
	var rays := 3 if heavy else (2 if state_name == "ATTACK2" else 1)
	_hit_stop(STYLE.heavy_hitstop if heavy else STYLE.normal_hitstop)
	if not boss_specific: _flash_enemy(target)
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", STYLE.heavy_shake if heavy else STYLE.normal_shake, 0.10 if heavy else 0.065, direction)
	if not boss_specific:
		_spawn_impact(_contact_point(receiver), direction, 88.0 if heavy else 72.0, rays,
			state_name == "CHARGED_ATTACK", _hit_serial, combat.slash.active_weapon == 1)
	_hit_serial += 1
	if WORLD_STYLE.death_enabled and not target.has_node("BossVFX") and _is_killed(receiver) and not _death_seen.has(target.get_instance_id()):
		_death_seen.append(target.get_instance_id())
		if _death_seen.size() > 64: _death_seen.pop_front()
		var cue := CUE.spawn(get_tree().current_scene, target.global_position, "death", direction)
		var sprites := target.find_children("*", "AnimatedSprite2D", true, false)
		if target.is_queued_for_deletion() and not sprites.is_empty(): cue.take_snapshot(sprites[0])

func _flash_enemy(target: Node) -> void:
	if STYLE.flash_gain <= 0.0: return
	var items := target.find_children("*", "AnimatedSprite2D", true, false)
	var visual: CanvasItem = items[0] if not items.is_empty() else target.get_node_or_null("Visuals")
	if visual == null: return
	for entry in _flashes:
		if entry.node == visual:
			entry.started = Time.get_ticks_msec()
			entry.ink.set_shader_parameter("white_flash", STYLE.flash_gain)
			return
	var ink: ShaderMaterial = _flash_mat_pool.pop_back() if not _flash_mat_pool.is_empty() else null
	if ink == null:
		ink = ShaderMaterial.new()
		ink.shader = FLASH_SHADER
	ink.set_shader_parameter("white_flash", STYLE.flash_gain)
	_flashes.append({"node": visual, "previous": visual.material, "ink": ink, "started": Time.get_ticks_msec()})
	visual.material = ink
	set_process(true)

func _is_killed(receiver: Node) -> bool:
	var target: Node = receiver.get_parent() if receiver != null else null
	if target == null:
		return false
	if "health" in target:
		return int(target.get("health")) <= 0
	if "_hits_remaining" in target:
		return int(target.get("_hits_remaining")) <= 0
	return false

func _contact_point(receiver: Node) -> Vector2:
	if receiver is Node2D:
		var shape := receiver.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape != null and shape.shape != null:
			var local := shape.to_local(combat.slash.global_position)
			if shape.shape is CircleShape2D:
				var axis: Vector2 = local.normalized() if local != Vector2.ZERO else -combat.direction
				return shape.to_global(axis * shape.shape.radius)
			var rect := shape.shape.get_rect()
			var surface := local.clamp(rect.position, rect.end)
			if rect.has_point(local):
				var direction: Vector2 = combat.direction
				if absf(direction.x) > 0.5:
					surface.x = rect.position.x if direction.x > 0.0 else rect.end.x
				else:
					surface.y = rect.position.y if direction.y > 0.0 else rect.end.y
			return shape.to_global(surface)
		return receiver.global_position
	return (combat as Node2D).global_position

func _hit_stop(seconds: float) -> void:
	if not STYLE.hitstop_enabled or seconds <= 0.0 or get_tree().paused: return
	var now := Time.get_ticks_msec()
	if not _frozen:
		_saved_time_scale = Engine.time_scale
		_applied_time_scale = maxf(0.001, _saved_time_scale * FROZEN_SCALE)
		_stop_started_ms = now
		_frozen = true
		Engine.time_scale = _applied_time_scale
	_stop_until_ms = mini(maxi(_stop_until_ms, now + int(seconds * 1000.0)), _stop_started_ms + int(MAX_HITSTOP_SEC * 1000.0))
	set_process(true)

func _spawn_impact(pos: Vector2, direction: Vector2, length: float, rays: int, charged: bool, variation: int, metal_hit: bool = false) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if _impact_pool.is_empty():
		_init_pool()
	var idx := _pool_cursor % _impact_pool.size()
	_pool_cursor += 1
	var fx := _impact_pool[idx]
	if not is_instance_valid(fx):
		fx = _create_pooled_impact()
		_impact_pool[idx] = fx
	if fx.get_parent() != scene:
		if fx.get_parent() != null:
			fx.get_parent().remove_child(fx)
		scene.add_child(fx)
	fx.setup(direction, length, rays, charged, variation, STYLE, metal_hit)
	fx.global_position = pos

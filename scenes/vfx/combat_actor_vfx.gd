extends Node2D
## Presentation adapter: reads real attack states; never changes AI, damage or timers.
const FX := preload("res://scenes/vfx/event_vfx.gd")
const PROFILE := preload("res://assets/vfx/world/polished_world.tres")
const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
static var _shared_add_mat: CanvasItemMaterial
var actor: Node2D
var role := ""
var profile: Resource
var windup := false
var active := false
var progress := 0.0
var aim := Vector2.RIGHT
var counts := {"hit":0,"defeat":0,"attack":0}
var _state_key := ""
var _entry_remaining := 0.01
var _was_active := false
var _had_draw := false
var _trail: Array[Vector2] = []
var _last := Vector2.ZERO
var _player_ref: Node
var _anchor_node: Node2D
var _anchor_resolved := false
var _const_map: Dictionary = {}

static func _get_shared_add_mat() -> CanvasItemMaterial:
	if _shared_add_mat == null:
		_shared_add_mat = CanvasItemMaterial.new()
		_shared_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_shared_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _shared_add_mat

static func attach(source: Node, actor_role := "") -> Node2D:
	if Engine.is_editor_hint() or not source is Node2D or source.is_queued_for_deletion(): return null
	var existing := source.get_node_or_null("CombatVFX") as Node2D
	if existing != null: return existing
	var node: Node2D = new()
	node.role = actor_role if not actor_role.is_empty() else source.get_script().resource_path.get_file().get_basename()
	node.name = "CombatVFX"
	source.add_child(node)
	return node

func _populate_const_map() -> void:
	_const_map.clear()
	if not is_instance_valid(actor):
		return
	var s := actor.get_script() as Script
	while s != null:
		for k in s.get_script_constant_map():
			if not _const_map.has(k):
				_const_map[k] = s.get_script_constant_map()[k]
		s = s.get_base_script()

func _ready() -> void:
	actor = get_parent() as Node2D
	profile = PROFILE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 8
	material = _get_shared_add_mat()
	_populate_const_map()
	_last = anchor()

func anchor() -> Vector2:
	if not _anchor_resolved and is_instance_valid(actor):
		_anchor_resolved = true
		for path in ["Boss/Hurtbox/CollisionShape2D","Hurtbox/CollisionShape2D"]:
			var shape := actor.get_node_or_null(path) as Node2D
			if shape != null:
				_anchor_node = shape
				break
	if is_instance_valid(_anchor_node):
		return _anchor_node.global_position
	return actor.global_position+Vector2(0,-12)

func small() -> bool:
	return role in ["scrap_mite","patrol_eye","security_crawler"]

func accepted_hit(direction: Vector2, point: Vector2, lethal: bool) -> void:
	# Called only after the small enemy accepted health loss, before queue_free.
	var at := anchor()
	if point.is_finite() and point.distance_to(at) <= 42.0: at = point
	var size := 28.0*float(profile.enemy_vfx_size)
	var kind := "enemy_defeat" if lethal else "enemy_hit"
	if FX.spawn(actor.get_parent(), at, kind, Vector2.ONE*size, direction, role) != null:
		counts["defeat" if lethal else "hit"] += 1

func _state_name(enum_name: String, property: String) -> String:
	if _const_map.is_empty():
		_populate_const_map()
	var values: Dictionary = _const_map.get(enum_name,{})
	return str(values.find_key(int(actor.get(property))))

func sample() -> Dictionary:
	var state := ""
	var remaining := 0.0
	var duration := 0.0
	var charge := false
	var strike := false
	aim = Vector2.RIGHT
	match role:
		"patrol_eye", "security_crawler":
			state = _state_name("State","_state")
			charge = state == "WINDUP"; strike = state == "DASH"
			remaining = float(actor.get("_windup_left" if role == "patrol_eye" else "_state_time_left"))
			duration = float(actor.get("windup_duration"))
			if role == "patrol_eye":
				aim = (actor.get("_dash_target")-actor.get("_launch_point")).normalized()
			else: aim = Vector2(float(actor.get("_dash_direction")),0)
		"m8":
			state = _state_name("State","state")
			charge = state.ends_with("WINDUP") or state == "P2_NOVA_CHARGE"
			strike = state in ["P1_SLAM_IMPACT","P1_CHARGE_RUN","P1_LEAP_AIR","P2_BARRAGE_FIRE","P2_METEOR_DROP","P2_STAMPEDE_1","P2_STAMPEDE_2","P2_NOVA_BURST"]
			remaining = float(actor.get("state_timer")); duration = float(actor.get("state_duration"))
			aim.x = float(actor.get("facing"))
		"m7_boss_room":
			state = _state_name("Stage","_stage")
			charge = state == "CHARGE"; strike = state == "ACTIVE"
			duration = float(actor.get("_duration")); remaining = duration-float(actor.get("_elapsed"))
			var player = actor.get("_sam")
			if is_instance_valid(player): aim.x = signf(player.global_position.x-anchor().x)
		"drone":
			state = _state_name("State","state")
			charge = state == "CHARGE"; strike = state == "FIRE"
			duration = float(actor.get("duration")); remaining = duration-float(actor.get("time"))
			aim.x = float(actor.get("direction"))
		"neo_hornet_boss":
			state = _state_name("State","state")
			charge = state.ends_with("WINDUP") or state == "AIR_DIVE_HOVER"
			strike = state in ["GROUND_DASH_ACTIVE","AIR_DIVE_ACTIVE","THROW_OUT","STORM_ACTIVE","BARB_DEPLOY"]
			remaining = float(actor.get("_state_timer")); aim.x = float(actor.get("facing"))
		"boss_iphone6":
			var phase := _state_name("Phase","current_phase")
			var sub := int(actor.get("sub_state"))
			state = phase+str(sub)+str(actor.get("is_charging_big"))
			charge = (sub == 0 and phase in ["PHASE1_SLIDE","PHASE3_BENDGATE"]) or bool(actor.get("is_charging_big"))
			strike = sub == 1 and phase in ["PHASE1_SLIDE","PHASE3_BENDGATE"]
			remaining = float(actor.get("state_timer")); aim.x = float(actor.get("facing"))
	if state != _state_key:
		_state_key = state; _entry_remaining = maxf(remaining,0.01)
	if duration <= 0.0: duration = _entry_remaining
	return {"windup":charge,"active":strike,"progress":clampf(1.0-remaining/maxf(duration,0.01),0,1)}

func _process(_dt: float) -> void:
	var alive := is_instance_valid(actor) and not actor.is_queued_for_deletion() and actor.is_visible_in_tree()
	if alive and "health" in actor: alive = float(actor.get("health")) > 0.0
	if alive and "_hits_remaining" in actor: alive = int(actor.get("_hits_remaining")) > 0
	if alive and "ai_enabled" in actor: alive = bool(actor.get("ai_enabled"))
	if alive and "_intro_playing" in actor: alive = not bool(actor.get("_intro_playing"))
	if alive and "_intro_active" in actor: alive = not bool(actor.get("_intro_active"))
	if alive and role == "boss_iphone6": alive = float(actor.get("stunned_timer")) <= 0.0
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player")
	if alive and is_instance_valid(_player_ref) and _player_ref.get("is_dead") == true: alive = false
	if not alive:
		windup = false; active = false; _was_active = false; _trail.clear(); _state_key = ""
		if _had_draw:
			_had_draw = false
			queue_redraw()
		return
	var data := sample()
	windup = data.windup; active = data.active; progress = data.progress
	var at := anchor()
	if at.distance_squared_to(_last) > 220.0 * 220.0: _trail.clear()
	if active:
		if not _was_active:
			var kind := "enemy_attack" if small() else "boss_attack"
			var owner_node: Node = actor if actor.has_node("Boss") else actor.get_parent()
			if FX.spawn(owner_node,at,kind,Vector2(32,24) if small() else Vector2(70,44),aim,role) != null: counts.attack += 1
		if _trail.is_empty() or _trail.back().distance_squared_to(at) > 4.0: _trail.append(at)
		while _trail.size() > 7: _trail.pop_front()
	elif not _trail.is_empty(): _trail.clear()
	_last = at; _was_active = active
	var needs_draw := windup or (active and _trail.size() > 1)
	if needs_draw or _had_draw:
		_had_draw = needs_draw
		queue_redraw()

func _draw() -> void:
	if not is_instance_valid(actor): return
	var strength := float(profile.enemy_attack_gain if small() else profile.boss_attack_gain)
	if strength <= 0.0: return
	var at := to_local(anchor())
	var size := float(profile.enemy_vfx_size) if small() else clampf(float(profile.boss_radius)/64.0,0.6,1.6)
	if windup:
		var axis := aim if aim.length_squared() > 0.01 else Vector2.RIGHT
		var reach := (28.0 if small() else 46.0)*size
		var tip := at + axis * reach
		ART.draw_optical_flare(self, tip, Vector2(64.0, 28.0) * size * (0.65 + 0.55 * progress), axis.angle(), Color(0.45, 0.92, 1.0), strength * (0.38 + 0.55 * progress))
		ART.draw_parry_star(self, tip, (34.0 if small() else 52.0) * size * (0.55 + 0.55 * progress), axis.angle(), Color(0.75, 0.97, 1.0), strength * (0.42 + 0.55 * progress))
		ART.draw_motion_frame(self, tip, axis, 38.0 * size, 30.0 * size, 1, mini(3, int(progress * 4.0)), Color(0.58, 0.94, 1.0), strength * progress * 0.72)
	if active and _trail.size() > 1:
		for i in range(1,_trail.size()):
			var fade := float(i)/float(_trail.size())
			var a := to_local(_trail[i-1]); var b := to_local(_trail[i])
			ART.draw_energy_beam(self, a, b, (18.0 if small() else 28.0) * size * fade, Color(0.48, 0.92, 1.0), strength * fade * 0.78)
		var head_pt := to_local(_trail[_trail.size() - 1])
		var wake_dir := (head_pt - to_local(_trail[maxi(0, _trail.size() - 2)])).normalized()
		if wake_dir.length_squared() > 0.01:
			ART.draw_approved_cell(self, head_pt, wake_dir, 64.0 * size, 36.0 * size, 5, Color(0.68, 0.96, 1.0), strength * 0.65)

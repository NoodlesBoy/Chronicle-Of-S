extends Node2D
## Textured & GPUParticles2D Combat, V1.7 Monster & Boss Cinema VFX Controller for Map 1:
## - Sam Wall/Floor Metallic Slash Clink: Kenney GPUParticles2D sparks + painted muzzle blast
## - Sam Ground Slash Wake: Painted cel-shaded floor dust wave (medusam_motion_frames.png)
## - Sam Perfect Parry: Painted parry_katana_flare_512 + emp_shock_ring_512 + chromatic shockwave
## - Sam Double Jump: Painted cyan thrust + anamorphic boot flare
## - VoltMantis: Painted taopunk_lightning_arc_512 + 48-frame cyber_arc claw discharge
## - PatrolBot: Kenney light_02 volumetric floor scanner spotlight + low-HP GPUParticles2D smoke
## - PhantomMoth: Soft GPUParticles2D bioluminescent violet spores
## - Neo Hornet S-Pen: Textured Line2D energy ribbon + Boss Defeat Nine Sols Contrast Pop

const STYLE_TYPE := preload("res://scenes/vfx/map1_ultra/map1_ultra_style.gd")
const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

var style: STYLE_TYPE
var screen_fx: Node
var _room: Node2D
var _room_id := ""
var _actor: Node2D
var _clock := 0.0
var _ray := PhysicsRayQueryParameters2D.new()

var _transients: Array[Dictionary] = []
var _decorated_bots: Dictionary = {}
var _tracked_enemies: Dictionary = {}
var _neo_pen_line: Line2D
var _neo_pen_pts: PackedVector2Array = PackedVector2Array()
var _boss_popped := false
var _had_combat_draw := false


func _ready() -> void:
	z_index = 8
	material = ART.additive_material()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ray.collision_mask = 1
	_ray.collide_with_areas = false


func bind(room: Node2D, room_id: String, actor: Node2D, ultra_style: Resource, pulse_director: Node) -> void:
	_room = room
	_room_id = room_id
	_actor = actor
	style = ultra_style as STYLE_TYPE
	screen_fx = pulse_director
	_clock = 0.0
	_transients.clear()
	_decorated_bots.clear()
	_tracked_enemies.clear()
	_neo_pen_pts.clear()
	_boss_popped = false

	if room_id == "Hanoi_R05":
		_neo_pen_line = Line2D.new()
		_neo_pen_line.width = 22.0
		_neo_pen_line.texture = ART.energy_ribbon()
		_neo_pen_line.texture_mode = Line2D.LINE_TEXTURE_STRETCH
		_neo_pen_line.material = ART.additive_material()
		var wc := Curve.new()
		wc.add_point(Vector2(0.0, 0.05))
		wc.add_point(Vector2(0.65, 0.72))
		wc.add_point(Vector2(1.0, 1.0))
		_neo_pen_line.width_curve = wc
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		grad.colors = PackedColorArray([Color(1.0, 0.36, 0.68, 0.0), Color(0.48, 0.92, 1.0, 0.72), Color(0.94, 0.99, 1.0, 0.95)])
		_neo_pen_line.gradient = grad
		add_child(_neo_pen_line)

	if is_instance_valid(_actor):
		if _actor.has_signal("jump_started") and not _actor.is_connected("jump_started", _on_jump_started):
			_actor.connect("jump_started", _on_jump_started)
		var combat := _actor.get_node_or_null("Combat")
		if combat != null:
			if combat.has_signal("attack_started") and not combat.is_connected("attack_started", _on_attack_started):
				combat.connect("attack_started", _on_attack_started)
			if combat.has_signal("parry_succeeded") and not combat.is_connected("parry_succeeded", _on_parry_succeeded):
				combat.connect("parry_succeeded", _on_parry_succeeded)

	# Pre-decorate enemies already in the room during bind() (behind black fade) so
	# GPUParticles2D spore/smoke nodes aren't spawned on the first unpaused frame after NPC dialogue.
	if is_inside_tree() and style != null and style.enabled and style.monster_vfx_gain > 0.01:
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if node is Node2D and (room == null or room.is_ancestor_of(node)):
				var en := node as Node2D
				var sc := str(en.get_script().resource_path) if en.get_script() != null else ""
				_decorate_monster_if_needed(en, sc)


func _on_jump_started(is_air_jump: bool) -> void:
	if not is_air_jump or style == null or not style.enabled or not is_instance_valid(_actor):
		return
	var boot_pt := _actor.global_position + Vector2(0.0, 50.0)
	_transients.append({"kind": "air_jump", "pos": boot_pt, "dir": Vector2.DOWN, "age": 0.0, "life": 0.24})
	ART.spawn_spark_burst(self, boot_pt, Vector2.DOWN, 8, Color(0.52, 0.96, 1.0, 1.0), 0.75)


func _on_parry_succeeded(accurate: bool, source_pos: Vector2) -> void:
	if style == null or not style.enabled or style.parry_flare_gain <= 0.01 or not is_instance_valid(_actor):
		return
	var fdir := float(_actor.get("facing")) if "facing" in _actor else 1.0
	var origin := _actor.global_position.lerp(source_pos, 0.82) if source_pos != Vector2.ZERO else (_actor.global_position + Vector2(fdir * 38.0, -8.0))
	var mult := 1.12 if accurate else 0.82
	if is_instance_valid(screen_fx):
		screen_fx.trigger_wave(origin, 0.26, 0.52 * mult, 0.016 * style.parry_flare_gain, 0.008 * style.parry_flare_gain, 0.24 * style.parry_flare_gain, Color(0.58, 0.97, 1.0, 1.0))
	_transients.append({"kind": "parry", "pos": origin, "dir": Vector2.RIGHT, "age": 0.0, "life": 0.24, "scale": mult})
	ART.spawn_spark_burst(self, origin, Vector2(fdir, -0.6).normalized(), 14 if accurate else 8, Color(0.68, 0.98, 1.0, 1.0), mult)


func _on_attack_started(direction: Vector2, _alt: bool) -> void:
	if style == null or not style.enabled or not is_instance_valid(_actor) or not is_inside_tree():
		return
	var apos := _actor.global_position
	var sdir := direction.normalized() if direction.length_squared() > 0.01 else Vector2(float(_actor.get("facing")), 0.0)

	# Wall/Floor metallic clink using real GPUParticles2D sparks + painted muzzle blast
	if style.slash_wall_sparks_gain > 0.01:
		_ray.from = apos
		_ray.to = apos + sdir * 70.0 + Vector2(0.0, 12.0 if absf(sdir.x) > 0.5 else 0.0)
		var hit := get_world_2d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty():
			var hpt: Vector2 = hit["position"]
			var hnorm: Vector2 = hit["normal"]
			ART.spawn_spark_burst(self, hpt, hnorm, 12, Color(1.0, 0.80, 0.34, 1.0), 0.92 * style.slash_wall_sparks_gain)
			_transients.append({"kind": "wall_clink", "pos": hpt, "dir": hnorm, "age": 0.0, "life": 0.22, "scale": 1.0})

	# Grounded horizontal slash painted floor dust wave
	var grounded := bool(_actor.call("is_on_floor")) if _actor.has_method("is_on_floor") else false
	if grounded and absf(sdir.x) > 0.5 and style.ground_slash_wake_gain > 0.01:
		var combat := _actor.get_node_or_null("Combat")
		var st_name := str(combat.get("current_state_name")) if combat != null else "ATTACK1"
		var sc := 1.32 if st_name in ["ATTACK3", "CHARGED_ATTACK"] else 0.95
		_transients.append({"kind": "slash_wake", "pos": apos + Vector2(sdir.x * 36.0, 48.0), "dir": Vector2(signf(sdir.x), 0.0), "age": 0.0, "life": 0.24, "scale": sc})


func _decorate_monster_if_needed(en: Node2D, sc_path: String) -> void:
	var iid := en.get_instance_id()
	if _decorated_bots.has(iid):
		# Update PatrolBot low-HP smoke dynamically
		if sc_path.ends_with("patrol_bot.gd"):
			var entry: Dictionary = _decorated_bots[iid]
			var smoke: GPUParticles2D = entry.get("smoke")
			var light_sp: Sprite2D = entry.get("cone")
			if is_instance_valid(smoke):
				var hp_left := int(en.get("_hits_remaining")) if "_hits_remaining" in en else 3
				smoke.emitting = (hp_left == 1 and style.monster_vfx_gain > 0.01)
			if is_instance_valid(light_sp):
				var pdir := float(en.get("_direction")) if "_direction" in en else 1.0
				light_sp.position = Vector2(pdir * 46.0, 8.0)
				light_sp.rotation = -PI * 0.5 if pdir > 0.0 else PI * 0.5
		return

	if sc_path.ends_with("patrol_bot.gd"):
		var cone := Sprite2D.new()
		cone.texture = ART.kenney_light_cone()
		cone.modulate = Color(0.38, 0.92, 1.0, 0.24 * style.monster_vfx_gain)
		cone.scale = Vector2(0.18, 0.26)
		cone.material = ART.additive_material()
		en.add_child(cone)
		var smoke := ART.create_mist_emitter(10, Vector2(8.0, 6.0), Vector2(0.0, -34.0), 0.75, Color(0.76, 0.84, 0.90, 0.30), Vector2(0.09, 0.18), false)
		smoke.position = Vector2(0.0, -12.0)
		smoke.emitting = false
		en.add_child(smoke)
		_decorated_bots[iid] = {"cone": cone, "smoke": smoke}

	elif sc_path.ends_with("phantom_moth.gd"):
		var spores := GPUParticles2D.new()
		spores.amount = 10
		spores.lifetime = 1.4
		spores.texture = ART.kenney_magic()
		spores.material = ART.additive_material()
		var spm := ParticleProcessMaterial.new()
		spm.particle_flag_disable_z = true
		spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		spm.emission_sphere_radius = 16.0
		spm.direction = Vector3(0.0, 1.0, 0.0)
		spm.spread = 45.0
		spm.initial_velocity_min = 10.0
		spm.initial_velocity_max = 26.0
		spm.scale_min = 0.045
		spm.scale_max = 0.09
		spm.color_ramp = ART.build_color_ramp(
			PackedColorArray([Color(0.84, 0.52, 1.0, 0.0), Color(0.86, 0.62, 1.0, 0.62 * style.monster_vfx_gain), Color(0.48, 0.90, 1.0, 0.0)]),
			PackedFloat32Array([0.0, 0.4, 1.0])
		)
		spores.process_material = spm
		en.add_child(spores)
		_decorated_bots[iid] = {"spores": spores}


func _process(dt: float) -> void:
	if style == null or not style.enabled or not is_instance_valid(_room):
		return
	_clock += dt

	for i in range(_transients.size() - 1, -1, -1):
		var tr: Dictionary = _transients[i]
		tr["age"] = float(tr["age"]) + dt
		if float(tr["age"]) >= float(tr["life"]):
			_transients.remove_at(i)

	var has_active_mantis := false
	# Track live V1.7 monsters & spawn painted EMP shock ring on defeat
	if is_inside_tree() and style.monster_vfx_gain > 0.01:
		var live_ids: Dictionary = {}
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if not (node is Node2D):
				continue
			var en := node as Node2D
			var iid := en.get_instance_id()
			live_ids[iid] = true
			var sc := str(en.get_script().resource_path) if en.get_script() != null else ""
			_decorate_monster_if_needed(en, sc)
			if sc.ends_with("volt_mantis.gd") and "_state" in en and int(en.get("_state")) in [1, 2]:
				has_active_mantis = true
			var hp_val := int(en.get("health")) if "health" in en else (int(en.get("_hits_remaining")) if "_hits_remaining" in en else 2)
			_tracked_enemies[iid] = {"pos": en.global_position, "hp": hp_val}

		var removed: Array = []
		for old_id in _tracked_enemies.keys():
			if not live_ids.has(old_id):
				var rec: Dictionary = _tracked_enemies[old_id]
				if int(rec["hp"]) <= 1:
					var dpos: Vector2 = rec["pos"]
					_transients.append({"kind": "emp_death", "pos": dpos, "dir": Vector2.RIGHT, "age": 0.0, "life": 0.28, "scale": 1.0})
					ART.spawn_spark_burst(self, dpos, Vector2.UP, 10, Color(0.52, 0.95, 1.0, 1.0), 0.85)
				removed.append(old_id)
		for rid in removed:
			_tracked_enemies.erase(rid)
			_decorated_bots.erase(rid)

	# Boss Cinema: Neo S-Pen Line2D Ribbon & Boss Defeat Contrast Pop
	if style.boss_cinema_gain > 0.01:
		if _room_id == "Hanoi_MiniBoss1" and not _boss_popped and "won" in _room and bool(_room.get("won")):
			_boss_popped = true
			_trigger_lethal_finish(Vector2(640.0, 420.0))
		elif _room_id == "Hanoi_R03_HTC" and not _boss_popped:
			var m7_hp := int(_room.get("health")) if "health" in _room else 1
			if m7_hp <= 0:
				_boss_popped = true
				var ox := float(_room.get("_origin")) if "_origin" in _room else 2040.0
				_trigger_lethal_finish(Vector2(ox, 520.0))
		elif _room_id == "Hanoi_R05":
			var neo := _room.find_child("*Neo*", true, false) as Node2D
			if is_instance_valid(neo):
				var pen_on := bool(neo.get("_pen_active")) if "_pen_active" in neo else false
				var nstate := int(neo.get("state")) if "state" in neo else 0
				if pen_on and "_pen_pos" in neo:
					_neo_pen_pts.append(neo.get("_pen_pos") as Vector2)
					if _neo_pen_pts.size() > 12:
						_neo_pen_pts.remove_at(0)
				elif nstate == 18:
					var sang := _clock * 22.0
					_neo_pen_pts.append(neo.global_position + Vector2(cos(sang), sin(sang)) * 125.0)
					if _neo_pen_pts.size() > 14:
						_neo_pen_pts.remove_at(0)
				elif not _neo_pen_pts.is_empty():
					_neo_pen_pts.remove_at(0)
				if is_instance_valid(_neo_pen_line):
					_neo_pen_line.points = _neo_pen_pts
				if not _boss_popped and _clock > 0.5 and "health" in neo and int(neo.get("health")) <= 0:
					_boss_popped = true
					_trigger_lethal_finish(neo.global_position)

	var needs_draw := not _transients.is_empty() or has_active_mantis
	if not OS.has_feature("web") or needs_draw or _had_combat_draw:
		_had_combat_draw = needs_draw
		queue_redraw()


func _trigger_lethal_finish(pos: Vector2) -> void:
	if is_instance_valid(screen_fx):
		screen_fx.trigger_contrast_pop(pos, 0.22, style.boss_cinema_gain)
		screen_fx.trigger_wave(pos, 0.36, 0.96, 0.020, 0.011, 0.78 * style.boss_cinema_gain, Color(0.68, 0.98, 1.0, 1.0))
	_transients.append({"kind": "lethal_finish", "pos": pos, "dir": Vector2.RIGHT, "age": 0.0, "life": 0.30, "scale": 1.6})
	ART.spawn_spark_burst(self, pos, Vector2.UP, 22, Color(0.75, 0.99, 1.0, 1.0), 1.45)


func _draw() -> void:
	if style == null or not style.enabled:
		return

	# VoltMantis live painted claw lightning during windup/dash
	if is_inside_tree() and style.monster_vfx_gain > 0.01:
		var frame := int(_clock * 28.0)
		for node in get_tree().get_nodes_in_group(&"enemies"):
			if not (node is Node2D) or not node.is_visible_in_tree():
				continue
			var en := node as Node2D
			var sc := str(en.get_script().resource_path) if en.get_script() != null else ""
			if sc.ends_with("volt_mantis.gd"):
				var vst := int(en.get("_state")) if "_state" in en else 0
				if vst == 1 or vst == 2:
					var ddir := float(en.get("_dash_direction")) if "_dash_direction" in en else 1.0
					var p1 := en.global_position + Vector2(ddir * 22.0, -18.0)
					var p2 := en.global_position + Vector2(-ddir * 16.0, 12.0)
					ART.draw_painted_bolt(self, p1, p2, 28.0, Color(0.62, 0.96, 1.0), 0.92 * style.monster_vfx_gain, frame % 2 == 0)
					if vst == 2:
						ART.draw_approved_cell(self, en.global_position + Vector2(ddir * 18.0, 0.0), Vector2(ddir, 0.0), 76.0, 42.0, 5, Color(0.58, 0.96, 1.0), 0.78 * style.monster_vfx_gain)

	# Render active painted transients (Parry, Wall Clink, Ground Slash Wake, Air Jump, EMP Death, Boss Lethal Finish)
	for tr in _transients:
		var kind := str(tr["kind"])
		var pos: Vector2 = tr["pos"]
		var dir: Vector2 = tr["dir"]
		var t := float(tr["age"]) / float(tr["life"])
		var fade := 1.0 - smoothstep(0.15, 1.0, t)
		var sc := float(tr.get("scale", 1.0))

		match kind:
			"parry":
				ART.draw_emp_ring(self, pos, lerpf(16.0, 54.0, t) * sc, t * 2.2, Color(0.58, 0.97, 1.0), fade * 0.88 * style.parry_flare_gain)
				ART.draw_parry_star(self, pos, lerpf(64.0, 118.0, t) * sc, 0.14, Color(0.92, 1.0, 1.0), fade * 0.96 * style.parry_flare_gain)
			"wall_clink":
				ART.draw_muzzle_blast(self, pos, dir, 48.0 * (0.7 + t * 0.5), 38.0, Color(1.0, 0.84, 0.48), fade * 0.88 * style.slash_wall_sparks_gain)
				ART.draw_optical_flare(self, pos, Vector2(56.0, 26.0), dir.orthogonal().angle(), Color(1.0, 0.68, 0.30), fade * 0.72 * style.slash_wall_sparks_gain)
			"slash_wake":
				var frame_idx := mini(3, int(t * 4.0))
				ART.draw_motion_frame(self, pos + dir * (t * 46.0 * sc), dir, 96.0 * sc, 48.0 * sc, 0, frame_idx, Color(0.76, 0.94, 1.0), fade * 0.58 * style.ground_slash_wake_gain)
			"air_jump":
				ART.draw_approved_cell(self, pos, Vector2.DOWN, 68.0, 44.0, 5, Color(0.58, 0.96, 1.0), fade * 0.82)
				ART.draw_optical_flare(self, pos, Vector2(96.0, 28.0) * (0.65 + t * 0.6), 0.0, Color(0.55, 0.96, 1.0), fade * 0.78)
			"emp_death":
				ART.draw_emp_ring(self, pos, lerpf(14.0, 46.0, t), t * 3.0, Color(0.54, 0.95, 1.0), fade * 0.90 * style.monster_vfx_gain)
				ART.draw_parry_star(self, pos, 56.0 * (1.0 - t * 0.4), t * 1.2, Color(0.84, 0.98, 1.0), fade * 0.75 * style.monster_vfx_gain)
			"lethal_finish":
				ART.draw_parry_star(self, pos, lerpf(120.0, 280.0, t) * sc, -0.22, Color(0.95, 1.0, 1.0), fade * 0.98 * style.boss_cinema_gain)
				ART.draw_emp_ring(self, pos, lerpf(28.0, 110.0, t), t * 2.5, Color(0.62, 0.97, 1.0), fade * 0.88 * style.boss_cinema_gain)

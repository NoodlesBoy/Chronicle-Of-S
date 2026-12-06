extends Node2D

const IDLE := [
	preload("res://assets/bosses/m7_v2/idle_000.png"),
	preload("res://assets/bosses/m7_v2/idle_001.png"),
	preload("res://assets/bosses/m7_v2/idle_002.png"),
	preload("res://assets/bosses/m7_v2/idle_003.png"),
	preload("res://assets/bosses/m7_v2/idle_004.png"),
	preload("res://assets/bosses/m7_v2/idle_005.png"),
]
const WALK := [
	preload("res://assets/bosses/m7_v2/walk_000.png"),
	preload("res://assets/bosses/m7_v2/walk_001.png"),
	preload("res://assets/bosses/m7_v2/walk_002.png"),
	preload("res://assets/bosses/m7_v2/walk_003.png"),
	preload("res://assets/bosses/m7_v2/walk_004.png"),
	preload("res://assets/bosses/m7_v2/walk_005.png"),
]
const SLAM := [
	preload("res://assets/bosses/m7_v2/slam_000.png"),
	preload("res://assets/bosses/m7_v2/slam_001.png"),
	preload("res://assets/bosses/m7_v2/slam_002.png"),
	preload("res://assets/bosses/m7_v2/slam_003.png"),
	preload("res://assets/bosses/m7_v2/slam_004.png"),
	preload("res://assets/bosses/m7_v2/slam_005.png"),
]
const RAM := [
	preload("res://assets/bosses/m7_v2/ram_000.png"),
	preload("res://assets/bosses/m7_v2/ram_001.png"),
	preload("res://assets/bosses/m7_v2/ram_002.png"),
	preload("res://assets/bosses/m7_v2/ram_003.png"),
	preload("res://assets/bosses/m7_v2/ram_004.png"),
	preload("res://assets/bosses/m7_v2/ram_005.png"),
]
const TINT := preload("res://scenes/levels/htc_boss/scrap_tint.gdshader")
const BASE_SCALE := 1.0
const FOOT_OFFSET := Vector2(-270.0, -490.0)

var _sprite: Sprite2D
var _material := ShaderMaterial.new()
var _electric_charge := 0.0
var _pulse := 0.0
var _breath_clock := 0.0
var _facing_sign := -1.0
var _squash := Vector2.ONE
var _tilt := 0.0
var _bob := 0.0
var _prev_stage := 0
var _ram_ghosts: Array[Dictionary] = []
var _ghost_timer := 0.0
var _shatter_active := false
var _shatter_exploded := false
var _shatter_time := 0.0
var _shatter_flash := 0.0
var _shatter_shards: Array[Dictionary] = []
var _shatter_rings: Array[Dictionary] = []


func trigger_death_shatter() -> void:
	_shatter_active = true
	_shatter_exploded = false
	_shatter_time = 0.0
	_shatter_flash = 0.0
	_shatter_shards.clear()
	_shatter_rings.clear()
	_ram_ghosts.clear()


func reset_death_shatter() -> void:
	_shatter_active = false
	_shatter_exploded = false
	_shatter_time = 0.0
	_shatter_flash = 0.0
	_shatter_shards.clear()
	_shatter_rings.clear()
	if _sprite != null:
		_sprite.visible = true
		_sprite.modulate.a = 1.0


func is_shatter_active() -> bool:
	return _shatter_active and (not _shatter_exploded or not _shatter_shards.is_empty() or not _shatter_rings.is_empty() or _shatter_flash > 0.02)


func _spawn_shatter_debris() -> void:
	_shatter_exploded = true
	_shatter_flash = 1.0
	if _sprite != null:
		_sprite.visible = false
	var center := Vector2(0.0, -145.0)
	_shatter_rings.append({"pos": center, "r": 24.0, "max_r": 290.0, "t": 0.0, "life": 0.42, "col": Color(1.0, 0.86, 0.55, 0.95), "w": 8.0})
	_shatter_rings.append({"pos": center, "r": 12.0, "max_r": 210.0, "t": 0.0, "life": 0.30, "col": Color(0.75, 0.94, 1.0, 0.90), "w": 5.0})

	var palette := [
		Color("#cfd8e2"), # brushed silver highlight
		Color("#9aa5b1"), # silver-gray midtone
		Color("#687380"), # steel shadow
		Color("#343b45"), # dark mechanical joint
		Color("#4a8c52"), # belly PCB chip
		Color("#ff9b3d"), # glowing amber core ember
	]
	for i in range(44):
		var origin := Vector2(randf_range(-132.0, 132.0), randf_range(-255.0, -24.0))
		var out_dir := (origin - center)
		if out_dir.length_squared() < 16.0:
			out_dir = Vector2.from_angle(randf() * TAU)
		else:
			out_dir = out_dir.normalized()
		var speed := randf_range(260.0, 760.0)
		var vel := out_dir * speed + Vector2(randf_range(-120.0, 120.0), randf_range(-420.0, -120.0))
		var is_ember := i >= 32
		var col: Color
		if is_ember:
			col = palette[5] if (i % 2 == 0) else Color(1.0, 0.95, 0.78)
		elif i == 30 or i == 31:
			col = palette[4]
		else:
			col = palette[i % 4]
		var sz := randf_range(6.0, 12.0) if is_ember else randf_range(16.0, 38.0)
		var pts := PackedVector2Array()
		if is_ember:
			pts = PackedVector2Array([Vector2(-sz, 0), Vector2(0, -sz * 0.5), Vector2(sz, 0), Vector2(0, sz * 0.5)])
		else:
			var sides := randi_range(4, 6)
			for s in range(sides):
				var ang := float(s) / float(sides) * TAU + randf_range(-0.22, 0.22)
				var rad := sz * randf_range(0.55, 1.05)
				pts.append(Vector2(cos(ang) * rad, sin(ang) * rad * randf_range(0.65, 1.1)))
		_shatter_shards.append({
			"pos": origin,
			"vel": vel,
			"rot": randf() * TAU,
			"spin": randf_range(-13.0, 13.0),
			"pts": pts,
			"col": col,
			"ember": is_ember,
			"t": 0.0,
			"life": randf_range(0.75, 1.25) if is_ember else randf_range(1.15, 1.65),
		})


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.centered = false
	_sprite.offset = FOOT_OFFSET
	_sprite.scale = Vector2.ONE * BASE_SCALE
	_material.shader = TINT
	_sprite.material = _material
	_sprite.texture = IDLE[0]
	add_child(_sprite)


func animate(move: int, stage: int, elapsed: float, duration: float, facing_left: bool, flash: float, opening: bool, walking: bool = false, walk_clock: float = 0.0) -> void:
	var dt := maxf(get_process_delta_time(), 0.001)
	var dur := maxf(duration, 0.01)
	var ratio := clampf(elapsed / dur, 0.0, 1.0)
	_breath_clock += dt

	var idle_idx := int(floor(_breath_clock * 6.5)) % IDLE.size()
	var tex: Texture2D = IDLE[idle_idx]
	var target_squash := Vector2.ONE
	var target_tilt := 0.0
	var target_bob := 0.0
	var dir_sign := -1.0 if facing_left else 1.0

	match stage:
		0:
			tex = IDLE[idle_idx]
			var breath := sin(_breath_clock * 3.0)
			target_squash = Vector2(1.0 + 0.012 * breath, 1.0 - 0.015 * breath)
		1:
			if move == 0 or move == 3:
				# 6-frame SLAM windup: F0 crouch -> F1 lift -> F2 high overhead apex
				if ratio < 0.28:
					tex = SLAM[0]
				elif ratio < 0.62:
					tex = SLAM[1]
				else:
					tex = SLAM[2]
				target_squash = Vector2(1.0 - 0.04 * ratio, 1.0 + 0.05 * ratio)
				target_tilt = -0.04 * dir_sign * ratio
			elif move == 2:
				# 6-frame RAM windup: F0 low brace -> F1 explosive launch lunge
				tex = RAM[0] if ratio < 0.45 else RAM[1]
				target_squash = Vector2(1.0 + 0.06 * ratio, 1.0 - 0.07 * ratio)
				target_tilt = 0.05 * dir_sign * ratio
			else:
				# Electric focus charge: coiled F0 -> F1 lift vibration
				tex = SLAM[0] if ratio < 0.5 else SLAM[1]
				var vib := sin(elapsed * 26.0)
				target_squash = Vector2(1.0 + 0.03 * ratio + 0.012 * vib, 1.0 - 0.03 * ratio - 0.012 * vib)
		2:
			if move == 0 or move == 3:
				if _prev_stage != 2:
					_squash = Vector2(1.13, 0.87)
				# 6-frame SLAM active: F3 downward plunge -> F4 ground impact -> F5 recovery -> IDLE
				if elapsed < 0.08:
					tex = SLAM[3]
				elif elapsed < 0.24:
					tex = SLAM[4]
				elif elapsed < 0.40:
					tex = SLAM[5]
				else:
					tex = IDLE[idle_idx]
				target_tilt = 0.045 * dir_sign * maxf(0.0, 1.0 - elapsed * 3.5)
			elif move == 2:
				# 6-frame RAM active: smooth 4-frame full-speed charging stride loop (F2..F5)
				var ram_stride := 2 + (int(floor(elapsed * 14.0)) % 4)
				tex = RAM[ram_stride]
				target_squash = Vector2(1.06, 0.95)
				target_tilt = 0.055 * dir_sign
				_ghost_timer -= dt
				if _ghost_timer <= 0.0:
					_ghost_timer = 0.045
					_ram_ghosts.append({
						"pos": global_position,
						"tex": tex,
						"facing": dir_sign,
						"alpha": 0.34,
					})
					if _ram_ghosts.size() > 4:
						_ram_ghosts.pop_front()
		3:
			if not _shatter_active:
				trigger_death_shatter()
			_shatter_time += dt
			tex = SLAM[4]
			if not _shatter_exploded:
				var pre_ratio := clampf(_shatter_time / 0.32, 0.0, 1.0)
				flash = maxf(flash, pre_ratio)
				target_squash = Vector2(1.0 + 0.09 * pre_ratio, 1.0 - 0.07 * pre_ratio)
				if _shatter_time >= 0.32:
					_spawn_shatter_debris()
			else:
				_shatter_flash = maxf(0.0, _shatter_flash - dt * 3.8)
				var kept_shards: Array[Dictionary] = []
				for sh in _shatter_shards:
					sh["t"] = float(sh["t"]) + dt
					if float(sh["t"]) >= float(sh["life"]):
						continue
					var v: Vector2 = sh["vel"]
					v.y += (640.0 if bool(sh["ember"]) else 1120.0) * dt
					var p: Vector2 = sh["pos"] + v * dt
					if p.y > -4.0:
						p.y = -4.0
						if absf(v.y) > 45.0:
							v.y = -v.y * 0.42
							v.x *= 0.76
							sh["spin"] = float(sh["spin"]) * 0.72
						else:
							v.y = 0.0
							v.x *= 0.85
							sh["spin"] = 0.0
					sh["pos"] = p
					sh["vel"] = v
					sh["rot"] = float(sh["rot"]) + float(sh["spin"]) * dt
					kept_shards.append(sh)
				_shatter_shards = kept_shards
				var kept_rings: Array[Dictionary] = []
				for rg in _shatter_rings:
					rg["t"] = float(rg["t"]) + dt
					if float(rg["t"]) < float(rg["life"]):
						var k := float(rg["t"]) / float(rg["life"])
						rg["r"] = lerpf(16.0, float(rg["max_r"]), 1.0 - pow(1.0 - k, 3.0))
						kept_rings.append(rg)
				_shatter_rings = kept_rings

	# Whenever M7 is moving horizontally (except during RAM), ALWAYS play the 6-frame WALK cycle
	# so M7 never slides on the ground (including post-WAVE chase in stage 2).
	var is_ramming := (move == 2 and stage in [1, 2])
	if walking and not is_ramming and stage != 3:
		var stride_phase := walk_clock * 7.5
		var idx := int(floor(stride_phase)) % WALK.size()
		tex = WALK[idx]
		var is_lift := (idx == 2 or idx == 5)
		var is_stomp := (idx == 1 or idx == 4)
		target_bob = -4.5 if is_lift else (1.5 if is_stomp else 0.0)
		target_squash = Vector2(1.035, 0.96) if is_stomp else (Vector2(0.985, 1.02) if is_lift else Vector2.ONE)
		target_tilt = (0.025 if idx in [0, 2] else (-0.02 if idx in [3, 5] else 0.0)) * dir_sign

	_prev_stage = stage

	var kept_ghosts: Array[Dictionary] = []
	for g in _ram_ghosts:
		g["alpha"] = float(g["alpha"]) - dt * 2.4
		if float(g["alpha"]) > 0.02:
			kept_ghosts.append(g)
	_ram_ghosts = kept_ghosts

	_facing_sign = lerpf(_facing_sign, dir_sign, minf(1.0, dt * 16.0))
	if absf(_facing_sign) < 0.15:
		_facing_sign = 0.15 * dir_sign
	_squash = _squash.lerp(target_squash, minf(1.0, dt * 16.0))
	_tilt = lerpf(_tilt, target_tilt, minf(1.0, dt * 14.0))
	_bob = lerpf(_bob, target_bob, minf(1.0, dt * 16.0))

	if _sprite != null:
		_sprite.texture = tex
		_sprite.scale = Vector2(BASE_SCALE * _facing_sign * _squash.x, BASE_SCALE * _squash.y)
		_sprite.rotation = _tilt
		var shake_off := Vector2.ZERO
		if _shatter_active and not _shatter_exploded:
			shake_off = Vector2(sin(_shatter_time * 88.0) * 11.0, cos(_shatter_time * 71.0) * 5.0)
		_sprite.position = Vector2(0.0, _bob) + shake_off
		_sprite.modulate.a = 0.0 if _shatter_exploded else 1.0

	_electric_charge = ratio if move == 1 and stage == 1 else 0.0
	_pulse = elapsed
	_material.set_shader_parameter("flash", flash)
	_material.set_shader_parameter("opening", 1.0 if opening else 0.0)
	_material.set_shader_parameter("alarm", 0.5 + 0.5 * sin(elapsed * 29.0) if stage == 1 else 0.0)
	_material.set_shader_parameter("one_arm", 1.0 if move == 3 and stage in [1, 2] else 0.0)
	queue_redraw()


func punch_hand() -> Vector2:
	if _sprite == null:
		return global_position
	# Knuckle position in each painted wind-up pose. The sprite applies flip, tilt and squash.
	var knuckle := Vector2(160.0, -68.0)
	if _sprite.texture == SLAM[1]:
		knuckle = Vector2(70.0, -316.0)
	elif _sprite.texture == SLAM[2]:
		knuckle = Vector2(89.0, -343.0)
	return _sprite.to_global(knuckle)

func _draw() -> void:
	if not _shatter_exploded:
		var shadow_scale := clampf(1.0 + _bob * 0.015, 0.86, 1.06)
		draw_set_transform(Vector2(0, -2), 0, Vector2(shadow_scale, 0.15))
		draw_circle(Vector2.ZERO, 108.0, Color(0.01, 0.01, 0.02, 0.52), true, -1, true)
		draw_set_transform(Vector2.ZERO)

	for g in _ram_ghosts:
		var gtex: Texture2D = g["tex"]
		if gtex == null:
			continue
		var local_pos := to_local(g["pos"])
		var g_dir: float = float(g["facing"])
		draw_set_transform(local_pos, 0.0, Vector2(BASE_SCALE * g_dir, BASE_SCALE))
		draw_texture(gtex, FOOT_OFFSET, Color(0.55, 0.85, 1.0, float(g["alpha"])))
	draw_set_transform(Vector2.ZERO)

	if _shatter_flash > 0.01:
		var c := Vector2(0.0, -145.0)
		draw_circle(c, 185.0 * (1.15 - _shatter_flash * 0.35), Color(1.0, 0.82, 0.42, _shatter_flash * 0.38), true, -1, true)
		draw_circle(c, 92.0 * _shatter_flash, Color(1.0, 0.98, 0.92, _shatter_flash * 0.85), true, -1, true)

	for rg in _shatter_rings:
		var k := float(rg["t"]) / float(rg["life"])
		var col: Color = rg["col"]
		col.a *= (1.0 - k)
		draw_arc(rg["pos"], float(rg["r"]), 0.0, TAU, 40, col, maxf(1.5, float(rg["w"]) * (1.0 - k * 0.7)), true)

	for sh in _shatter_shards:
		var k := float(sh["t"]) / float(sh["life"])
		var a := clampf(1.0 - maxf(0.0, (k - 0.62) / 0.38), 0.0, 1.0)
		var col: Color = sh["col"]
		col.a = a
		draw_set_transform(sh["pos"], float(sh["rot"]), Vector2.ONE)
		var pts: PackedVector2Array = sh["pts"]
		draw_colored_polygon(pts, col)
		if not bool(sh["ember"]):
			var outline := PackedVector2Array(pts)
			outline.append(pts[0])
			draw_polyline(outline, Color(0.09, 0.11, 0.15, a), 2.0, true)
	draw_set_transform(Vector2.ZERO)

	if _electric_charge > 0.0 or (_shatter_active and not _shatter_exploded):
		var arc_strength := _electric_charge if _electric_charge > 0.0 else clampf(_shatter_time / 0.32, 0.3, 1.0)
		for side in [-1.0, 1.0]:
			var coil := Vector2(side * 103.0, -231.0)
			var arc := PackedVector2Array([coil + Vector2(-19, 0), coil + Vector2(-8, -11),
				coil + Vector2(1, 3 + sin(_pulse * 43.0) * 7), coil + Vector2(10, -9), coil + Vector2(19, 0)])
			draw_polyline(arc, Color("#75caff", arc_strength * 0.4), 6, true)
			draw_polyline(arc, Color("#e9f9ff", arc_strength), 1.5, true)

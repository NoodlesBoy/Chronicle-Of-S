extends Node2D
## Preview of the dash effects in the viewer, so the dash reads at a glance (the game VFX are the effects team's
## job, see docs/DASH_VFX.md; this only uses the same jet markers / jet strength they get).
##   - ground stripes scrolling back (faster during the dash)
##   - jet flames from JetThigh_* / JetHeel_* along their +X axis, length = jet strength, flickering
##   - afterimages: cyan copies of Sam left behind and drifting back
##   - speed lines, sparks where the boots skim the ground
## Driven by viewer/dash_viewer.gd through setup() / update_fx(). Toggle with E in the viewer.

const GROUND_Y := 600.0
const GROUND_X0 := 80.0
const GROUND_X1 := 1200.0
const SCREEN_W := 1280.0

@export var run_speed := 1270.0       # px/s on screen (run_v4 ground speed 1760 x Holder scale 0.72)
@export var dash_speed := 3400.0
@export var flame_length := 300.0
@export var ghost_interval := 0.03
@export var ghost_life := 0.24
@export var ghost_color := Color(0.4, 0.9, 1.0, 0.6)
@export var lines_per_sec := 70.0

var enabled := true
var rig: Node2D
var jet_nodes: Array[Marker2D] = []
var heel_nodes: Array[Marker2D] = []

var _scroll := 0.0
var _speed := 0.0
var _strength := 0.0
var _facing := 1.0
var _time := 0.0
var _ghost_timer := 0.0
var _ghosts: Array = []      # {node, age}
var _lines: Array = []       # {x, y, len, w, a, k}
var _sparks: Array = []      # {p, v, age, life}
var _rng := RandomNumberGenerator.new()
@onready var _ghost_layer: Node2D = $Ghosts


func setup(rig_node: Node2D, jet_paths: Dictionary) -> void:
	rig = rig_node
	_rng.seed = 2611
	for k in jet_paths:
		var m := rig.get_node_or_null(jet_paths[k]) as Marker2D
		if m == null:
			continue
		jet_nodes.append(m)
		if String(k).begins_with("heel"):
			heel_nodes.append(m)


## dashing: the dash animation is playing; strength: jet strength 0..1; dash_t: dash animation time.
func update_fx(dt: float, dashing: bool, strength: float, facing: float, playing: bool, dash_t: float) -> void:
	_time += dt
	_facing = facing
	var target := 0.0
	if playing:
		target = dash_speed if dashing else run_speed
	_speed = lerpf(_speed, target, 1.0 - exp(-dt * 18.0))
	_scroll += _speed * dt
	_strength = move_toward(_strength, strength if enabled else 0.0, dt * 12.0)

	# afterimages
	if enabled and dashing and playing:
		_ghost_timer -= dt
		if _ghost_timer <= 0.0:
			_ghost_timer = ghost_interval
			_spawn_ghost(dash_t)
	else:
		_ghost_timer = 0.0
	for g in _ghosts:
		var age: float = float(g["age"]) + dt
		g["age"] = age
		var node: Node2D = g["node"]
		node.position.x -= _facing * _speed * dt
		var c := ghost_color
		c.a = ghost_color.a * clampf(1.0 - age / ghost_life, 0.0, 1.0)
		node.modulate = c
	for g in _ghosts.filter(func(x): return x["age"] >= ghost_life):
		(g["node"] as Node).queue_free()
	_ghosts = _ghosts.filter(func(x): return x["age"] < ghost_life)

	# speed lines
	if enabled and dashing and playing:
		var n := lines_per_sec * dt
		while n > 0.0:
			if _rng.randf() < n:
				var x0 := SCREEN_W + _rng.randf_range(0.0, 200.0) if _facing > 0.0 else -_rng.randf_range(0.0, 200.0)
				_lines.append({"x": x0, "y": _rng.randf_range(160.0, GROUND_Y - 10.0),
					"len": _rng.randf_range(90.0, 320.0), "w": _rng.randf_range(1.5, 3.5),
					"a": _rng.randf_range(0.25, 0.7), "k": _rng.randf_range(1.4, 2.4)})
			n -= 1.0
	for l in _lines:
		l["x"] = float(l["x"]) - _facing * _speed * float(l["k"]) * dt
	_lines = _lines.filter(func(l): return float(l["x"]) > -400.0 and float(l["x"]) < SCREEN_W + 400.0)

	# sparks where the boots skim the ground
	if enabled and dashing and playing and _strength > 0.3:
		for h in heel_nodes:
			for i in 2:
				var p := to_local(h.global_position)
				_sparks.append({"p": Vector2(p.x + _rng.randf_range(-20.0, 20.0), GROUND_Y - 2.0),
					"v": Vector2(-_facing * _rng.randf_range(350.0, 950.0), _rng.randf_range(-300.0, -60.0)),
					"age": 0.0, "life": _rng.randf_range(0.12, 0.26)})
	for s in _sparks:
		var v: Vector2 = s["v"]
		v.y += 1400.0 * dt
		s["v"] = v
		var sp: Vector2 = s["p"]
		s["p"] = sp + (v - Vector2(_facing * _speed * 0.3, 0.0)) * dt
		s["age"] = float(s["age"]) + dt
	_sparks = _sparks.filter(func(s): return float(s["age"]) < float(s["life"]))
	queue_redraw()


func _spawn_ghost(dash_t: float) -> void:
	if rig == null:
		return
	var g := rig.duplicate() as Node2D
	_ghost_layer.add_child(g)
	g.global_transform = rig.global_transform
	var gap := g.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if gap:
		gap.play(&"dash")
		gap.seek(dash_t, true)
		gap.pause()
	var sh := g.get_node_or_null("Shadow") as CanvasItem
	if sh:
		sh.visible = false
	g.modulate = ghost_color
	_ghosts.append({"node": g, "age": 0.0})


func clear() -> void:
	for g in _ghosts:
		(g["node"] as Node).queue_free()
	_ghosts.clear()
	_lines.clear()
	_sparks.clear()


func _draw() -> void:
	# ground stripes scrolling back
	var off := fposmod(_scroll, 120.0)
	for k in range(-1, 11):
		var x := GROUND_X0 + (k * 120.0 - off if _facing > 0.0 else k * 120.0 + off - 120.0)
		var x1 := minf(x + 60.0, GROUND_X1)
		x = maxf(x, GROUND_X0)
		if x1 > x:
			draw_rect(Rect2(x, GROUND_Y + 12.0, x1 - x, 5.0), Color(0.3, 0.6, 0.6, 0.8))
	if not enabled:
		return
	# speed lines
	for l in _lines:
		var lx: float = l["x"]
		var ly: float = l["y"]
		var ll: float = l["len"]
		draw_line(Vector2(lx, ly), Vector2(lx + _facing * ll, ly), Color(0.75, 0.95, 1.0, float(l["a"])), float(l["w"]))
	# jet flames
	if _strength > 0.01:
		var i := 0
		for m in jet_nodes:
			var main := String(m.name).ends_with("_F")
			var p := to_local(m.global_position)
			var d := m.global_transform.x.normalized()
			var nrm := Vector2(-d.y, d.x)
			var flick := 0.85 + 0.15 * sin(_time * 55.0 + i * 1.7) + 0.05 * sin(_time * 131.0 + i)
			var length := flame_length * _strength * flick * (1.0 if main else 0.6)
			var w := (22.0 if main else 14.0) * (0.7 + 0.3 * _strength)
			_flame(p, d, nrm, length, w, Color(0.2, 0.75, 1.0, 0.45))
			_flame(p, d, nrm, length * 0.6, w * 0.5, Color(0.85, 1.0, 1.0, 0.9))
			draw_circle(p, w * 0.55, Color(0.7, 0.95, 1.0, 0.85))
			i += 1
	# sparks
	for s in _sparks:
		var sp: Vector2 = s["p"]
		var sv: Vector2 = s["v"]
		var t := float(s["age"]) / float(s["life"])
		draw_line(sp, sp - sv * 0.018, Color(1.0, 0.85, 0.4, 1.0 - t), 2.0)


func _flame(p: Vector2, d: Vector2, nrm: Vector2, length: float, w: float, col: Color) -> void:
	if length < 2.0:
		return
	var pts := PackedVector2Array([
		p - d * w * 0.35,
		p + nrm * w * 0.5,
		p + d * length * 0.35 + nrm * w * 0.3,
		p + d * length,
		p + d * length * 0.35 - nrm * w * 0.3,
		p - nrm * w * 0.5,
	])
	draw_colored_polygon(pts, col)

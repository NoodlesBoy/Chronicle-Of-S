extends Node2D

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const EDGE := Color("#16152b")
const VIOLET := Color("#c37bfa")
const AQUA := Color("#67ffe4")
const PINK := Color("#ff62de")

@onready var boss = get_parent()
var _clock := 0.0
var _open := 0.0
var _energy := 0.0
var _orbit := 0.0
var _kick := 0.0
var _breakup := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	self_modulate = Color.WHITE.lerp(boss.accent, 0.35)

func _process(delta: float) -> void:
	if not visible or (boss.health <= 0 and boss.state != boss.State.BREAK):
		return
	if boss.clock < _clock:
		_open = 0.0
		_energy = 0.0
		_kick = 0.0
		_orbit = 0.0
	var elapsed: float = boss.clock - _clock
	_clock = boss.clock
	_orbit = fposmod(_orbit + maxf(0.0, elapsed) * (2.1 + _energy), TAU)
	var ratio: float = boss.time / boss.duration
	var charge: bool = boss.state == boss.State.CHARGE
	var firing: bool = boss.state == boss.State.FIRE
	var recovering: bool = boss.state == boss.State.RECOVER
	_breakup = smoothstep(0.0, 1.0, ratio) if boss.state == boss.State.BREAK else 0.0
	var pose := 0.24
	var power := 0.12
	if charge:
		pose = smoothstep(0.0, 1.0, ratio)
		power = pose
	elif firing:
		pose = 1.25
		power = 1.0
	elif recovering:
		pose = lerpf(1.0, 0.12, smoothstep(0.0, 0.45, ratio))
		power = 0.0
	var blend := 1.0 - exp(-delta * 18.0)
	_open = lerpf(_open, pose, blend)
	_energy = lerpf(_energy, power, blend)
	_kick = lerpf(_kick, -boss.direction * 11.0 if firing else 0.0, blend)
	position = Vector2(_kick * scale.x, _breakup * 32.0 * scale.y)
	rotation = sin(_clock * 3.0) * 0.035 * (1.0 - _open * 0.6)
	modulate = Color(1.0, 1.0, 1.0, 1.0 - _breakup)
	queue_redraw()

func _draw() -> void:
	var accent: Color = boss.accent if ("accent" in boss) else VIOLET
	var aura_col := accent.lerp(VIOLET, 0.45)
	VFX_ART.draw_soft_light(self, Vector2.ZERO, Vector2(180.0 + _energy * 48.0, 180.0 + _energy * 48.0), aura_col, 0.24 + _energy * 0.26)
	VFX_ART.draw_emp_ring(self, Vector2.ZERO, 48.0 + _energy * 12.0, _clock * (1.2 + _energy * 2.4), aura_col, 0.20 + _energy * 0.38)
	_halo()
	for side in [-1.0, 1.0]:
		_arm(side, false)
		_arm(side, true)
	draw_set_transform(Vector2.ZERO)
	_facet([Vector2(0, 38), Vector2(-13, 50), Vector2(0, 77), Vector2(12, 51)], VIOLET)
	_fill([Vector2(0, 42), Vector2(-9, 51), Vector2(0, 69), Vector2(3, 53)], AQUA)
	draw_circle(Vector2.ZERO, 46.0, EDGE, true, -1, true)
	draw_circle(Vector2.ZERO, 43.0, Color("#714668"), true, -1, true)
	draw_circle(Vector2.ZERO, 36.0, Color("#261633"), true, -1, true)
	draw_circle(Vector2.ZERO, 30.0, Color("#3f1851"), true, -1, true)
	for i in range(4):
		var angle := PI * 0.5 * i + 0.18
		draw_arc(Vector2.ZERO, 41.0, angle, angle + 0.89, 16, Color("#ec8aaf"), 4.0, true)
		draw_arc(Vector2.ZERO, 37.0, angle + 0.18, angle + 0.83, 12, Color("#61374c"), 2.0, true)
	for side in [-1.0, 1.0]:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(side, 1))
		_facet([Vector2(39,-26), Vector2(48,-10), Vector2(47,9), Vector2(32,30), Vector2(37,6), Vector2(35,-12)], Color("#5f6e83"))
		_fill([Vector2(39,-22), Vector2(46,-10), Vector2(44,1), Vector2(36,6)], Color("#80d1c5"))
	draw_set_transform(Vector2(0, -_open * 11.0 - _breakup * 20.0))
	_facet([Vector2(0,-85), Vector2(-16,-63), Vector2(-8,-52), Vector2(15,-52)], AQUA)
	_fill([Vector2(0,-85), Vector2(2,-57), Vector2(15,-52)], Color("#a259eb"))
	_facet([Vector2(-45,-33), Vector2(-34,-48), Vector2(-19,-57), Vector2(6,-60),
		Vector2(32,-48), Vector2(47,-26), Vector2(25,-30), Vector2(12,-38), Vector2(-19,-39)], Color("#8960a9"))
	_fill([Vector2(-43,-35), Vector2(-33,-47), Vector2(-19,-56), Vector2(6,-59),
		Vector2(-2,-46), Vector2(-22,-46)], Color("#c49ed9"))
	_fill([Vector2(6,-59), Vector2(32,-48), Vector2(44,-28), Vector2(25,-31), Vector2(16,-48)], Color("#684178"))
	_facet([Vector2(5,-56), Vector2(13,-63), Vector2(20,-54), Vector2(16,-46)], PINK)
	draw_set_transform(Vector2.ZERO, 0.08 * sin(_clock * 4.0), Vector2.ONE * (1.0 + _energy * 0.14))
	_crystal(29.0, 21.0)
	draw_set_transform(Vector2.ZERO)
	VFX_ART.draw_optical_flare(self, Vector2.ZERO, Vector2(82.0 + _energy * 56.0, 26.0 + _energy * 14.0), 0.0, AQUA.lerp(PINK, _energy * 0.5), 0.55 + _energy * 0.42)
	if _energy > 0.35:
		VFX_ART.draw_parry_star(self, Vector2.ZERO, 52.0 + _energy * 36.0, _clock * 2.4, Color(0.95, 0.90, 1.0, 1.0), (_energy - 0.35) * 1.1)
	var arc_frame := int(_clock * 24.0)
	for i in range(5):
		var angle := _orbit + TAU * i / 5.0
		var radius := 75.0 + sin(_clock * 2.1 + i) * 13.0 - _energy * 29.0 + _breakup * 94.0
		var center := Vector2(cos(angle) * radius, sin(angle) * radius * 0.72)
		if _energy > 0.20 and _breakup <= 0.01:
			VFX_ART.draw_lightning_arc(self, center, Vector2.ZERO, 22.0 + _energy * 14.0, aura_col.lightened(0.32), 0.52 + _energy * 0.45, arc_frame + i * 7, false)
		draw_set_transform(center, angle)
		_crystal(7.0 + i * 1.2, 3.5 + i * 0.6)
		draw_set_transform(Vector2.ZERO)
		VFX_ART.draw_optical_flare(self, center, Vector2(24.0, 10.0), angle, AQUA, 0.45 + _energy * 0.45)
	draw_set_transform(Vector2.ZERO)
	if boss.hit_flash > 0.0:
		var hf: float = clampf(boss.hit_flash * 5.0, 0.0, 1.0)
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, lerpf(42.0, 72.0, 1.0 - hf), _clock * 6.0, Color(1.0, 0.90, 1.0, 1.0), hf * 0.85)
		VFX_ART.draw_parry_star(self, Vector2.ZERO, 88.0 * hf, _clock * 5.0, Color(1.0, 0.94, 1.0, 1.0), hf * 0.92)
	if _breakup > 0.02:
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, lerpf(32.0, 128.0, _breakup), _breakup * 4.5, PINK, (1.0 - _breakup) * 0.85)
		VFX_ART.draw_parry_star(self, Vector2.ZERO, lerpf(40.0, 120.0, _breakup), _breakup * 3.0, AQUA, (1.0 - _breakup) * 0.90)

func _halo() -> void:
	var tilt := 0.15 + sin(_clock * 2.0) * 0.13 - _open * 0.16
	var halo_center := Vector2(0, -94.0 - _open * 7.0 - _breakup * 25.0)
	VFX_ART.draw_optical_flare(self, halo_center, Vector2(126.0 + _energy * 26.0, 26.0), tilt, VIOLET.lightened(0.2), 0.45 + _energy * 0.42)
	draw_set_transform(halo_center, tilt, Vector2(1.0, 0.27 + sin(_clock * 2.8) * 0.035))
	var radius := 53.0 + _energy * 8.0
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, Color(0.83, 0.28, 1, 0.22), 16, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 64, VIOLET, 6, true)
	for i in range(3):
		var start := _clock * 1.25 + TAU * i / 3.0
		draw_arc(Vector2.ZERO, radius, start, start + 0.85, 24, Color("#fff0ff"), 4, true)
	draw_set_transform(Vector2.ZERO)

func _arm(side: float, lower: bool) -> void:
	var pivot := Vector2((42.0 if lower else 51.0) + _open * 8.0 + _breakup * 55.0,
		(31.0 if lower else -12.0) + _breakup * (35.0 if lower else -18.0))
	pivot.x *= side
	var sway := sin(_clock * 3.8 + (0.8 if lower else 0.0) + side * 0.3) * 0.13
	var angle := side * (sway + _open * (0.45 if lower else 0.67) + _breakup)
	draw_set_transform(pivot, angle, Vector2(side, 1))
	draw_line(Vector2(-23, -5), Vector2(9, 1), EDGE, 17.0, true)
	draw_line(Vector2(-23, -5), Vector2(9, 1), Color("#429989"), 10.0, true)
	if lower:
		_facet([Vector2(3,-13), Vector2(19,-15), Vector2(29,7), Vector2(29,32), Vector2(18,51), Vector2(8,29)], VIOLET)
		_fill([Vector2(19,-15), Vector2(29,7), Vector2(19,26), Vector2(10,19)], Color("#64389e"))
		_fill([Vector2(29,7), Vector2(29,32), Vector2(18,51), Vector2(19,26)], AQUA)
		_fill([Vector2(10,19), Vector2(19,26), Vector2(18,51), Vector2(8,29)], Color("#b955ee"))
	else:
		_facet([Vector2(3,5), Vector2(13,-22), Vector2(44,-39), Vector2(38,-12),
			Vector2(35,15), Vector2(21,51), Vector2(16,18)], Color("#8762ad"))
		_fill([Vector2(13,-22), Vector2(44,-39), Vector2(38,-12), Vector2(19,-5)], Color("#c399e4"))
		_fill([Vector2(38,-12), Vector2(35,15), Vector2(21,51), Vector2(26,5)], Color("#5c407c"))
		_fill([Vector2(13,-22), Vector2(19,-5), Vector2(16,18), Vector2(3,5)], Color("#b0f0e1"))
	draw_circle(Vector2.ZERO, 13.0, EDGE, true, -1, true)
	draw_circle(Vector2.ZERO, 9.0, Color("#763bbb"), true, -1, true)
	draw_circle(Vector2.ZERO, 5.0 + _energy * 1.5, AQUA, true, -1, true)

func _crystal(height: float, width: float) -> void:
	var top := Vector2(0,-height)
	var right := Vector2(width, 0)
	var bottom := Vector2(0,height)
	var left := Vector2(-width, 0)
	var center := Vector2(-width * 0.17, height * 0.12)
	_fill([top, right, bottom, left], PINK)
	_fill([top, left, center], AQUA)
	_fill([top, center, right], VIOLET)
	_fill([right, center, bottom], Color("#ec70fc"))
	_fill([left, center, bottom], Color("#984af3"))
	draw_line(top, center, Color("#e6fff8"), 1.2, true)
	draw_line(center, bottom, Color("#ffe9ff"), 1.2, true)

func _fill(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)

func _facet(points: Array, color: Color) -> void:
	var outline := PackedVector2Array(points)
	draw_colored_polygon(outline, color)
	outline.append(outline[0])
	draw_polyline(outline, EDGE, 1.6, true)

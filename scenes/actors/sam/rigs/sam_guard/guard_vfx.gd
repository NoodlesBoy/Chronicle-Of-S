@tool
extends Node2D
## VFX đỡ đòn kiểu pixel art: Impact Spark, Shockwave, lõi loé sáng.
## Vẽ bằng ô vuông bám lưới `pixel` (= 1 pixel art của nhân vật trong ảnh gốc ~6 px)
## nên luôn cùng "độ phân giải" với sprite Sam. Chạy theo delta có time_scale -> đóng băng
## đúng lúc hit stop.

@export_range(1.0, 16.0, 1.0) var pixel := 6.0
@export var color_core := Color(1, 1, 1)
@export var color_mid := Color(0.55, 0.93, 1.0)
@export var color_edge := Color(0.16, 0.55, 1.0)
@export var color_outline := Color(0.05, 0.16, 0.5)
## Hướng tia lửa bắn ra (local, mặt nhân vật hướng +x). Tia văng về phía đòn tới.
@export var spark_direction := Vector2(1.0, -0.45)
@export_range(0.0, 180.0, 1.0) var spark_spread_deg := 60.0
@export_range(0.0, 6000.0, 10.0) var spark_gravity := 1800.0
@export_range(0.0, 30.0, 0.5) var spark_drag := 3.5

const _CARDINAL_DIRS := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
const _DIAG_DIRS := [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]

var _sparks: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _cores: Array[Dictionary] = []


func _ready() -> void:
	if not Engine.is_editor_hint():
		set_process(false)


func burst(local_pos: Vector2, strength := 1.0, cfg: Object = null) -> void:
	var count: int = cfg.spark_count if cfg else 9
	var speed: float = cfg.spark_speed if cfg else 1100.0
	var life: float = cfg.spark_life if cfg else 0.17
	var base := spark_direction.normalized()
	for i in int(round(count * clampf(strength, 0.3, 2.0))):
		var ang := deg_to_rad(randf_range(-spark_spread_deg, spark_spread_deg))
		var dir := base.rotated(ang)
		if i % 4 == 3:
			dir = -dir.rotated(randf_range(-0.4, 0.4)) * 0.6   # vài tia văng ngược dọc lưỡi kiếm
		var l := life * randf_range(0.6, 1.15)
		_sparks.append({p = local_pos, v = dir * speed * randf_range(0.55, 1.1) * strength, t = 0.0, life = l})
	_waves.append({p = local_pos, t = 0.0,
		r = (cfg.shockwave_radius if cfg else 78.0) * clampf(strength, 0.5, 1.6),
		life = cfg.shockwave_time if cfg else 0.17})
	_cores.append({p = local_pos, t = 0.0, life = 0.07})
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or delta <= 0.0:
		return
	if _sparks.is_empty() and _waves.is_empty() and _cores.is_empty():
		set_process(false)
		return
	var drag_factor := maxf(0.0, 1.0 - spark_drag * delta)
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s.t += delta
		if s.t >= s.life:
			_sparks.remove_at(i)
			continue
		s.v *= drag_factor
		s.v.y += spark_gravity * delta
		s.p += s.v * delta
	for i in range(_waves.size() - 1, -1, -1):
		var w: Dictionary = _waves[i]
		w.t += delta
		if w.t >= w.life:
			_waves.remove_at(i)
	for i in range(_cores.size() - 1, -1, -1):
		var c: Dictionary = _cores[i]
		c.t += delta
		if c.t >= c.life:
			_cores.remove_at(i)
	if _sparks.is_empty() and _waves.is_empty() and _cores.is_empty():
		set_process(false)
	queue_redraw()


func _snap(p: Vector2) -> Vector2:
	return (p / pixel).floor() * pixel


func _px(p: Vector2, col: Color, size := 1) -> void:
	draw_rect(Rect2(_snap(p) - Vector2.ONE * pixel * (size - 1) * 0.5, Vector2.ONE * pixel * size), col)


func _draw() -> void:
	# Shockwave: vòng elip pixel, nở nhanh rồi mờ dần, dày -> mỏng.
	for w in _waves:
		var k: float = w.t / w.life
		var e := 1.0 - pow(1.0 - k, 3.0)
		var rad: float = maxf(pixel * 2.0, w.r * e)
		var col := color_core.lerp(color_mid, clampf(k * 2.5, 0, 1)).lerp(color_edge, clampf(k * 1.5 - 0.5, 0, 1))
		col.a = 1.0 - k * k
		var n := int(clampf(TAU * rad / pixel * 1.5, 8, 200))
		var thick := 3 if k < 0.3 else (2 if k < 0.65 else 1)
		var outl := color_outline
		outl.a = col.a * 0.8
		var drawn := {}
		for i in n:
			var a := TAU * i / n
			var u := Vector2(cos(a), sin(a) * 0.75)
			var qo := _snap(w.p + u * (rad + pixel))
			if not drawn.has(qo):
				drawn[qo] = 1
				draw_rect(Rect2(qo, Vector2.ONE * pixel), outl)
			for j in thick:
				var q := _snap(w.p + u * (rad - pixel * j))
				if drawn.get(q, 0) == 2:
					continue
				drawn[q] = 2
				draw_rect(Rect2(q, Vector2.ONE * pixel), col)
	# Impact spark: vệt ngắn, đầu trắng – đuôi xanh, viền xanh đậm để nổi trên giáp trắng.
	for pass_i in 2:
		for s in _sparks:
			var k: float = s.t / s.life
			var v: Vector2 = s.v
			var trail := clampf(v.length() * 0.03, pixel * 2.0, pixel * 7.0) * (1.0 - k * 0.5)
			var steps := int(trail / pixel) + 1
			var dir := v.normalized()
			for j in steps:
				var f := float(j) / maxf(1.0, steps - 1)
				var q: Vector2 = s.p - dir * pixel * j
				var big := 2 if (j == 0 and k < 0.6) else 1
				if pass_i == 0:
					var o := color_outline
					o.a = (1.0 - k) * 0.6
					_px(q, o, big + 1)
				else:
					var col := color_core.lerp(color_mid, f * 0.8).lerp(color_edge, clampf(k * 1.6 - 0.6, 0.0, 1.0))
					col.a = 1.0 - k * k
					_px(q, col, big)
	# Lõi loé: ngôi sao 4 cánh pixel, 2 khung.
	for c in _cores:
		var k: float = c.t / c.life
		var arm := 7 if k < 0.5 else 4
		var col := color_core if k < 0.5 else color_mid
		_px(c.p, col, 3 if k < 0.5 else 1)
		for i in range(1, arm + 1):
			var cc := col
			cc.a = 1.0 - float(i) / (arm + 1) * 0.6
			for d in _CARDINAL_DIRS:
				_px(c.p + d * pixel * i, cc)
		if k < 0.5:
			for d in _DIAG_DIRS:
				_px(c.p + d * pixel * 2, color_mid)

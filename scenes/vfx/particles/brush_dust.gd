extends Sprite2D
## Grounded dash dust follows with lag and settles at the last ground contact plane.

const Paint := preload("res://scenes/vfx/brush_stroke.gd")
const Particles := preload("res://scenes/vfx/particles/particle_factory.gd")
const WISP_SHADER := preload("res://scenes/vfx/particles/soft_wisp.gdshader")
const DASH_PALETTE := preload("res://scenes/vfx/particles/dash_dust_palette.gdshader")
const LIFE := 0.34
const DASH_TAIL_LIFE := 0.40
const DASH_COAST_END := 0.060
const DASH_HEEL_GAP := 20.0
const DASH_FOLLOW_RESPONSE := 33.0
const DASH_FOOT_OFFSET := 55.625
const DASH_SWEEP_ENDS := [0.024, 0.054, 0.125]
const DASH_KICK_LIFE := 0.132
const DASH_KICK_ENDS := [0.014, 0.034, 0.069]
const HAZE_SPACING := 49.0
const HAZE_LIFE := 0.46
const MAX_HAZE_STAMPS := 9
const TAKEOFF_ENDS := [0.023, 0.051, 0.087, 0.133, 0.203]
const LAND_ENDS := [0.022, 0.049, 0.090, 0.143, 0.202]
static var _palette_template: ShaderMaterial = null

static func warmup_shader() -> void:
	if _palette_template == null:
		_palette_template = ShaderMaterial.new()
		_palette_template.shader = DASH_PALETTE
		_palette_template.set_shader_parameter("landing", true)

enum Track { DASH, TAKEOFF, LAND }

var _age := 0.0
var _dash := false
var _track := Track.LAND
var _ends := LAND_ENDS
var _opacity := 1.0
var _size := Vector2.ONE
var _dash_driver: CharacterBody2D
var _launch_position := Vector2.ZERO
var _target_x := 0.0
var _tail_age := 0.0
var _last_sweep_frame := 0
var _dash_direction := 1.0
var _dash_kick: Sprite2D
var _wisps: Array[Sprite2D] = []
var _wisp_births: Array[float] = []
var _next_haze_x := 0.0

func launch(at: Vector2, size_gain: float, tint: Color, gain: float, actor: CharacterBody2D,
		facing: float = 0.0, takeoff: bool = false, high_drop: bool = false) -> void:
	_dash = not is_zero_approx(facing) and not takeoff
	var directional := _dash or takeoff
	_track = Track.DASH if _dash else (Track.TAKEOFF if takeoff else Track.LAND)
	_ends = TAKEOFF_ENDS if takeoff else LAND_ENDS
	flip_h = facing < 0.0
	_opacity = clampf(gain * (1.07 if _dash else 1.0), 0.0, 1.0)
	if _dash:
		_dash_driver = actor
		_launch_position = at
		_target_x = at.x
		_dash_direction = signf(facing)
		_next_haze_x = at.x
	if _track != Track.TAKEOFF:
		if _palette_template == null:
			warmup_shader()
		var paint := _palette_template.duplicate() as ShaderMaterial
		paint.set_shader_parameter("landing", _track == Track.LAND)
		material = paint
	texture = Paint.IMPULSE if _dash else Paint.MOVEMENT
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	region_rect = Paint.frame_region(_track, 0)
	var pivot := 354.0 if directional else 192.0
	offset = -Vector2(float(Paint.CELL.x) - pivot if flip_h else pivot, 174.0)
	z_index = 1 if _dash else 0
	global_position = at
	_size = Vector2(0.44, 0.36) if _dash else (Vector2(0.28, 0.31) if takeoff else Vector2(0.41, 0.20))
	_size *= size_gain
	var dust_color := Color(1.0, 0.96, 0.89) if takeoff else Color.WHITE
	self_modulate = Color(dust_color.lerp(tint, 0.14), _opacity)
	add_to_group("world_vfx_transients")
	if _dash:
		_create_dash_kick()
	elif _track == Track.LAND:
		_emit_landing_sparks(3 if high_drop else 1)
		if high_drop:
			for side in [-1.0, 1.0]:
				_add_haze_stamp(at + Vector2(side * 7.0, -10.0))
	_update_pose()
	reset_physics_interpolation()

func _process(dt: float) -> void:
	_age += dt
	if _dash:
		_update_dash_position(dt)
		_update_wisps()
		if _tail_age >= DASH_TAIL_LIFE:
			queue_free()
			return
	elif _age >= LIFE:
		queue_free()
		return
	_update_pose()

func _create_dash_kick() -> void:
	_dash_kick = Sprite2D.new()
	_dash_kick.top_level = true
	_dash_kick.z_as_relative = false
	_dash_kick.z_index = z_index
	_dash_kick.centered = centered
	_dash_kick.offset = offset
	_dash_kick.flip_h = flip_h
	_dash_kick.texture = texture
	_dash_kick.texture_filter = texture_filter
	_dash_kick.region_enabled = true
	_dash_kick.region_filter_clip_enabled = true
	_dash_kick.material = material.duplicate()
	_dash_kick.self_modulate = self_modulate
	add_child(_dash_kick)
	_dash_kick.global_position = _launch_position
	_dash_kick.reset_physics_interpolation()

func _update_dash_kick() -> void:
	if _dash_kick == null:
		return
	if _age >= DASH_KICK_LIFE:
		_dash_kick.queue_free()
		_dash_kick = null
		return
	var expand := smoothstep(0.0, 0.038, _age)
	var settle := smoothstep(0.052, 0.119, _age)
	var width := lerpf(1.25, 1.41, expand)
	var height := lerpf(1.43, 1.76, expand) * lerpf(1.0, 0.44, settle)
	_dash_kick.scale = _size * Vector2(width, height)
	_dash_kick.region_rect = Paint.frame_region(Track.DASH, Paint.animation_frame(_age, DASH_KICK_ENDS))
	_dash_kick.self_modulate.a = _opacity * (1.0 - smoothstep(0.039, DASH_KICK_LIFE, _age))
	(_dash_kick.material as ShaderMaterial).set_shader_parameter("erosion", settle)

func _update_dash_position(dt: float) -> void:
	if is_instance_valid(_dash_driver):
		var foot := _dash_driver.global_position.y + DASH_FOOT_OFFSET
		var same_floor := _dash_driver.is_on_floor() and absf(foot - _launch_position.y) <= 10.0
		if same_floor:
			var heel := _dash_driver.global_position.x - _dash_direction * DASH_HEEL_GAP
			if (heel - _target_x) * _dash_direction > 0.0:
				_target_x = heel
		if not same_floor or _dash_driver.dash_left <= 0.00001:
			_dash_driver = null
	if not is_instance_valid(_dash_driver):
		_tail_age += dt
	if _tail_age <= DASH_COAST_END:
		global_position.x = lerpf(global_position.x, _target_x, 1.0 - exp(-DASH_FOLLOW_RESPONSE * dt))

func _update_wisps() -> void:
	# Leave the mist in world space behind the actual grounded dash path.
	if _age >= 0.024:
		while (_target_x - _next_haze_x) * _dash_direction >= 0.0 and _wisps.size() < MAX_HAZE_STAMPS:
			_add_haze_stamp(Vector2(_next_haze_x, _launch_position.y - 16.0))
			_next_haze_x += HAZE_SPACING * _dash_direction
	var size_gain := clampf(_size.x / 0.44, 0.7, 1.4)
	for i in _wisps.size():
		var wisp := _wisps[i]
		var age := _age - _wisp_births[i]
		var phase := age / HAZE_LIFE
		wisp.visible = phase < 1.0
		if not wisp.visible:
			continue
		wisp.scale = Vector2(1.28 + phase * 0.40, 0.67 - phase * 0.26) * size_gain
		var spread := smoothstep(0.0, 0.072, age)
		wisp.self_modulate.a = _opacity * 0.48 * spread
		(wisp.material as ShaderMaterial).set_shader_parameter("sprite_phase", phase)

func _add_haze_stamp(at: Vector2) -> void:
	var wisp := Sprite2D.new()
	wisp.top_level = true
	wisp.texture = Particles.wisp_texture()
	wisp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	wisp.z_index = 1
	wisp.self_modulate = Color(0.69, 0.79, 0.90, 0.0)
	var paint := ShaderMaterial.new()
	paint.shader = WISP_SHADER
	paint.set_shader_parameter("ground_haze", true)
	paint.set_shader_parameter("sprite_seed", 2.3 + float(_wisps.size()) * 4.93)
	wisp.material = paint
	add_child(wisp)
	wisp.global_position = at
	wisp.reset_physics_interpolation()
	_wisps.append(wisp)
	_wisp_births.append(_age)

func _update_landing_haze() -> void:
	var size_gain := clampf(_size.x / 0.41, 0.75, 1.2)
	for i in _wisps.size():
		var wisp := _wisps[i]
		var side := 1.0 if i == 1 else -1.0
		var age := _age - (0.055 + float(i) * 0.028)
		var phase := clampf(age / (0.265 - float(i) * 0.028), 0.0, 1.0)
		var spread := 1.0 - pow(1.0 - phase, 3.0)
		wisp.visible = age > 0.0 and phase < 1.0
		if not wisp.visible:
			continue
		wisp.global_position = global_position + Vector2(side * lerpf(16.0, 51.0 + float(i) * 9.0, spread), -8.0 - phase * 5.0)
		wisp.scale = Vector2(lerpf(0.77, 1.21, spread), lerpf(0.40, 0.24, phase)) * size_gain
		wisp.self_modulate.a = _opacity * 0.68 * smoothstep(0.0, 0.046, age)
		(wisp.material as ShaderMaterial).set_shader_parameter("sprite_phase", phase)

func _emit_landing_sparks(count: int) -> void:
	var spark_alpha := _opacity * (0.93 if count > 1 else 0.53)
	var parent_node := get_parent()
	if parent_node != null and parent_node.has_method("emit_landing_sparks"):
		parent_node.call("emit_landing_sparks", global_position, count, spark_alpha)
		return
	for side in [-1.0, 1.0]:
		var sparks := Particles.landing_sparks()
		sparks.amount = count
		sparks.top_level = true
		sparks.z_index = 2
		var angle := -0.20 if side > 0.0 else PI + 0.33
		sparks.rotation = angle
		sparks.self_modulate.a = spark_alpha
		Particles.spawn(self, sparks, global_position + Vector2(side * 9.0, -6.0))


func _update_pose() -> void:
	var frame := Paint.animation_frame(_age, _ends)
	var draw_size := _size
	var opacity := _opacity * (1.0 - smoothstep(0.10, LIFE, _age))
	if _dash:
		if is_instance_valid(_dash_driver):
			_last_sweep_frame = Paint.animation_frame(_age, DASH_SWEEP_ENDS)
		frame = _last_sweep_frame
		var thin := smoothstep(0.0, 0.080, _tail_age)
		_update_dash_kick()
		var sweep_settle := smoothstep(0.07, 0.245, _age)
		draw_size.y *= lerpf(1.0, 0.79, sweep_settle) * lerpf(1.0, 0.40, thin)
		var wake := lerpf(0.23, 1.0, smoothstep(0.025, 0.109, _age))
		opacity = _opacity * wake * (1.0 - smoothstep(0.011, 0.103, _tail_age))
		(material as ShaderMaterial).set_shader_parameter("erosion", thin)
	elif _track == Track.LAND:
		var spread := 1.0 - pow(1.0 - clampf(_age / 0.15, 0.0, 1.0), 3.0)
		draw_size *= Vector2(lerpf(0.66, 1.10, spread), lerpf(1.0, 0.46, spread))
		opacity = _opacity * (1.0 - smoothstep(0.055, 0.25, _age))
		(material as ShaderMaterial).set_shader_parameter("erosion", smoothstep(0.078, 0.26, _age) * 0.74)
		if not _wisps.is_empty():
			opacity *= 0.86
			_update_landing_haze()
	region_rect = Paint.frame_region(_track, frame)
	scale = draw_size
	self_modulate.a = opacity

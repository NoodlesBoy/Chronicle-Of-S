extends Control
## Holographic Taopunk Cyber-Lab Quiz VFX Overlay (Pause-Safe, Zero Raw Vector Scribbles).
## Preserves all QuizPanel gameplay, input, rewards, and readability invariants while adding:
## 1. Frosted-glass reactive backdrop shader (chromatic resonance wave on Correct / RGB glitch on Wrong)
## 2. Luminous holographic panel border + flowing energy noise + sweeping glass sheen + dual comet pulses
## 3. Tactile focus card shader aura + diagonal sheen sweep on hover/navigation
## 4. Painted RGBA shock rings, Nine Sols star-flare, 48-frame electric fault arcs & pause-safe GPUParticles2D
## 5. Crisp SDF hexagonal verification seal (✓ / ✕) outside the panel edge

const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const BACKDROP_SHADER := preload("res://scenes/vfx/quiz/shaders/quiz_backdrop.gdshader")
const FRAME_SHADER := preload("res://scenes/vfx/quiz/shaders/quiz_holo_frame.gdshader")
const CARD_SHADER := preload("res://scenes/vfx/quiz/shaders/quiz_card_glow.gdshader")
const SEAL_SHADER := preload("res://scenes/vfx/quiz/shaders/quiz_status_seal.gdshader")

const FRAME_PAD := 36.0
const CARD_PAD := 18.0

const COL_CYAN := Color(0.32, 0.90, 1.0, 1.0)
const COL_GOLD := Color(1.0, 0.85, 0.38, 1.0)
const COL_CORRECT := Color(0.34, 1.0, 0.72, 1.0)
const COL_WRONG := Color(1.0, 0.34, 0.42, 1.0)
const COL_AMBER := Color(1.0, 0.64, 0.28, 1.0)

var age := 0.0
var last_result := ""
var _profile: Resource
var _panel: WeakRef
var _focused: WeakRef
var _answer: WeakRef
var _focus_age := 1.0
var _result_age := 1.0
var _clock := 0.0
var _shake_age := 1.0
var _last_shake_x := 0.0

var _backdrop_mat: ShaderMaterial
var _frame_rect: ColorRect
var _frame_mat: ShaderMaterial
var _focus_rect: ColorRect
var _focus_mat: ShaderMaterial
var _result_rect: ColorRect
var _result_mat: ShaderMaterial
var _seal_rect: ColorRect
var _seal_mat: ShaderMaterial
var _ambient_motes: GPUParticles2D
var _burst_origin := Vector2.ZERO
var _focus_burst_pos := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile = preload("res://assets/vfx/world/polished_world.tres")
	z_index = 100
	material = ART.additive_material()
	_build_vfx_layers()


func _build_vfx_layers() -> void:
	var noise := ART.noise_multi()

	_frame_rect = ColorRect.new()
	_frame_rect.name = "HoloFrameFX"
	_frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_rect.process_mode = Node.PROCESS_MODE_ALWAYS
	_frame_rect.visible = false
	_frame_mat = ShaderMaterial.new()
	_frame_mat.shader = FRAME_SHADER
	_frame_mat.set_shader_parameter("noise_tex", noise)
	_frame_mat.set_shader_parameter("pad_px", FRAME_PAD)
	_frame_rect.material = _frame_mat
	add_child(_frame_rect)

	_focus_rect = ColorRect.new()
	_focus_rect.name = "FocusCardFX"
	_focus_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_rect.process_mode = Node.PROCESS_MODE_ALWAYS
	_focus_rect.visible = false
	_focus_mat = ShaderMaterial.new()
	_focus_mat.shader = CARD_SHADER
	_focus_mat.set_shader_parameter("noise_tex", noise)
	_focus_mat.set_shader_parameter("pad_px", CARD_PAD)
	_focus_rect.material = _focus_mat
	add_child(_focus_rect)

	_result_rect = ColorRect.new()
	_result_rect.name = "ResultCardFX"
	_result_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_rect.process_mode = Node.PROCESS_MODE_ALWAYS
	_result_rect.visible = false
	_result_mat = ShaderMaterial.new()
	_result_mat.shader = CARD_SHADER
	_result_mat.set_shader_parameter("noise_tex", noise)
	_result_mat.set_shader_parameter("pad_px", CARD_PAD)
	_result_rect.material = _result_mat
	add_child(_result_rect)

	_seal_rect = ColorRect.new()
	_seal_rect.name = "StatusSealFX"
	_seal_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_rect.process_mode = Node.PROCESS_MODE_ALWAYS
	_seal_rect.size = Vector2(76.0, 76.0)
	_seal_rect.visible = false
	_seal_mat = ShaderMaterial.new()
	_seal_mat.shader = SEAL_SHADER
	_seal_mat.set_shader_parameter("noise_tex", noise)
	_seal_rect.material = _seal_mat
	add_child(_seal_rect)

	# Delicate rising cyber-holo motes framing the quiz modal (pause-safe)
	_ambient_motes = GPUParticles2D.new()
	_ambient_motes.name = "QuizAmbientMotes"
	_ambient_motes.process_mode = Node.PROCESS_MODE_ALWAYS
	_ambient_motes.amount = 22
	_ambient_motes.lifetime = 3.8
	_ambient_motes.preprocess = 0.0 if OS.has_feature("web") else 1.8
	_ambient_motes.texture = ART.kenney_flare()
	_ambient_motes.material = ART.additive_material()
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(440.0, 230.0, 0.0)
	pm.direction = Vector3(0.0, -1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 12.0
	pm.initial_velocity_max = 32.0
	pm.scale_min = 0.018
	pm.scale_max = 0.044
	pm.color_ramp = ART.build_color_ramp(
		PackedColorArray([Color(0.32, 0.92, 1.0, 0.0), Color(0.68, 0.96, 1.0, 0.42), Color(1.0, 0.88, 0.46, 0.34), Color(0.32, 0.92, 1.0, 0.0)]),
		PackedFloat32Array([0.0, 0.32, 0.72, 1.0])
	)
	_ambient_motes.process_material = pm
	_ambient_motes.visibility_rect = Rect2(-520.0, -320.0, 1040.0, 640.0)
	add_child(_ambient_motes)


func setup(panel: Control) -> void:
	_panel = weakref(panel)
	_attach_backdrop_shader()
	reset_question()


func _attach_backdrop_shader() -> void:
	var par := get_parent()
	if par == null:
		return
	var shade := par.get_node_or_null("Shade") as ColorRect
	if shade == null:
		return
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = BACKDROP_SHADER
	_backdrop_mat.set_shader_parameter("noise_tex", ART.noise_multi())
	_backdrop_mat.set_shader_parameter("open_progress", 0.0)
	_backdrop_mat.set_shader_parameter("pulse_strength", 0.0)
	_backdrop_mat.set_shader_parameter("glitch_strength", 0.0)
	shade.material = _backdrop_mat


func reset_question() -> void:
	age = 0.0
	last_result = ""
	_answer = null
	_focused = null
	_result_age = 1.0
	_shake_age = 1.0
	_restore_panel_shake()
	if is_instance_valid(_result_rect):
		_result_rect.visible = false
	if is_instance_valid(_seal_rect):
		_seal_rect.visible = false
	if _backdrop_mat != null:
		_backdrop_mat.set_shader_parameter("pulse_strength", 0.0)
		_backdrop_mat.set_shader_parameter("glitch_strength", 0.0)
		_backdrop_mat.set_shader_parameter("ambient_tint", Color(0.18, 0.68, 0.92, 1.0))
	queue_redraw()


func focus(control: Control) -> void:
	_focused = weakref(control)
	_focus_age = 0.0
	if is_instance_valid(control):
		_focus_burst_pos = control.get_global_rect().get_center()
	queue_redraw()


func result(control: Control, correct: bool) -> void:
	_answer = weakref(control)
	last_result = "correct" if correct else "wrong"
	_result_age = 0.0
	if is_instance_valid(control):
		_burst_origin = control.get_global_rect().get_center()
	else:
		var panel := _control(_panel)
		_burst_origin = panel.get_global_rect().get_center() if panel != null else Vector2(640.0, 360.0)
	if not correct:
		_shake_age = 0.0
	_spawn_result_particles(_burst_origin, correct)
	queue_redraw()


func _spawn_result_particles(origin: Vector2, correct: bool) -> void:
	if not is_inside_tree() or _gain() <= 0.01:
		return
	var sparks := GPUParticles2D.new()
	sparks.process_mode = Node.PROCESS_MODE_ALWAYS
	sparks.position = origin
	sparks.z_index = 12
	sparks.amount = 26 if correct else 18
	sparks.lifetime = 0.68 if correct else 0.48
	sparks.one_shot = true
	sparks.explosiveness = 0.92
	sparks.texture = ART.kenney_trace()
	sparks.material = ART.additive_material()
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	pm.particle_flag_align_y = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(110.0, 18.0, 0.0)
	pm.direction = Vector3(0.0, -1.0 if correct else 0.45, 0.0)
	pm.spread = 165.0 if correct else 115.0
	pm.initial_velocity_min = 140.0 if correct else 110.0
	pm.initial_velocity_max = 360.0 if correct else 260.0
	pm.gravity = Vector3(0.0, 260.0 if correct else 580.0, 0.0)
	pm.damping_min = 120.0
	pm.damping_max = 220.0
	pm.scale_min = 0.065
	pm.scale_max = 0.135
	pm.scale_curve = ART.build_scale_curve([Vector2(0.0, 1.2), Vector2(0.55, 0.72), Vector2(1.0, 0.05)])
	if correct:
		pm.color_ramp = ART.build_color_ramp(
			PackedColorArray([Color(1.0, 1.0, 0.94, 1.0), Color(0.42, 1.0, 0.76, 0.95), Color(1.0, 0.88, 0.36, 0.75), Color(0.32, 0.95, 0.78, 0.0)]),
			PackedFloat32Array([0.0, 0.32, 0.72, 1.0])
		)
	else:
		pm.color_ramp = ART.build_color_ramp(
			PackedColorArray([Color(1.0, 0.94, 0.86, 1.0), Color(1.0, 0.36, 0.42, 0.95), Color(1.0, 0.56, 0.20, 0.0)]),
			PackedFloat32Array([0.0, 0.42, 1.0])
		)
	sparks.process_material = pm
	add_child(sparks)
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)

	if correct:
		# Celebratory floating emerald-gold starlight burst
		var stars := GPUParticles2D.new()
		stars.process_mode = Node.PROCESS_MODE_ALWAYS
		stars.position = origin
		stars.z_index = 11
		stars.amount = 16
		stars.lifetime = 1.05
		stars.one_shot = true
		stars.explosiveness = 0.84
		stars.texture = ART.kenney_star()
		stars.material = ART.additive_material()
		var spm := ParticleProcessMaterial.new()
		spm.particle_flag_disable_z = true
		spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		spm.emission_box_extents = Vector3(145.0, 22.0, 0.0)
		spm.direction = Vector3(0.0, -1.0, 0.0)
		spm.spread = 80.0
		spm.initial_velocity_min = 45.0
		spm.initial_velocity_max = 135.0
		spm.gravity = Vector3(0.0, -28.0, 0.0)
		spm.damping_min = 38.0
		spm.damping_max = 70.0
		spm.scale_min = 0.035
		spm.scale_max = 0.082
		spm.scale_curve = ART.build_scale_curve([Vector2(0.0, 0.4), Vector2(0.28, 1.15), Vector2(1.0, 0.0)])
		spm.color_ramp = ART.build_color_ramp(
			PackedColorArray([Color(1.0, 0.98, 0.88, 0.0), Color(1.0, 0.92, 0.46, 0.92), Color(0.36, 1.0, 0.78, 0.78), Color(0.36, 1.0, 0.78, 0.0)]),
			PackedFloat32Array([0.0, 0.20, 0.65, 1.0])
		)
		stars.process_material = spm
		add_child(stars)
		stars.emitting = true
		stars.finished.connect(stars.queue_free)


func _gain() -> float:
	if _profile == null:
		return 0.6
	return maxf(0.0, float(_profile.quiz_gain))


func _feedback_duration() -> float:
	if _profile == null:
		return 0.45
	return maxf(float(_profile.quiz_feedback_duration), 0.05)


func result_alpha() -> float:
	if last_result.is_empty():
		return 0.0
	var phase := clampf(_result_age / _feedback_duration(), 0.0, 1.0)
	# Settle to a readable status instead of losing the correct/wrong symbol after its pulse.
	return 0.65 + 0.35 * (1.0 - smoothstep(0.15, 1.0, phase))


func _control(reference: WeakRef) -> Control:
	if reference == null:
		return null
	var control := reference.get_ref() as Control
	return control if control != null and control.is_inside_tree() else null


func focused_answer() -> Control:
	var control := _control(_focused)
	if control == null or not control.has_focus():
		return null
	if control is BaseButton and control.disabled:
		return null
	return control


func _restore_panel_shake() -> void:
	if absf(_last_shake_x) > 0.001:
		var panel := _control(_panel)
		if panel != null:
			var margin := panel.get_node_or_null("Margin") as Control
			if margin != null:
				margin.position.x -= _last_shake_x
		_last_shake_x = 0.0


func _process(dt: float) -> void:
	age += dt
	_clock += dt
	_focus_age += dt
	_result_age += dt
	_shake_age += dt
	_update_shader_layers()
	queue_redraw()


func _update_shader_layers() -> void:
	var gain_val := _gain()
	var panel := _control(_panel)
	if gain_val <= 0.0 or panel == null:
		if is_instance_valid(_frame_rect):
			_frame_rect.visible = false
		if is_instance_valid(_focus_rect):
			_focus_rect.visible = false
		if is_instance_valid(_result_rect):
			_result_rect.visible = false
		if is_instance_valid(_seal_rect):
			_seal_rect.visible = false
		if is_instance_valid(_ambient_motes):
			_ambient_motes.emitting = false
		return

	var open_t := smoothstep(0.0, 0.24, age)
	var shake_x := 0.0
	if last_result == "wrong" and _shake_age < 0.34:
		var decay := 1.0 - smoothstep(0.0, 0.34, _shake_age)
		shake_x = sin(_shake_age * 68.0) * 6.5 * decay

	# Apply damped recoil shake cleanly to Margin content without fighting CenterContainer
	var margin := panel.get_node_or_null("Margin") as Control
	if margin != null:
		margin.position.x += (shake_x - _last_shake_x)
		_last_shake_x = shake_x
	else:
		_last_shake_x = 0.0

	var rect := panel.get_global_rect()
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)

	# 1. Update Fullscreen Frosted Backdrop Shader
	if _backdrop_mat != null:
		_backdrop_mat.set_shader_parameter("fx_time", _clock)
		_backdrop_mat.set_shader_parameter("open_progress", open_t)
		_backdrop_mat.set_shader_parameter("aspect", vp_size.x / vp_size.y)
		if last_result == "correct":
			var wt := clampf(_result_age / 0.68, 0.0, 1.0)
			var wfade := (1.0 - smoothstep(0.32, 1.0, wt)) * minf(1.2, gain_val * 1.45)
			var wuv := Vector2(clampf(_burst_origin.x / vp_size.x, 0.05, 0.95), clampf(_burst_origin.y / vp_size.y, 0.05, 0.95))
			_backdrop_mat.set_shader_parameter("pulse_origin_uv", wuv)
			_backdrop_mat.set_shader_parameter("pulse_radius", lerpf(0.04, 1.08, 1.0 - pow(1.0 - wt, 2.2)))
			_backdrop_mat.set_shader_parameter("pulse_strength", wfade)
			_backdrop_mat.set_shader_parameter("pulse_color", COL_CORRECT)
			_backdrop_mat.set_shader_parameter("glitch_strength", 0.0)
			_backdrop_mat.set_shader_parameter("ambient_tint", Color(0.18, 0.88, 0.64, 1.0))
		elif last_result == "wrong":
			var gt := 1.0 - smoothstep(0.0, 0.38, _result_age)
			_backdrop_mat.set_shader_parameter("pulse_strength", 0.0)
			_backdrop_mat.set_shader_parameter("glitch_strength", gt * minf(1.0, gain_val * 1.35))
			_backdrop_mat.set_shader_parameter("ambient_tint", Color(0.86, 0.24, 0.30, 1.0).lerp(Color(0.18, 0.68, 0.92, 1.0), smoothstep(0.25, 0.9, _result_age)))
		else:
			# Subtle expanding aperture ring right as the quiz panel opens
			var ot := clampf(age / 0.42, 0.0, 1.0)
			var ofade := (1.0 - smoothstep(0.25, 1.0, ot)) * 0.42 * gain_val
			_backdrop_mat.set_shader_parameter("pulse_origin_uv", rect.get_center() / vp_size)
			_backdrop_mat.set_shader_parameter("pulse_radius", lerpf(0.08, 0.72, ot))
			_backdrop_mat.set_shader_parameter("pulse_strength", ofade)
			_backdrop_mat.set_shader_parameter("pulse_color", COL_CYAN)
			_backdrop_mat.set_shader_parameter("glitch_strength", 0.0)
			_backdrop_mat.set_shader_parameter("ambient_tint", Color(0.18, 0.68, 0.92, 1.0))

	# 2. Update Holographic Panel Frame Shader
	if is_instance_valid(_frame_rect) and _frame_mat != null and rect.has_area():
		_frame_rect.visible = true
		_frame_rect.position = rect.position - Vector2(FRAME_PAD - shake_x, FRAME_PAD)
		_frame_rect.size = rect.size + Vector2(FRAME_PAD * 2.0, FRAME_PAD * 2.0)
		_frame_mat.set_shader_parameter("fx_time", _clock)
		_frame_mat.set_shader_parameter("rect_size", rect.size)
		_frame_mat.set_shader_parameter("open_progress", open_t)
		_frame_mat.set_shader_parameter("gain", clampf(gain_val * 1.35, 0.2, 1.4))

		var p_col := COL_CYAN
		var a_col := COL_GOLD
		var sweep := -1.0
		var s_flash := 0.0
		if not last_result.is_empty():
			var sweep_dur := maxf(_feedback_duration() * 1.45, 0.52)
			if _result_age < sweep_dur:
				sweep = _result_age / sweep_dur
			s_flash = 1.0 - smoothstep(0.0, 0.42, _result_age)
			if last_result == "correct":
				p_col = COL_CORRECT
				a_col = COL_GOLD
			else:
				p_col = COL_WRONG
				a_col = COL_AMBER
		_frame_mat.set_shader_parameter("primary_color", p_col)
		_frame_mat.set_shader_parameter("accent_color", a_col)
		_frame_mat.set_shader_parameter("sweep_progress", sweep)
		_frame_mat.set_shader_parameter("state_flash", s_flash)

	# 3. Update Ambient Motes Position
	if is_instance_valid(_ambient_motes):
		_ambient_motes.position = rect.get_center()
		_ambient_motes.emitting = rect.has_area() and gain_val > 0.05

	# 4. Update Active Focused Answer Card Aura
	var focused := focused_answer()
	if is_instance_valid(_focus_rect) and _focus_mat != null:
		if focused != null and focused.get_global_rect().has_area():
			var frect := focused.get_global_rect()
			_focus_rect.visible = true
			_focus_rect.position = frect.position - Vector2(CARD_PAD - shake_x, CARD_PAD)
			_focus_rect.size = frect.size + Vector2(CARD_PAD * 2.0, CARD_PAD * 2.0)
			_focus_mat.set_shader_parameter("fx_time", _clock)
			_focus_mat.set_shader_parameter("card_size", frect.size)
			_focus_mat.set_shader_parameter("border_color", COL_GOLD)
			_focus_mat.set_shader_parameter("glow_color", COL_CYAN)
			var sheen_p := lerpf(-0.25, 1.35, clampf(_focus_age / 0.36, 0.0, 1.0)) if _focus_age < 0.38 else (fmod(_clock * 0.45, 1.8) - 0.25)
			_focus_mat.set_shader_parameter("sheen_progress", sheen_p)
			_focus_mat.set_shader_parameter("pulse_boost", (1.0 - smoothstep(0.0, 0.28, _focus_age)) * 0.85)
			_focus_mat.set_shader_parameter("opacity", clampf(gain_val * 1.45, 0.3, 1.25))
		else:
			_focus_rect.visible = false

	# 5. Update Submitted Result Card Glow & Hexagonal Verification Seal
	var answer := _control(_answer)
	var show_res := answer != null and not last_result.is_empty() and answer.get_global_rect().has_area()
	if is_instance_valid(_result_rect) and _result_mat != null:
		_result_rect.visible = show_res
		if show_res:
			var arect := answer.get_global_rect()
			var is_ok := last_result == "correct"
			var rcol := COL_CORRECT if is_ok else COL_WRONG
			var rsec := COL_GOLD if is_ok else COL_AMBER
			_result_rect.position = arect.position - Vector2(CARD_PAD - shake_x, CARD_PAD)
			_result_rect.size = arect.size + Vector2(CARD_PAD * 2.0, CARD_PAD * 2.0)
			_result_mat.set_shader_parameter("fx_time", _clock)
			_result_mat.set_shader_parameter("card_size", arect.size)
			_result_mat.set_shader_parameter("border_color", rcol)
			_result_mat.set_shader_parameter("glow_color", rsec)
			_result_mat.set_shader_parameter("sheen_progress", lerpf(-0.2, 1.35, clampf(_result_age / 0.42, 0.0, 1.0)))
			_result_mat.set_shader_parameter("pulse_boost", (1.0 - smoothstep(0.0, 0.45, _result_age)) * 1.45)
			_result_mat.set_shader_parameter("opacity", result_alpha() * clampf(gain_val * 1.55, 0.35, 1.35))

	if is_instance_valid(_seal_rect) and _seal_mat != null:
		_seal_rect.visible = show_res
		if show_res:
			var is_ok := last_result == "correct"
			var seal_col := COL_CORRECT if is_ok else COL_WRONG
			var seal_center := Vector2(minf(rect.end.x + 48.0, vp_size.x - 46.0), rect.position.y + 34.0)
			_seal_rect.position = seal_center - _seal_rect.size * 0.5 + Vector2(shake_x, 0.0)
			_seal_mat.set_shader_parameter("fx_time", _clock)
			_seal_mat.set_shader_parameter("mode", 1.0 if is_ok else -1.0)
			_seal_mat.set_shader_parameter("reveal", smoothstep(0.0, maxf(_feedback_duration() * 0.55, 0.14), _result_age))
			_seal_mat.set_shader_parameter("alpha_mult", result_alpha() * clampf(gain_val * 1.65, 0.4, 1.35))
			_seal_mat.set_shader_parameter("seal_color", seal_col)


func _draw() -> void:
	var gain_val := _gain()
	if gain_val <= 0.0:
		return
	var panel := _control(_panel)
	if panel == null:
		return
	var rect := panel.get_global_rect()
	if not rect.has_area():
		return

	# 1. Opening anamorphic lens flare along the top & bottom header edges
	if age < 0.42:
		var ot := age / 0.42
		var ofade := (1.0 - smoothstep(0.15, 1.0, ot)) * gain_val
		var top_mid := Vector2(rect.get_center().x, rect.position.y)
		var bot_mid := Vector2(rect.get_center().x, rect.end.y)
		ART.draw_optical_flare(self, top_mid, Vector2(rect.size.x * lerpf(0.25, 0.95, ot), 36.0), 0.0, COL_CYAN, ofade * 0.85)
		ART.draw_optical_flare(self, bot_mid, Vector2(rect.size.x * lerpf(0.20, 0.72, ot), 28.0), 0.0, COL_GOLD, ofade * 0.62)

	# 2. Focus switch directional flare along the bottom rim of the focused answer
	var focused := focused_answer()
	if focused != null and _focus_age < 0.30:
		var ft := _focus_age / 0.30
		var ffade := (1.0 - smoothstep(0.1, 1.0, ft)) * gain_val
		var frect := focused.get_global_rect()
		var glide_x := lerpf(frect.position.x + 24.0, frect.end.x - 24.0, ft)
		ART.draw_optical_flare(self, Vector2(glide_x, frect.position.y), Vector2(110.0, 22.0), 0.0, COL_GOLD, ffade * 0.78)
		ART.draw_optical_flare(self, Vector2(frect.end.x - (glide_x - frect.position.x), frect.end.y), Vector2(110.0, 22.0), 0.0, COL_CYAN, ffade * 0.72)

	# 3. Painted Result Bursts (Correct Celebration vs Wrong Short-Circuit Lightning)
	var answer := _control(_answer)
	if answer == null or last_result.is_empty():
		return
	var arect := answer.get_global_rect()
	if not arect.has_area():
		return
	var acenter := arect.get_center()

	if last_result == "correct":
		if _result_age < 0.62:
			var t := _result_age / 0.62
			var fade := (1.0 - smoothstep(0.18, 1.0, t)) * clampf(gain_val * 1.40, 0.4, 1.2)
			var left_tip := Vector2(arect.position.x + 8.0, acenter.y)
			var right_tip := Vector2(arect.end.x - 8.0, acenter.y)
			ART.draw_emp_ring(self, acenter, lerpf(34.0, 138.0, 1.0 - pow(1.0 - t, 2.1)), t * 1.8, COL_CORRECT, fade * 0.62)
			ART.draw_parry_star(self, left_tip, lerpf(42.0, 88.0, t), 0.14 + t * 0.35, Color(0.96, 1.0, 0.88), fade * 0.88)
			ART.draw_parry_star(self, right_tip, lerpf(42.0, 88.0, t), -0.14 - t * 0.35, Color(0.96, 1.0, 0.88), fade * 0.88)
			ART.draw_optical_flare(self, Vector2(acenter.x, arect.position.y), Vector2(arect.size.x * lerpf(0.6, 1.35, t), 28.0), 0.0, COL_GOLD, fade * 0.82)
			ART.draw_optical_flare(self, Vector2(acenter.x, arect.end.y), Vector2(arect.size.x * lerpf(0.55, 1.25, t), 26.0), 0.0, COL_CORRECT, fade * 0.78)
			# Twin painted light flares along top & bottom edges of the verified panel
			ART.draw_optical_flare(self, Vector2(rect.get_center().x, rect.position.y), Vector2(rect.size.x * 0.85, 36.0), 0.0, COL_CORRECT, fade * 0.72)
	else:
		if _result_age < 0.46:
			var t := _result_age / 0.46
			var fade := (1.0 - smoothstep(0.15, 1.0, t)) * clampf(gain_val * 1.38, 0.4, 1.18)
			var frame := int(_clock * 32.0)
			# Crackling 48-frame painted red-amber fault lightning along the rejected button edges (keeps center text crisp)
			var tl := arect.position
			var tr := Vector2(arect.end.x, arect.position.y)
			var bl := Vector2(arect.position.x, arect.end.y)
			var br := arect.end
			ART.draw_lightning_arc(self, tl, tr, 24.0, COL_WRONG, fade * 0.85, frame * 2)
			ART.draw_painted_bolt(self, bl, br, 22.0, COL_AMBER, fade * 0.78, frame % 2 == 0)
			ART.draw_optical_flare(self, Vector2(arect.position.x + 8.0, acenter.y), Vector2(46.0, 26.0), PI * 0.5, COL_WRONG, fade * 0.82)
			ART.draw_optical_flare(self, Vector2(arect.end.x - 8.0, acenter.y), Vector2(46.0, 26.0), PI * 0.5, COL_AMBER, fade * 0.82)


func _exit_tree() -> void:
	_restore_panel_shake()

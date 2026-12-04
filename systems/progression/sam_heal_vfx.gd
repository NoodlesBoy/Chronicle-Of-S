extends Node2D
class_name SamHealVFX

## Upgraded Nine Sols Taopunk Qi-Restoration VFX for Sam (replaces flat draw_circle/draw_polyline/draw_line crosses).
signal heal_vfx_finished

const HEART_ICON: Texture2D = preload("res://assets/ui/hearts/heart_full.svg")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

var player: Node2D = null
var duration: float = 0.95
var elapsed: float = 0.0
var healed_amount: int = 1

var _glints: Array[Dictionary] = []
var _popup_container: HBoxContainer = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("world_vfx_transients")
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 42
	material = VFX_ART.additive_material()
	_rng.randomize()


func start_heal_vfx(player_node: Node2D, amount_healed: int, vfx_duration: float = 0.95) -> void:
	player = player_node
	healed_amount = maxi(amount_healed, 1)
	duration = clampf(vfx_duration, 0.5, 2.5)
	elapsed = 0.0

	if is_instance_valid(player):
		global_position = player.global_position

	_init_glints()
	_spawn_qi_particles()
	_create_floating_heal_popup()
	_play_heal_sound()
	queue_redraw()


func _init_glints() -> void:
	_glints.clear()
	for i in range(7):
		var side := -1.0 if (i % 2 == 0) else 1.0
		_glints.append({
			"x": side * _rng.randf_range(14.0, 38.0),
			"start_y": _rng.randf_range(28.0, -10.0),
			"speed_y": _rng.randf_range(58.0, 108.0),
			"size": _rng.randf_range(16.0, 30.0),
			"delay": float(i) * 0.055,
			"gold": i % 3 == 0,
		})


func _spawn_qi_particles() -> void:
	var motes := GPUParticles2D.new()
	motes.process_mode = Node.PROCESS_MODE_ALWAYS
	motes.position = Vector2(0.0, 22.0)
	motes.amount = 20
	motes.lifetime = minf(duration * 0.9, 0.85)
	motes.one_shot = true
	motes.explosiveness = 0.72
	motes.texture = VFX_ART.kenney_flare()
	motes.material = VFX_ART.additive_material()
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_disable_z = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 14.0, 0.0)
	pm.direction = Vector3(0.0, -1.0, 0.0)
	pm.spread = 24.0
	pm.initial_velocity_min = 68.0
	pm.initial_velocity_max = 152.0
	pm.gravity = Vector3(0.0, -32.0, 0.0)
	pm.damping_min = 38.0
	pm.damping_max = 76.0
	pm.scale_min = 0.028
	pm.scale_max = 0.068
	pm.scale_curve = VFX_ART.build_scale_curve([Vector2(0.0, 0.5), Vector2(0.3, 1.15), Vector2(1.0, 0.0)])
	pm.color_ramp = VFX_ART.build_color_ramp(
		PackedColorArray([Color(1.0, 0.96, 0.72, 0.0), Color(0.38, 1.0, 0.74, 0.95), Color(0.85, 1.0, 0.82, 0.72), Color(0.28, 0.96, 0.72, 0.0)]),
		PackedFloat32Array([0.0, 0.22, 0.65, 1.0])
	)
	motes.process_material = pm
	add_child(motes)
	motes.emitting = true


func _create_floating_heal_popup() -> void:
	_popup_container = HBoxContainer.new()
	_popup_container.position = Vector2(-28.0, -68.0)
	_popup_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_container.use_parent_material = false
	_popup_container.material = VFX_ART.mix_material()
	_popup_container.add_theme_constant_override("separation", 4)
	add_child(_popup_container)

	var label := Label.new()
	label.text = "+%d" % healed_amount
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("7effc6"))
	label.add_theme_color_override("font_outline_color", Color("07261c"))
	label.add_theme_constant_override("outline_size", 4)
	_popup_container.add_child(label)

	var icon := TextureRect.new()
	icon.texture = HEART_ICON
	icon.custom_minimum_size = Vector2(18, 18)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_popup_container.add_child(icon)


func _play_heal_sound() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.play_sfx("heal", 0.0)


func _process(delta: float) -> void:
	if is_instance_valid(player):
		global_position = player.global_position

	elapsed += delta
	var t := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)

	if is_instance_valid(_popup_container):
		_popup_container.position.y = -66.0 - t * 30.0
		var pop_alpha := 1.0 if t < 0.65 else clampf(1.0 - (t - 0.65) / 0.35, 0.0, 1.0)
		_popup_container.modulate.a = pop_alpha

	if elapsed >= duration:
		heal_vfx_finished.emit()
		queue_free()
		return

	queue_redraw()


func _draw() -> void:
	var t := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	var fade := clampf(1.0 - maxf(0.0, (t - 0.52) / 0.48), 0.0, 1.0)
	if fade <= 0.01:
		return

	var body_center := Vector2(0.0, 6.0)
	var foot_pos := Vector2(0.0, 48.0)
	var emerald := Color(0.32, 1.0, 0.72)
	var gold_mint := Color(0.92, 1.0, 0.68)

	# 1. Soft volumetric Qi restoration halo enveloping Sam
	var halo_sz := lerpf(92.0, 152.0, sin(t * PI * 0.85))
	VFX_ART.draw_soft_light(self, body_center, Vector2(halo_sz, halo_sz * 1.35), emerald, 0.36 * fade)
	VFX_ART.draw_optical_flare(self, body_center + Vector2(0.0, -t * 28.0), Vector2(118.0, 42.0), 0.0, gold_mint, 0.52 * fade * (1.0 - t * 0.5))

	# 2. Perspective-squashed painted expanding Qi shock rings around Sam's boots
	var ring_1 := lerpf(16.0, 56.0, pow(t, 0.55))
	draw_set_transform(foot_pos, 0.0, Vector2(1.0, 0.36))
	VFX_ART.draw_emp_ring(self, Vector2.ZERO, ring_1, t * 2.6, emerald, 0.88 * fade)
	if t > 0.14:
		var ring_2 := lerpf(12.0, 44.0, clampf((t - 0.14) / 0.86, 0.0, 1.0))
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, ring_2, -t * 3.2, gold_mint, 0.68 * fade)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. Rising twin painted Qi restoration ribbons flanking Sam
	var frame := mini(3, int(t * 4.0))
	VFX_ART.draw_motion_frame(self, Vector2(-18.0, lerpf(42.0, -34.0, t)), Vector2.UP, 74.0, 34.0, 1, frame, emerald.lightened(0.2), 0.56 * fade)
	VFX_ART.draw_motion_frame(self, Vector2(18.0, lerpf(48.0, -28.0, t)), Vector2.UP, 68.0, 32.0, 1, frame, gold_mint, 0.48 * fade)

	# 4. Shimmering rising Nine Sols star-glints (replaces raw draw_line + crosses)
	for g in _glints:
		var local_time := elapsed - float(g["delay"])
		if local_time < 0.0:
			continue
		var gy := float(g["start_y"]) - float(g["speed_y"]) * local_time
		var gx := float(g["x"]) + sin(local_time * 6.0) * 4.0
		var g_fade := fade * clampf(1.0 - local_time / (duration * 0.72), 0.0, 1.0)
		if g_fade <= 0.02:
			continue
		var col := gold_mint if bool(g["gold"]) else emerald.lightened(0.32)
		VFX_ART.draw_parry_star(self, Vector2(gx, gy), float(g["size"]) * (0.65 + g_fade * 0.45), local_time * 1.4, col, g_fade * 0.85)

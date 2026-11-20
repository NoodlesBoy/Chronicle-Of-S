extends Node2D
class_name SamHealVFX

signal heal_vfx_finished

const HEART_ICON: Texture2D = preload("res://assets/ui/hearts/heart_full.svg")

var player: Node2D = null
var duration: float = 0.95
var elapsed: float = 0.0
var healed_amount: int = 1

var _particles: Array[Dictionary] = []
var _crosses: Array[Dictionary] = []
var _popup_container: HBoxContainer = null
var _rng := RandomNumberGenerator.new()

const ELLIPSE_STEPS := 28
var _unit_circle := PackedVector2Array()
var _ellipse_pts := PackedVector2Array()

func _init() -> void:
	_unit_circle.resize(ELLIPSE_STEPS + 1)
	_ellipse_pts.resize(ELLIPSE_STEPS + 1)
	for i in range(ELLIPSE_STEPS + 1):
		var ang := TAU * float(i) / float(ELLIPSE_STEPS)
		_unit_circle[i] = Vector2(cos(ang), sin(ang))

func _ready() -> void:
	add_to_group("world_vfx_transients")
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 42
	_rng.randomize()

func start_heal_vfx(player_node: Node2D, amount_healed: int, vfx_duration: float = 0.95) -> void:
	player = player_node
	healed_amount = maxi(amount_healed, 1)
	duration = clampf(vfx_duration, 0.5, 2.5)
	elapsed = 0.0

	if is_instance_valid(player):
		global_position = player.global_position

	_init_particles_and_crosses()
	_create_floating_heal_popup()
	_play_heal_sound()
	queue_redraw()

func _init_particles_and_crosses() -> void:
	_particles.clear()
	for _i in range(12):
		_particles.append({
			"x": _rng.randf_range(-24.0, 24.0),
			"start_y": _rng.randf_range(-6.0, -28.0),
			"speed_y": _rng.randf_range(38.0, 74.0),
			"radius": _rng.randf_range(2.0, 4.2),
			"phase": _rng.randf_range(0.0, TAU),
		})

	_crosses.clear()
	for i in range(8):
		var side := -1.0 if (i % 2 == 0) else 1.0
		_crosses.append({
			"x": side * _rng.randf_range(10.0, 28.0),
			"start_y": _rng.randf_range(-4.0, -30.0),
			"speed_y": _rng.randf_range(42.0, 78.0),
			"size": _rng.randf_range(4.0, 6.8),
			"delay": float(i) * 0.05,
		})

func _create_floating_heal_popup() -> void:
	_popup_container = HBoxContainer.new()
	_popup_container.position = Vector2(-28.0, -64.0)
	_popup_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_container.add_theme_constant_override("separation", 4)
	add_child(_popup_container)

	var label := Label.new()
	label.text = "+%d" % healed_amount
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color("72ffbe"))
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
	if gm != null: gm.play_sfx("heal",0.0)


func _process(delta: float) -> void:
	if is_instance_valid(player):
		global_position = player.global_position

	elapsed += delta
	var t := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)

	if is_instance_valid(_popup_container):
		_popup_container.position.y = -62.0 - t * 28.0
		var pop_alpha := 1.0 if t < 0.65 else clampf(1.0 - (t - 0.65) / 0.35, 0.0, 1.0)
		_popup_container.modulate.a = pop_alpha

	if elapsed >= duration:
		heal_vfx_finished.emit()
		queue_free()
		return

	queue_redraw()

func _draw() -> void:
	var t := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	var fade := clampf(1.0 - maxf(0.0, (t - 0.55) / 0.45), 0.0, 1.0)
	if fade <= 0.01:
		return

	var body_center := Vector2(0.0, -24.0)
	var wave_r := lerpf(16.0, 38.0, sin(t * PI * 0.85))
	draw_circle(body_center, wave_r, Color(0.18, 0.96, 0.68, 0.18 * fade))
	draw_circle(body_center + Vector2(0.0, -12.0 * t), wave_r * 0.72, Color(0.45, 1.0, 0.82, 0.22 * fade))

	var foot_pos := Vector2(0.0, -2.0)
	var ring_1_r := lerpf(10.0, 38.0, pow(t, 0.6))
	var ring_2_r := lerpf(6.0, 26.0, clampf((t - 0.12) / 0.88, 0.0, 1.0))
	draw_SetTransform_ellipse(foot_pos, ring_1_r, ring_1_r * 0.34, Color(0.28, 1.0, 0.74, 0.75 * fade), 2.4)
	if t > 0.12:
		draw_SetTransform_ellipse(foot_pos, ring_2_r, ring_2_r * 0.34, Color(0.68, 1.0, 0.88, 0.55 * fade), 1.6)

	for p in _particles:
		var px := float(p["x"]) + sin(elapsed * 5.0 + float(p["phase"])) * 3.5
		var py := float(p["start_y"]) - float(p["speed_y"]) * elapsed
		var pr := float(p["radius"]) * fade
		if pr > 0.4:
			draw_circle(Vector2(px, py), pr, Color(0.62, 1.0, 0.84, 0.92 * fade))

	for cr in _crosses:
		var local_time := elapsed - float(cr["delay"])
		if local_time < 0.0:
			continue
		var cx := float(cr["x"])
		var cy := float(cr["start_y"]) - float(cr["speed_y"]) * local_time
		var csz := float(cr["size"]) * fade
		if csz <= 1.0:
			continue
		var c_pos := Vector2(cx, cy)
		draw_line(c_pos + Vector2(-csz, 0), c_pos + Vector2(csz, 0), Color(0.12, 0.88, 0.58, 0.95 * fade), 3.2)
		draw_line(c_pos + Vector2(0, -csz), c_pos + Vector2(0, csz), Color(0.12, 0.88, 0.58, 0.95 * fade), 3.2)
		draw_line(c_pos + Vector2(-csz * 0.8, 0), c_pos + Vector2(csz * 0.8, 0), Color(0.85, 1.0, 0.92, 0.98 * fade), 1.6)
		draw_line(c_pos + Vector2(0, -csz * 0.8), c_pos + Vector2(0, csz * 0.8), Color(0.85, 1.0, 0.92, 0.98 * fade), 1.6)

func draw_SetTransform_ellipse(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	for i in range(ELLIPSE_STEPS + 1):
		var u := _unit_circle[i]
		_ellipse_pts[i] = Vector2(center.x + u.x * rx, center.y + u.y * ry)
	draw_polyline(_ellipse_pts, col, width, true)

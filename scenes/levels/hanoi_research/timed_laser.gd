@tool
extends "res://scenes/world/hazard/hazard.gd"

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export var size := Vector2(20, 260):
	set(value):
		size = Vector2(maxf(value.x, 8.0), maxf(value.y, 8.0))
		if is_node_ready():
			_refresh_geometry()
		queue_redraw()

@export var beam_length := 260.0:
	set(value):
		beam_length = maxf(value, 16.0)
		size = Vector2(size.x, beam_length)
		queue_redraw()

@export var on_duration := 2.0
@export var off_duration := 2.0
@export var warning_duration := 1.5
@export var phase_offset := 0.0
@export var is_electric_trap := false:
	set(value):
		is_electric_trap = value
		queue_redraw()

var _timer := 0.0
var _active := true
var _in_warning := false

func _ready() -> void:
	instant_kill = true # Chạm phải tia laser là chết luôn ngay lập tức
	_refresh_geometry()
	var total := maxf(0.5, on_duration + off_duration)
	_timer = phase_offset if not is_zero_approx(phase_offset) else maxf(on_duration, total - warning_duration)
	if not Engine.is_editor_hint():
		var phase := fposmod(_timer, total)
		_active = phase < on_duration
		_in_warning = _warning_at(phase, total)
		$CollisionShape2D.set_deferred("disabled", not _active)
	if has_node("Beam"):
		$Beam.visible = false
	if has_node("CoreLine"):
		$CoreLine.visible = false
	if not Engine.is_editor_hint():
		add_to_group(&"stance_hazard")
		body_entered.connect(func(b: Node2D):
			if _active and b.is_in_group("player") and is_instance_valid(b):
				if not b.get("is_dead"):
					_kill_player_instantly(b)
		)
	queue_redraw()

func _kill_player_instantly(player: Node2D) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "laser_zap", 0.05)
			gm.call("play_sfx", "sam_death", 0.03)
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "⚡ TIA LASER THIÊU ĐỐT! Hãy canh thời điểm Laser TẮT để vượt qua!")
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 10.0, 0.25)
	if player.has_method("update_respawn_to_nearest_platform"):
		player.call("update_respawn_to_nearest_platform")
	if player.has_method("die"):
		if player.has_signal("impact_feedback"):
			player.call("die", &"laser", global_position)
		else:
			player.call("die")

func _refresh_geometry() -> void:
	if not has_node("CollisionShape2D"):
		return
	var shape := $CollisionShape2D.shape as RectangleShape2D
	if shape != null:
		shape.size = size
	if has_node("Beam"):
		$Beam.visible = false
	if has_node("CoreLine"):
		$CoreLine.visible = false

func _physics_process(dt: float) -> void:
	_timer += dt
	queue_redraw()
	if Engine.is_editor_hint():
		_active = true
		_in_warning = false
		return
	var total: float = maxf(0.5, on_duration + off_duration)
	var t: float = fposmod(_timer, total)
	var now_on: bool = t < on_duration
	_in_warning = _warning_at(t, total)
	if now_on != _active:
		_active = now_on
		if has_node("CollisionShape2D"):
			$CollisionShape2D.set_deferred("disabled", not _active)
		# Nếu laser vừa bật: tiêu diệt ngay lập tức nếu Sam đang đứng kẹt trong tia laser!
		if _active:
			for b in get_overlapping_bodies():
				if b.is_in_group("player") and is_instance_valid(b):
					if not b.get("is_dead"):
						_kill_player_instantly(b)
						break

func _warning_at(phase: float, total: float) -> bool:
	return warning_duration > 0.0 and phase >= maxf(on_duration, total - warning_duration)

func _draw() -> void:
	var half := size * 0.5
	var is_vert: bool = size.y >= size.x

	# Supernatural color palette:
	# - Intermittent Laser: Ethereal Spirit-Cyan / Astral-Magenta / Blazing White Core
	# - Electric Trap: High-Voltage Golden-Amber / Plasma-Cyan / Blazing White Core
	var helix_col1: Color = Color(1.0, 0.92, 0.32, 0.92) if is_electric_trap else Color(0.38, 0.98, 1.0, 0.92)

	if is_vert:
		var top_pt := Vector2(0.0, -half.y)
		var bot_pt := Vector2(0.0, half.y)

		# 1. Supernatural Beam / Warning Thread / Dormant Guide
		if _active:
			preload("res://scenes/vfx/environment/laser_beam_vfx.gd").draw_beam(self,size,_timer,is_electric_trap)
		elif _in_warning:
			var warning = preload("res://scenes/vfx/environment/laser_warning_vfx.gd")
			warning.draw_warning(self,size,warning.progress(_timer,on_duration,off_duration,warning_duration),_timer)
		else:
			# Dormant faint supernatural resonance thread so player sees the trap line
			draw_line(top_pt, bot_pt, Color(helix_col1.r, helix_col1.g, helix_col1.b, 0.14), 1.5)

		# 2. High-Tech Laboratory Emitter Housings at Ceiling (-half.y) & Floor (+half.y)
		_draw_emitter_housing(top_pt, 1.0, helix_col1)
		_draw_emitter_housing(bot_pt, -1.0, helix_col1)
	else:
		# Horizontal beam variant
		var left_pt := Vector2(-half.x, 0.0)
		var right_pt := Vector2(half.x, 0.0)
		if _active:
			preload("res://scenes/vfx/environment/laser_beam_vfx.gd").draw_beam(self,size,_timer,is_electric_trap)
		elif _in_warning:
			var warning = preload("res://scenes/vfx/environment/laser_warning_vfx.gd")
			warning.draw_warning(self,size,warning.progress(_timer,on_duration,off_duration,warning_duration),_timer)
		else:
			draw_line(left_pt, right_pt, Color(helix_col1.r, helix_col1.g, helix_col1.b, 0.15), 1.4)

	if not _active and not _in_warning:
		var elapsed := fposmod(_timer, maxf(0.5, on_duration + off_duration)) - on_duration
		preload("res://scenes/vfx/environment/laser_contact_vfx.gd").draw_cooldown(self, size, elapsed, helix_col1)

func _draw_emitter_housing(anchor: Vector2, dir_y: float, glow_col: Color) -> void:
	# Armored Magi-Tech Emitter Pod mounted on ceiling (dir_y = 1) or floor (dir_y = -1)
	var base_y: float = anchor.y if dir_y > 0.0 else anchor.y - 16.0
	draw_rect(Rect2(anchor.x - 24.0, base_y, 48.0, 16.0), Color(0.08, 0.13, 0.22, 0.98), true)
	draw_rect(Rect2(anchor.x - 24.0, base_y, 48.0, 16.0), Color(0.32, 0.78, 0.98, 0.85), false, 1.8)
	# Caution stripes on housing
	draw_rect(Rect2(anchor.x - 18.0, base_y + 4.0, 8.0, 8.0), Color(0.95, 0.75, 0.18, 0.85), true)
	draw_rect(Rect2(anchor.x + 10.0, base_y + 4.0, 8.0, 8.0), Color(0.95, 0.75, 0.18, 0.85), true)
	# Focusing crystal nozzle
	var noz_y: float = anchor.y + dir_y * 10.0
	var crystal_poly := PackedVector2Array([
		Vector2(anchor.x - 12.0, anchor.y + dir_y * 4.0),
		Vector2(anchor.x + 12.0, anchor.y + dir_y * 4.0),
		Vector2(anchor.x + 6.0, noz_y + dir_y * 6.0),
		Vector2(anchor.x - 6.0, noz_y + dir_y * 6.0)
	])
	var lens_alpha: float = 0.98 if (_active or _in_warning) else 0.45
	draw_colored_polygon(crystal_poly, Color(glow_col.r, glow_col.g, glow_col.b, lens_alpha))
	var lens_pt := Vector2(anchor.x, noz_y)
	VFX_ART.draw_soft_light(self, lens_pt, Vector2(64.0, 64.0), glow_col, (0.48 if _active else (0.34 if _in_warning else 0.14)))
	VFX_ART.draw_optical_flare(self, lens_pt, Vector2(56.0 if _active else 34.0, 16.0), 0.0, glow_col, (0.86 if _active else (0.58 if _in_warning else 0.22)))
	if _active or _in_warning:
		VFX_ART.draw_parry_star(self, lens_pt, 30.0 if _active else 20.0, _timer * 4.5, Color(1.0, 0.98, 0.92, 1.0), 0.72 if _active else 0.45)

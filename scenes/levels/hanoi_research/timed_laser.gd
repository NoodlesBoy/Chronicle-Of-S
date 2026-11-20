@tool
extends "res://scenes/world/hazard/hazard.gd"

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
@export var warning_duration := 0.5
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
	_timer = phase_offset
	if has_node("Beam"):
		$Beam.visible = false
	if has_node("CoreLine"):
		$CoreLine.visible = false
	if not Engine.is_editor_hint():
		super._ready()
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
	_in_warning = (not now_on) and (t >= total - warning_duration)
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

func _draw() -> void:
	var half := size * 0.5
	var is_vert: bool = size.y >= size.x
	var pulse: float = 0.78 + 0.22 * sin(_timer * 24.0)

	# Supernatural color palette:
	# - Intermittent Laser: Ethereal Spirit-Cyan / Astral-Magenta / Blazing White Core
	# - Electric Trap: High-Voltage Golden-Amber / Plasma-Cyan / Blazing White Core
	var outer_col: Color = Color(1.0, 0.72, 0.12, 0.26 * pulse) if is_electric_trap else Color(0.78, 0.16, 1.0, 0.28 * pulse)
	var mid_col: Color = Color(0.32, 0.94, 1.0, 0.62 * pulse) if is_electric_trap else Color(1.0, 0.22, 0.56, 0.68 * pulse)
	var helix_col1: Color = Color(1.0, 0.92, 0.32, 0.92) if is_electric_trap else Color(0.38, 0.98, 1.0, 0.92)
	var helix_col2: Color = Color(0.35, 0.96, 1.0, 0.88) if is_electric_trap else Color(1.0, 0.36, 0.86, 0.90)
	var core_col: Color = Color(1.0, 0.99, 0.92, 0.98)

	if is_vert:
		var top_pt := Vector2(0.0, -half.y)
		var bot_pt := Vector2(0.0, half.y)

		# 1. Supernatural Beam / Warning Thread / Dormant Guide
		if _active:
			# Outer supernatural volumetric glow
			draw_rect(Rect2(-24.0 * pulse, -half.y, 48.0 * pulse, size.y), outer_col, true)
			draw_rect(Rect2(-11.0 * pulse, -half.y, 22.0 * pulse, size.y), mid_col, true)

			# Double-helix spiraling supernatural energy strands along the beam!
			var segs: int = maxi(16, int(size.y / 12.0))
			var strand_a := PackedVector2Array()
			var strand_b := PackedVector2Array()
			for i in range(segs + 1):
				var u: float = float(i) / float(segs)
				var py: float = lerpf(-half.y, half.y, u)
				var env_w: float = sin(u * PI)
				var phase_a: float = u * TAU * 3.0 - _timer * 14.0
				if is_electric_trap:
					# Jagged high-voltage lightning arcs
					var jx: float = sin(phase_a) * 13.0 * env_w + cos(phase_a * 2.7) * 5.0
					strand_a.append(Vector2(jx, py))
					strand_b.append(Vector2(-jx * 0.85, py))
				else:
					# Smooth supernatural spirit-helix waves
					var wx: float = sin(phase_a) * 11.5 * env_w
					strand_a.append(Vector2(wx, py))
					strand_b.append(Vector2(-wx, py))
			draw_polyline(strand_a, helix_col1, 2.6)
			draw_polyline(strand_b, helix_col2, 2.2)

			# Travelling supernatural energy rings along the beam shaft
			for r_idx in range(3):
				var ru: float = fmod(_timer * 1.35 + float(r_idx) * 0.333, 1.0)
				var ry: float = lerpf(-half.y + 18.0, half.y - 18.0, ru)
				var rw: float = 16.0 + 6.0 * sin(ru * PI)
				draw_arc(Vector2(0.0, ry), rw, 0.0, TAU, 20, Color(helix_col1.r, helix_col1.g, helix_col1.b, 0.55 * sin(ru * PI)), 1.8)

			# Blazing central supernatural light line
			draw_line(top_pt, bot_pt, core_col, 4.8)
			draw_line(top_pt, bot_pt, Color(1.0, 1.0, 1.0, 1.0), 2.2)

			preload("res://scenes/vfx/environment/laser_contact_vfx.gd").draw_contacts(self,size,_timer,helix_col1)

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
			draw_rect(Rect2(-half.x, -18.0 * pulse, size.x, 36.0 * pulse), outer_col, true)
			draw_rect(Rect2(-half.x, -8.0 * pulse, size.x, 16.0 * pulse), mid_col, true)
			draw_line(left_pt, right_pt, core_col, 4.5)
			preload("res://scenes/vfx/environment/laser_contact_vfx.gd").draw_contacts(self,size,_timer,helix_col1)
		elif _in_warning:
			var warning = preload("res://scenes/vfx/environment/laser_warning_vfx.gd")
			warning.draw_warning(self,size,warning.progress(_timer,on_duration,off_duration,warning_duration),_timer)
		else:
			draw_line(left_pt, right_pt, Color(helix_col1.r, helix_col1.g, helix_col1.b, 0.15), 1.4)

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
	draw_circle(Vector2(anchor.x, noz_y), 4.5, Color(1.0, 1.0, 1.0, lens_alpha))

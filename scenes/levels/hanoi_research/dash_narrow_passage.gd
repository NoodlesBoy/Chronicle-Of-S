@tool
extends Node2D

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export var passage_width: float = 520.0:
	set(value):
		passage_width = maxf(120.0, value)
		_refresh_shapes()
		queue_redraw()

@export var passage_height: float = 74.0:
	set(value):
		passage_height = maxf(48.0, value)
		_refresh_shapes()
		queue_redraw()

var _t: float = 0.0
var _sam_ref: CharacterBody2D
var _passing_through: bool = false
var _pass_dir: float = -1.0
var _notice_cooldown: float = 0.0

func _ready() -> void:
	_refresh_shapes()
	queue_redraw()

func _refresh_shapes() -> void:
	if has_node("BarrierBody/CollisionShape2D"):
		var shape := $BarrierBody/CollisionShape2D.shape as RectangleShape2D
		if shape == null:
			shape = RectangleShape2D.new()
			$BarrierBody/CollisionShape2D.shape = shape
		shape.size = Vector2(passage_width, passage_height)

func _find_sam() -> CharacterBody2D:
	if is_instance_valid(_sam_ref):
		return _sam_ref
	if not is_inside_tree():
		return null
	_sam_ref = get_tree().get_first_node_in_group("player") as CharacterBody2D
	return _sam_ref

func _physics_process(dt: float) -> void:
	_t += dt
	queue_redraw()
	if Engine.is_editor_hint():
		return
	if _notice_cooldown > 0.0:
		_notice_cooldown = maxf(0.0, _notice_cooldown - dt)

	var sam := _find_sam()
	if sam == null or not has_node("BarrierBody/CollisionShape2D"):
		return
	var col: CollisionShape2D = $BarrierBody/CollisionShape2D
	var half_w: float = passage_width * 0.5
	var half_h: float = passage_height * 0.5
	var sam_center: Vector2 = sam.global_position + Vector2(0.0, 28.0)
	var local_pos: Vector2 = sam_center - global_position
	var is_dashing: bool = float(sam.get("dash_left")) > 0.001
	var near_y: bool = absf(local_pos.y) <= (half_h + 26.0)
	var inside_x: bool = absf(local_pos.x) <= (half_w + 18.0)
	var approaching_x: bool = absf(local_pos.x) <= (half_w + 88.0)

	if _passing_through:
		col.disabled = true
		if inside_x and near_y:
			# Keep Sam smoothly sliding through the narrow crevice until clear!
			sam.set("dash_left", maxf(float(sam.get("dash_left")), 0.08))
			sam.set("facing", _pass_dir)
			sam.velocity = Vector2(_pass_dir * 760.0, 0.0)
		else:
			_passing_through = false
		return

	if is_dashing and near_y and approaching_x:
		# Check if dashing toward the passage
		var sam_facing: float = float(sam.get("facing"))
		if (local_pos.x > 0.0 and sam_facing < 0.0) or (local_pos.x < 0.0 and sam_facing > 0.0) or inside_x:
			_passing_through = true
			_pass_dir = -1.0 if local_pos.x > 0.0 else 1.0
			col.disabled = true
			if get_parent() != null:
				VFX_ART.spawn_spark_burst(get_parent(), sam_center, Vector2(_pass_dir, -0.15).normalized(), 12, Color(0.86, 0.42, 1.0, 1.0), 0.95)
			var gm := get_node_or_null("/root/GameManager")
			if gm != null and gm.has_signal("notice") and _notice_cooldown <= 0.0:
				_notice_cooldown = 2.5
				gm.emit_signal("notice", "ĐÃ DASH QUA KHE HẸP! (Có kỹ năng mới là có đường mới để đi)")
			return

	col.disabled = true
	# Đường hầm thông thoáng dẫn sang Thang Máy R03
	if near_y and absf(local_pos.x) <= (half_w + 34.0) and _notice_cooldown <= 0.0:
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_signal("notice"):
			_notice_cooldown = 3.5
			gm.emit_signal("notice", "ỐNG THÔNG GIÓ HÀNH LANG — Lối sang Thang Máy R03!")

func _draw() -> void:
	var half_w: float = passage_width * 0.5
	var half_h: float = passage_height * 0.5
	var rect := Rect2(-half_w, -half_h, passage_width, passage_height)

	# Dark narrow ventilation/crevice background
	draw_rect(rect, Color(0.06, 0.02, 0.12, 0.92), true)

	# Upper & lower low-clearance mechanical plates (showing why Sam cannot stand/walk through)
	draw_rect(Rect2(-half_w, -half_h, passage_width, 16.0), Color(0.14, 0.08, 0.22, 0.96), true)
	draw_rect(Rect2(-half_w, half_h - 10.0, passage_width, 10.0), Color(0.14, 0.08, 0.22, 0.96), true)

	# Textured rim beams & volumetric vent slipstream (replaces flat vector chevrons)
	var pulse: float = 0.62 + 0.38 * sin(_t * 4.5)
	var top_tint := Color(0.86, 0.38, 1.0, 1.0)
	var bot_tint := Color(0.32, 0.92, 1.0, 1.0)
	var flow_tint := Color(0.92, 0.42, 1.0, 1.0) if _passing_through else Color(0.36, 0.94, 1.0, 1.0)
	VFX_ART.draw_energy_beam(self, Vector2(-half_w, -half_h + 16.0), Vector2(half_w, -half_h + 16.0), 10.0, top_tint, 0.62 * pulse)
	VFX_ART.draw_energy_beam(self, Vector2(-half_w, half_h - 10.0), Vector2(half_w, half_h - 10.0), 10.0, bot_tint, 0.62 * pulse)

	var slip_speed: float = 380.0 if _passing_through else 155.0
	var slip_step: float = 96.0
	var scroll: float = fposmod(_t * slip_speed, slip_step)
	var x: float = half_w - scroll
	while x > -half_w + 26.0:
		var seg_end := maxf(-half_w + 10.0, x - 78.0)
		var y_wave: float = sin(x * 0.025 + _t * 5.0) * 7.5
		var beam_a: float = (0.85 if _passing_through else 0.54) * pulse
		VFX_ART.draw_energy_beam(self, Vector2(x, y_wave), Vector2(seg_end, y_wave * 0.6), 20.0 if _passing_through else 15.0, flow_tint, beam_a)
		VFX_ART.draw_optical_flare(self, Vector2(seg_end, y_wave * 0.6), Vector2(36.0, 14.0), 0.0, flow_tint, beam_a * 0.78)
		x -= slip_step

	# Vertical-aligned portal mouth flares at both ends of the dash passage
	for side_x in [-half_w + 8.0, half_w - 8.0]:
		VFX_ART.draw_energy_beam(self, Vector2(side_x, -half_h + 16.0), Vector2(side_x, half_h - 10.0), 14.0, flow_tint, 0.48 * pulse)
		VFX_ART.draw_optical_flare(self, Vector2(side_x, 2.0), Vector2(passage_height * 0.92, 22.0), PI * 0.5, flow_tint, 0.62 * pulse)

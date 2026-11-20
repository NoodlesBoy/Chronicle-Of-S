@tool
extends Node2D

const SIDES := [-1.0, 1.0]
const CLAW_INDICES := [-1.0, 0.0, 1.0]
const VENT_OFFSETS := [Vector2(-18.0, -10.0), Vector2(18.0, -10.0), Vector2(-15.0, 8.0), Vector2(15.0, 8.0)]
var _wreck_poly := PackedVector2Array([
	Vector2(-105.0, -6.0),
	Vector2(-75.0, -68.0),
	Vector2(0.0, -82.0),
	Vector2(78.0, -64.0),
	Vector2(108.0, -6.0)
])

# Same 64-segment filled circle as CanvasItem.draw_circle, built once.
# Reuse GPU geometry instead of tessellating every aura and each orb layer per redraw.
static var _circle_mesh: ArrayMesh

var anim_time := 0.0
var facing := -1.0
var phase_num := 1
var action_state := "IDLE"
var state_progress := 0.0
var hurt_timer := 0.0
var dead := false

# Extra visual effects rendered in local space (shockwaves & plasma orbs)
var shockwaves: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var roar_ring_radius := 0.0
var roar_ring_alpha := 0.0

# Pre-allocated scratch buffers to avoid ~58 PackedVector2Array heap allocations per frame
var _buf3 := PackedVector2Array()
var _buf4 := PackedVector2Array()
var _buf5 := PackedVector2Array()
var _buf6 := PackedVector2Array()
var _buf8 := PackedVector2Array()
var _rim_buf := PackedVector2Array()

func _init() -> void:
	if _circle_mesh == null:
		var vertices := PackedVector3Array()
		var indices := PackedInt32Array()
		for i in range(64):
			var angle := TAU * float(i) / 64.0
			vertices.append(Vector3(cos(angle), sin(angle), 0.0))
		for i in range(1, 63):
			indices.append_array(PackedInt32Array([0, i, i + 1]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_INDEX] = indices
		_circle_mesh = ArrayMesh.new()
		_circle_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_buf3.resize(3)
	_buf4.resize(4)
	_buf5.resize(5)
	_buf6.resize(6)
	_buf8.resize(8)

func _ready() -> void:
	visibility_changed.connect(_sync_visibility_processing)
	_sync_visibility_processing()

func _sync_visibility_processing() -> void:
	set_process(is_visible_in_tree())

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	anim_time += dt * (9.5 if phase_num == 2 else 6.0)
	if hurt_timer > 0.0:
		hurt_timer = maxf(0.0, hurt_timer - dt)
	queue_redraw()

func sync_visuals(
	face_dir: float,
	cur_phase: int,
	cur_action: String,
	progress: float,
	is_dead: bool,
	waves: Array[Dictionary],
	orbs: Array[Dictionary],
	ring_r: float,
	ring_a: float
) -> void:
	if absf(face_dir) > 0.01:
		facing = signf(face_dir)
	phase_num = cur_phase
	action_state = cur_action
	state_progress = clampf(progress, 0.0, 1.0)
	dead = is_dead
	shockwaves = waves
	projectiles = orbs
	roar_ring_radius = ring_r
	roar_ring_alpha = ring_a

func play_hit() -> void:
	hurt_timer = 0.12
	queue_redraw()

func _fill4(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> PackedVector2Array:
	_buf4[0] = p0
	_buf4[1] = p1
	_buf4[2] = p2
	_buf4[3] = p3
	return _buf4

func _fill5(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2) -> PackedVector2Array:
	_buf5[0] = p0
	_buf5[1] = p1
	_buf5[2] = p2
	_buf5[3] = p3
	_buf5[4] = p4
	return _buf5

func _fill6(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2, p5: Vector2) -> PackedVector2Array:
	_buf6[0] = p0
	_buf6[1] = p1
	_buf6[2] = p2
	_buf6[3] = p3
	_buf6[4] = p4
	_buf6[5] = p5
	return _buf6

func _draw_beveled_plate(pts: PackedVector2Array, fill: Color, rim: Color, width := 2.0) -> void:
	draw_colored_polygon(pts, fill)
	var n := pts.size()
	if _rim_buf.size() != n + 1:
		_rim_buf.resize(n + 1)
	for i in range(n):
		_rim_buf[i] = pts[i]
	_rim_buf[n] = pts[0]
	draw_polyline(_rim_buf, rim, width, true)

func _draw_glow_vent(pos: Vector2, size: Vector2, angle: float, core_col: Color, halo_col: Color) -> void:
	var c := cos(angle)
	var s := sin(angle)
	var hx := Vector2(c, s) * size.x
	var hy := Vector2(-s, c) * size.y
	var hxh := hx * 1.45
	var hyh := hy * 1.45
	draw_colored_polygon(_fill4(pos - hxh - hyh, pos + hxh - hyh, pos + hxh + hyh, pos - hxh + hyh), halo_col)
	draw_colored_polygon(_fill4(pos - hx - hy, pos + hx - hy, pos + hx + hy, pos - hx + hy), core_col)

func _draw_gorilla_leg(side: float, hip: Vector2, foot_offset: Vector2, armor_white: Color, dark_metal: Color, rim_col: Color, glow_red: Color) -> void:
	var knee := hip + Vector2(side * 34.0, 18.0) + foot_offset * 0.4
	var ankle := hip + Vector2(side * 44.0, 52.0) + foot_offset

	draw_line(hip, knee, dark_metal, 24.0, true)

	_draw_beveled_plate(_fill6(
		hip + Vector2(-side * 8.0, -6.0),
		hip + Vector2(side * 26.0, -10.0),
		knee + Vector2(side * 18.0, -4.0),
		ankle + Vector2(side * 16.0, -6.0),
		ankle + Vector2(-side * 16.0, -4.0),
		knee + Vector2(-side * 14.0, 6.0)
	), armor_white, rim_col, 2.2)

	_draw_cached_circle(knee + Vector2(side * 2.0, -2.0), 10.5, Color(0.08, 0.10, 0.14, 1.0))
	draw_arc(knee + Vector2(side * 2.0, -2.0), 10.5, 0.0, TAU, 16, rim_col, 1.6, true)

	_draw_beveled_plate(_fill4(
		ankle + Vector2(-24.0, -8.0),
		ankle + Vector2(24.0, -8.0),
		ankle + Vector2(30.0, 8.0),
		ankle + Vector2(-30.0, 8.0)
	), armor_white.darkened(0.08), rim_col, 2.2)
	draw_line(ankle + Vector2(-18.0, 2.0), ankle + Vector2(18.0, 2.0), glow_red, 3.5, true)

func _draw_gorilla_arm(
	side: float,
	shoulder: Vector2,
	elbow: Vector2,
	wrist: Vector2,
	armor_white: Color,
	charcoal_armor: Color,
	dark_metal: Color,
	rim_col: Color,
	glow_red: Color,
	halo_red: Color
) -> void:
	draw_line(shoulder, elbow, dark_metal, 26.0, true)
	draw_line(elbow, wrist, dark_metal, 30.0, true)

	_draw_beveled_plate(_fill5(
		shoulder + Vector2(-side * 14.0, -26.0),
		shoulder + Vector2(side * 22.0, -20.0),
		elbow + Vector2(side * 20.0, -8.0),
		elbow + Vector2(-side * 12.0, 6.0),
		shoulder + Vector2(-side * 18.0, 8.0)
	), charcoal_armor, rim_col, 2.2)

	_draw_beveled_plate(_fill4(
		shoulder + Vector2(-side * 12.0, -22.0),
		shoulder + Vector2(side * 10.0, -16.0),
		shoulder + Vector2(side * 12.0, 6.0),
		shoulder + Vector2(-side * 14.0, 4.0)
	), armor_white, rim_col, 1.8)

	_draw_glow_vent(elbow + Vector2(-side * 4.0, 2.0), Vector2(6.5, 4.0), side * 0.3, glow_red, halo_red)

	var diff := wrist - elbow
	var arm_dir := diff.normalized() if diff.length_squared() > 1.0 else Vector2(0, 1)
	var arm_perp := Vector2(-arm_dir.y, arm_dir.x)
	_draw_beveled_plate(_fill4(
		elbow - arm_perp * 18.0,
		elbow + arm_perp * 20.0,
		wrist + arm_perp * 24.0 - arm_dir * 6.0,
		wrist - arm_perp * 20.0 - arm_dir * 6.0
	), armor_white, rim_col, 2.4)

	var mid_arm := elbow.lerp(wrist, 0.45)
	draw_line(mid_arm - arm_perp * 14.0, mid_arm + arm_perp * 15.0, charcoal_armor, 4.0, true)
	_draw_glow_vent(elbow.lerp(wrist, 0.72), Vector2(5.5, 3.2), arm_dir.angle(), glow_red, halo_red)

	_draw_beveled_plate(_fill4(
		wrist - Vector2(22.0, 8.0),
		wrist + Vector2(22.0, -8.0),
		wrist + Vector2(26.0, 10.0),
		wrist - Vector2(26.0, -10.0)
	), charcoal_armor, rim_col, 2.0)

	var claw_col := dark_metal.lightened(0.08)
	for c_idx in CLAW_INDICES:
		var cx: float = wrist.x + float(c_idx) * 13.0 + side * 3.0
		_draw_beveled_plate(_fill4(
			Vector2(cx - 5.5, wrist.y + 6.0),
			Vector2(cx + 5.5, wrist.y + 6.0),
			Vector2(cx + 4.0 - side * 3.0, wrist.y + 22.0),
			Vector2(cx - 4.5 - side * 3.0, wrist.y + 22.0)
		), claw_col, rim_col, 1.5)

func _draw() -> void:
	for w in shockwaves:
		var wx: float = w.get("x", 0.0)
		var wy: float = w.get("y", 0.0)
		var wh: float = w.get("h", 68.0)
		var ww: float = w.get("w", 34.0)
		var wpos := Vector2(wx, wy)
		draw_colored_polygon(_fill4(
			wpos + Vector2(-ww * 0.7, 0.0),
			wpos + Vector2(-ww * 0.25, -wh * 1.1),
			wpos + Vector2(ww * 0.25, -wh * 0.85),
			wpos + Vector2(ww * 0.7, 0.0)
		), Color(1.0, 0.12, 0.18, 0.45))
		_buf3[0] = wpos + Vector2(-ww * 0.42, 0.0)
		_buf3[1] = wpos + Vector2(0.0, -wh)
		_buf3[2] = wpos + Vector2(ww * 0.42, 0.0)
		draw_colored_polygon(_buf3, Color(1.0, 0.78, 0.68, 0.95))

	for orb in projectiles:
		var opos: Vector2 = orb.get("pos", Vector2.ZERO)
		var orad: float = orb.get("r", 14.0)
		_draw_cached_circle(opos, orad * 1.65, Color(1.0, 0.08, 0.16, 0.38))
		_draw_cached_circle(opos, orad, Color(1.0, 0.22, 0.26, 0.96))
		_draw_cached_circle(opos, orad * 0.52, Color(1.0, 0.92, 0.86, 1.0))

	if roar_ring_alpha > 0.01 and roar_ring_radius > 1.0:
		draw_arc(Vector2(0.0, -95.0), roar_ring_radius, 0.0, TAU, 48, Color(1.0, 0.16, 0.22, roar_ring_alpha), 8.0, true)
		_draw_cached_circle(Vector2(0.0, -95.0), roar_ring_radius, Color(1.0, 0.10, 0.16, roar_ring_alpha * 0.18))

	var pulse := 0.5 + 0.5 * sin(anim_time * 1.6)
	var is_p2 := phase_num >= 2

	var armor_white := Color(0.86, 0.88, 0.93, 1.0) if not is_p2 else Color(0.92, 0.82, 0.86, 1.0)
	var charcoal_armor := Color(0.22, 0.25, 0.32, 1.0) if not is_p2 else Color(0.26, 0.18, 0.24, 1.0)
	var dark_metal := Color(0.10, 0.12, 0.16, 1.0)
	var rim_col := Color(0.32, 0.36, 0.45, 1.0) if not is_p2 else Color(0.95, 0.24, 0.28, 1.0)
	var glow_red := Color(1.0, 0.14, 0.18, 1.0) if not is_p2 else Color(1.0, 0.26, 0.12, 1.0)
	var halo_red := Color(1.0, 0.06, 0.12, 0.42 + pulse * 0.18)

	if dead:
		_draw_beveled_plate(_wreck_poly, charcoal_armor.darkened(0.35), Color(0.25, 0.25, 0.30, 0.9), 2.5)
		_draw_cached_circle(Vector2(0.0, -44.0), 16.0, Color(0.35, 0.08, 0.10, 0.7))
		return

	var breath := sin(anim_time) * 3.5
	var torso_ofs := Vector2(0.0, breath)
	var left_wrist_ofs := Vector2.ZERO
	var right_wrist_ofs := Vector2.ZERO
	var left_foot_ofs := Vector2.ZERO
	var right_foot_ofs := Vector2.ZERO
	var head_ofs := Vector2(facing * 4.0, breath * 0.6)

	match action_state:
		"WALK":
			var stride := sin(anim_time * 1.8)
			torso_ofs = Vector2(0.0, absf(stride) * -6.0)
			left_wrist_ofs = Vector2(stride * 18.0, minf(0.0, stride * 16.0))
			right_wrist_ofs = Vector2(-stride * 18.0, minf(0.0, -stride * 16.0))
			left_foot_ofs = Vector2(-stride * 12.0, minf(0.0, -stride * 10.0))
			right_foot_ofs = Vector2(stride * 12.0, minf(0.0, stride * 10.0))
		"WINDUP_SLAM":
			var lift := ease(state_progress, -1.8)
			torso_ofs = Vector2(0.0, -18.0 * lift)
			left_wrist_ofs = Vector2(-24.0 * lift, -135.0 * lift)
			right_wrist_ofs = Vector2(24.0 * lift, -135.0 * lift)
			head_ofs += Vector2(0.0, -12.0 * lift)
		"SLAM_IMPACT":
			torso_ofs = Vector2(0.0, 18.0)
			left_wrist_ofs = Vector2(-12.0, 4.0)
			right_wrist_ofs = Vector2(12.0, 4.0)
		"WINDUP_CHARGE":
			torso_ofs = Vector2(-facing * 18.0, 14.0)
			if facing > 0.0:
				right_wrist_ofs = Vector2(28.0, -24.0)
				left_wrist_ofs = Vector2(-20.0, 2.0)
			else:
				left_wrist_ofs = Vector2(-28.0, -24.0)
				right_wrist_ofs = Vector2(20.0, 2.0)
		"CHARGE":
			var gallop := sin(anim_time * 3.2)
			torso_ofs = Vector2(facing * 16.0, 8.0 + absf(gallop) * -8.0)
			left_wrist_ofs = Vector2(gallop * 32.0, minf(0.0, gallop * 22.0))
			right_wrist_ofs = Vector2(-gallop * 32.0, minf(0.0, -gallop * 22.0))
		"LEAP_AIR":
			torso_ofs = Vector2(0.0, -10.0)
			left_wrist_ofs = Vector2(-26.0, -95.0)
			right_wrist_ofs = Vector2(26.0, -95.0)
			left_foot_ofs = Vector2(-8.0, -18.0)
			right_foot_ofs = Vector2(8.0, -18.0)
		"PHASE_ROAR", "REACTOR_BARRAGE":
			var shake := Vector2(sin(anim_time * 9.0) * 3.5, cos(anim_time * 7.0) * 2.5)
			torso_ofs = Vector2(0.0, -14.0) + shake
			left_wrist_ofs = Vector2(-38.0, -70.0) + shake
			right_wrist_ofs = Vector2(38.0, -70.0) - shake

	if is_p2:
		_draw_cached_circle(Vector2(0.0, -96.0) + torso_ofs, 118.0 + pulse * 10.0, Color(1.0, 0.08, 0.14, 0.14 + pulse * 0.06))

	var hip_center := Vector2(0.0, -62.0) + torso_ofs * 0.6
	var chest_center := Vector2(0.0, -108.0) + torso_ofs

	# 1. Rear Hunched Carapace & Heavy Legs
	_draw_beveled_plate(_fill6(
		chest_center + Vector2(-64.0, -34.0),
		chest_center + Vector2(-28.0, -58.0),
		chest_center + Vector2(28.0, -58.0),
		chest_center + Vector2(64.0, -34.0),
		chest_center + Vector2(52.0, 12.0),
		chest_center + Vector2(-52.0, 12.0)
	), dark_metal, rim_col, 2.2)

	_draw_gorilla_leg(-1.0, hip_center + Vector2(-18.0, 0.0), left_foot_ofs, armor_white, dark_metal, rim_col, glow_red)
	_draw_gorilla_leg(1.0, hip_center + Vector2(18.0, 0.0), right_foot_ofs, armor_white, dark_metal, rim_col, glow_red)

	# 2. Central Pelvis & Lower Ribcage Vents
	_draw_beveled_plate(_fill4(
		hip_center + Vector2(-28.0, -16.0),
		hip_center + Vector2(28.0, -16.0),
		hip_center + Vector2(18.0, 18.0),
		hip_center + Vector2(-18.0, 18.0)
	), armor_white.darkened(0.06), rim_col, 2.0)

	for side in SIDES:
		_draw_glow_vent(chest_center + Vector2(side * 48.0, 14.0), Vector2(10.0, 14.0), side * 0.35, glow_red, halo_red)

	# 3. Massive Armored Chest Frame & Cavernous Exposed Reactor Cavity
	_buf8[0] = chest_center + Vector2(-56.0, -28.0)
	_buf8[1] = chest_center + Vector2(-26.0, -44.0)
	_buf8[2] = chest_center + Vector2(26.0, -44.0)
	_buf8[3] = chest_center + Vector2(56.0, -28.0)
	_buf8[4] = chest_center + Vector2(46.0, 22.0)
	_buf8[5] = chest_center + Vector2(18.0, 42.0)
	_buf8[6] = chest_center + Vector2(-18.0, 42.0)
	_buf8[7] = chest_center + Vector2(-46.0, 22.0)
	_draw_beveled_plate(_buf8, armor_white, rim_col, 2.5)

	_draw_beveled_plate(_fill6(
		chest_center + Vector2(-32.0, -18.0),
		chest_center + Vector2(0.0, -28.0),
		chest_center + Vector2(32.0, -18.0),
		chest_center + Vector2(26.0, 14.0),
		chest_center + Vector2(0.0, 22.0),
		chest_center + Vector2(-26.0, 14.0)
	), Color(0.05, 0.04, 0.07, 1.0), Color(0.55, 0.12, 0.16, 1.0), 2.0)

	for v_ofs in VENT_OFFSETS:
		_draw_cached_circle(chest_center + v_ofs, 4.2, glow_red)

	var core_pos := chest_center + Vector2(0.0, -2.0)
	var core_scale := (1.28 if is_p2 else 1.0) + pulse * 0.18
	_draw_cached_circle(core_pos, 22.0 * core_scale, halo_red)
	draw_colored_polygon(_fill4(
		core_pos + Vector2(0.0, -13.0 * core_scale),
		core_pos + Vector2(15.0 * core_scale, 0.0),
		core_pos + Vector2(0.0, 13.0 * core_scale),
		core_pos + Vector2(-15.0 * core_scale, 0.0)
	), glow_red)
	draw_colored_polygon(_fill4(
		core_pos + Vector2(0.0, -7.5 * core_scale),
		core_pos + Vector2(9.0 * core_scale, 0.0),
		core_pos + Vector2(0.0, 7.5 * core_scale),
		core_pos + Vector2(-9.0 * core_scale, 0.0)
	), Color(1.0, 0.94, 0.86, 1.0))

	_draw_beveled_plate(_fill6(
		chest_center + Vector2(-38.0, 8.0),
		chest_center + Vector2(-18.0, 16.0),
		chest_center + Vector2(18.0, 16.0),
		chest_center + Vector2(38.0, 8.0),
		chest_center + Vector2(20.0, 38.0),
		chest_center + Vector2(-20.0, 38.0)
	), armor_white, rim_col, 2.0)

	# 4. Head
	var head_pos := chest_center + Vector2(0.0, -46.0) + head_ofs
	draw_line(head_pos + Vector2(0.0, -24.0), head_pos + Vector2(2.0, -48.0), Color(0.75, 0.35, 0.38, 1.0), 2.4, true)
	_draw_cached_circle(head_pos + Vector2(2.0, -49.0), 3.2, glow_red)

	_draw_cached_circle(head_pos + Vector2(0.0, -14.0), 22.0, halo_red)
	draw_colored_polygon(_fill6(
		head_pos + Vector2(-17.0, -8.0),
		head_pos + Vector2(-13.0, -22.0),
		head_pos + Vector2(0.0, -26.0),
		head_pos + Vector2(13.0, -22.0),
		head_pos + Vector2(17.0, -8.0),
		head_pos + Vector2(0.0, -2.0)
	), glow_red)
	draw_colored_polygon(_fill4(
		head_pos + Vector2(-11.0 + facing * 2.0, -12.0),
		head_pos + Vector2(0.0 + facing * 2.0, -18.0),
		head_pos + Vector2(11.0 + facing * 2.0, -12.0),
		head_pos + Vector2(0.0 + facing * 2.0, -8.0)
	), Color(1.0, 0.92, 0.82, 0.96))

	_draw_beveled_plate(_fill5(
		head_pos + Vector2(-19.0, -8.0),
		head_pos + Vector2(0.0, -3.0),
		head_pos + Vector2(19.0, -8.0),
		head_pos + Vector2(16.0, 12.0),
		head_pos + Vector2(-16.0, 12.0)
	), armor_white, rim_col, 2.0)
	draw_line(head_pos + Vector2(-9.0, 4.0), head_pos + Vector2(9.0, 4.0), dark_metal, 3.0, true)

	# 5. Colossal Left & Right Gorilla Arms
	var l_shoulder := chest_center + Vector2(-62.0, -22.0)
	var l_wrist := Vector2(-98.0, -22.0) + left_wrist_ofs
	var l_elbow := l_shoulder.lerp(l_wrist, 0.46) + Vector2(-18.0, -8.0)
	_draw_gorilla_arm(-1.0, l_shoulder, l_elbow, l_wrist, armor_white, charcoal_armor, dark_metal, rim_col, glow_red, halo_red)

	var r_shoulder := chest_center + Vector2(62.0, -22.0)
	var r_wrist := Vector2(98.0, -22.0) + right_wrist_ofs
	var r_elbow := r_shoulder.lerp(r_wrist, 0.46) + Vector2(18.0, -8.0)
	_draw_gorilla_arm(1.0, r_shoulder, r_elbow, r_wrist, armor_white, charcoal_armor, dark_metal, rim_col, glow_red, halo_red)

func _draw_cached_circle(center: Vector2, radius: float, color: Color) -> void:
	draw_mesh(_circle_mesh, null, Transform2D(0.0, Vector2(radius, radius), 0.0, center), color)

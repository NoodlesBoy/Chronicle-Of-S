extends SceneTree
# Adds a one-shot "dash" animation to Sam's 1911 run rig (sam_run_1911_rig.tscn), derived from
# the run cycle "run_refined", plus jet attachment markers for the VFX team.
#
# Game logic: the dash is powered by jet thrusters on the thigh and heel. The dash starts from the
# run (key 0 = run pose, and the game blends into it from the current run frame), then drops into a
# low running stride with BOTH boots on the ground: the near leg (F, drawn in front of the body)
# trails back-down so its two jets fire backward along the ground, the far leg (B) is planted in front.
# Body animation only: beams / afterimages are VFX work.
#
# Jet markers (Marker2D, children of the leg bones so they follow every pose):
#   JetThigh_F / JetHeel_F  (primary: near leg, fully visible)
#   JetThigh_B / JetHeel_B  (secondary: far leg, partly behind the body)
#   Marker +X axis = exhaust direction (backward during the lunge). Mirrors automatically when Sam faces left.
#
# Poses are ABSOLUTE screen directions of each bone in degrees
# (0 = forward/right, 90 = down, 180 = back/left, -90 = up); the script converts them to local
# bone rotations and lowers the hips until the lowest boot touches the ground line (y = 0).
# The dash ends on run_refined at RUN_EXIT_T, where Run resumes (sam_visuals.gd RUN_AFTER_DASH_T).
# Run (window needed for the preview): godot --path . --script res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/tools/build_sam_dash_anim.gd
#   add "-- --no-save" to only render the preview.

const RIG := "res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/scenes/actors/sam/sam_run_1911_rig.tscn"
const PREVIEW := "res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/tools/sam_dash_preview.png"
const RUN_ANIM := "run_refined"
const DASH_ANIM := "dash"
const LENGTH := 0.25        # matches sam.gd dash_duration
const RUN_EXIT_T := 0.375   # run_refined phase with the near leg back / far knee forward

const ORDER := [
	"root/hips/torso", "root/hips/torso/head",
	"root/hips/torso/arm_F_upper", "root/hips/torso/arm_F_upper/arm_F_lower",
	"root/hips/torso/arm_F_upper/arm_F_lower/hand_sword",
	"root/hips/torso/arm_B_upper", "root/hips/torso/arm_B_upper/arm_B_lower",
	"root/hips/thigh_F", "root/hips/thigh_F/shin_F", "root/hips/thigh_F/shin_F/foot_F",
	"root/hips/thigh_B", "root/hips/thigh_B/shin_B", "root/hips/thigh_B/shin_B/foot_B",
]

# torso, head, sword upper, sword fore, sword hand, free-arm upper, free-arm fore,
# NEAR thigh, shin, foot (F), FAR thigh, shin, foot (B)
var POSES := {
	# lunge: low running stride, forward lean; near leg back-down (boot on the ground, jets aim back),
	# far leg planted in front (its thigh angle is re-solved so that boot touches the ground too)
	"lunge":   [-48, -58, 178, 174, 168, 34, -8, 126, 150, 118, 40, 100, 80],
	# glide: held stride, slightly lower, so the hold is not frozen
	"glide":   [-50, -60, 176, 171, 165, 40, -12, 130, 154, 122, 38, 104, 84],
}
const FAR_THIGH := 10       # index of the far-leg thigh in a pose (solved for ground contact)
const KEY_LUNGE := 0.06
const KEY_GLIDE := 0.18

# Exhaust direction of each jet at the lunge pose, absolute degrees (180 = straight back).
const JET_DIR := {"thigh": 174.0, "heel": 180.0}
# Thigh jet: fraction along the thigh bone, and offset (rig px) toward the back of the thigh.
const THIGH_JET_ALONG := 0.62
const THIGH_JET_BACK := 30.0

var rig: Node2D

func _initialize() -> void:
	call_deferred("run")

func _bone(path: String, r: Node2D = null) -> Bone2D:
	return (r if r else rig).get_node("Skeleton2D/" + path) as Bone2D

func _apply(pose: Array, hip: Vector2) -> void:
	var hips := _bone("root/hips")
	hips.position = hip
	hips.rotation = 0.0
	for i in ORDER.size():
		var b := _bone(ORDER[i])
		b.global_rotation = deg_to_rad(float(pose[i])) - b.get_bone_angle()

func _lowest_boot() -> float:
	var lo := -1e9
	for n in ["root/hips/thigh_F/shin_F/foot_F/spr_foot_front", "root/hips/thigh_B/shin_B/foot_B/spr_foot_back"]:
		var s := rig.get_node("Skeleton2D/" + n) as Sprite2D
		var xf: Transform2D = rig.global_transform.affine_inverse() * s.global_transform
		var img := s.texture.get_image()
		if img.is_compressed():
			img.decompress()
		var r := img.get_used_rect()
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			lo = maxf(lo, (xf * Vector2(c)).y)  # sprites are not centered
	return lo

var _boot_pts := {}

# Opaque pixels of a boot sprite (every 2 px), cached per texture.
func _opaque_points(s: Sprite2D) -> PackedVector2Array:
	if _boot_pts.has(s.texture):
		return _boot_pts[s.texture]
	var img := s.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var pts := PackedVector2Array()
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.5:
				pts.append(Vector2(x, y))
	_boot_pts[s.texture] = pts
	return pts

# Lowest visible pixel (rig-space y) of one boot. side = "F" (near) or "B" (far).
func _boot_low(side: String) -> float:
	var n := "root/hips/thigh_F/shin_F/foot_F/spr_foot_front" if side == "F" else "root/hips/thigh_B/shin_B/foot_B/spr_foot_back"
	var s := rig.get_node("Skeleton2D/" + n) as Sprite2D
	var xf: Transform2D = rig.global_transform.affine_inverse() * s.global_transform
	var lo := -1e9
	for p in _opaque_points(s):
		lo = maxf(lo, (xf * p).y)
	return lo

# Both boots on the ground: hips lowered until the near (back) boot touches y = 0, then the far
# (front) thigh angle is bisected until the front boot touches y = 0 too.
func _capture(pose_name: String) -> Dictionary:
	var pose: Array = POSES[pose_name].duplicate()
	var hip := Vector2(0, -316)
	_apply(pose, hip)
	hip.y -= _boot_low("F")
	var lo_a := float(pose[FAR_THIGH]) - 45.0   # more forward → boot higher
	var hi_a := float(pose[FAR_THIGH]) + 45.0   # more downward → boot lower
	for i in 30:
		pose[FAR_THIGH] = (lo_a + hi_a) * 0.5
		_apply(pose, hip)
		if _boot_low("B") > 0.0:
			hi_a = pose[FAR_THIGH]
		else:
			lo_a = pose[FAR_THIGH]
	_apply(pose, hip)
	POSES[pose_name] = pose
	print(pose_name, ": hip y=%.1f  far thigh=%.1f°  boots F=%.1f B=%.1f" % [hip.y, pose[FAR_THIGH], _boot_low("F"), _boot_low("B")])
	return _read_pose()

func _read_pose() -> Dictionary:
	var vals := {"root/hips:position": _bone("root/hips").position, "root/hips:rotation": _bone("root/hips").rotation}
	for p in ORDER:
		vals[p + ":rotation"] = _bone(p).rotation
	return vals

func _capture_run(ap: AnimationPlayer, t: float) -> Dictionary:
	ap.play(RUN_ANIM); ap.seek(t, true); ap.pause()
	return _read_pose()

# Centre of the glowing ankle orb on a boot texture (cyan-white core pixels), in texture px.
func _orb_center(tex: Texture2D) -> Vector2:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var sum := Vector2.ZERO
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.9 and c.g > 0.85 and c.b > 0.9 and c.r < 0.75:
				sum += Vector2(x, y); n += 1
	return sum / n if n > 0 else Vector2(tex.get_size()) * 0.5

# Builds the 4 jet markers on `r` (assumed posed at the lunge). Returns {name: Marker2D}.
func _add_jets(r: Node2D, set_owner: bool) -> Dictionary:
	var out := {}
	for side in ["F", "B"]:
		var thigh := _bone("root/hips/thigh_" + side, r)
		var dir := Vector2.from_angle(thigh.global_rotation + thigh.get_bone_angle())
		# Back of the thigh (hamstring side): faces -x when the leg hangs straight down,
		# faces up/back when the leg trails behind.
		var back := Vector2(-dir.y, dir.x)
		var thigh_pos := thigh.global_position + dir * thigh.get_length() * THIGH_JET_ALONG + back * THIGH_JET_BACK
		out["JetThigh_" + side] = _make_marker(r, thigh, "JetThigh_" + side, thigh_pos, JET_DIR.thigh, set_owner)
		var foot := _bone("root/hips/thigh_%s/shin_%s/foot_%s" % [side, side, side], r)
		var spr := foot.get_node("spr_foot_front" if side == "F" else "spr_foot_back") as Sprite2D
		var heel_pos := spr.global_transform * _orb_center(spr.texture)
		out["JetHeel_" + side] = _make_marker(r, foot, "JetHeel_" + side, heel_pos, JET_DIR.heel, set_owner)
	return out

func _make_marker(r: Node2D, parent: Node2D, mname: String, global_pos: Vector2, dir_deg: float, set_owner: bool) -> Marker2D:
	var old := parent.get_node_or_null(mname)
	if old:
		parent.remove_child(old); old.free()
	var m := Marker2D.new()
	m.name = mname
	parent.add_child(m)
	m.global_position = global_pos
	m.global_rotation = deg_to_rad(dir_deg)
	if set_owner:
		m.owner = r
	return m

func _make_dash(run: Animation, keys: Array) -> Animation:
	var a := Animation.new()
	a.length = LENGTH
	a.loop_mode = Animation.LOOP_NONE
	a.step = 1.0 / 60.0
	var first: Dictionary = keys[0][1]
	for prop in first:
		var idx := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(idx, NodePath("Skeleton2D/" + prop))
		var is_rot: bool = String(prop).ends_with(":rotation")
		a.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC_ANGLE if is_rot else Animation.INTERPOLATION_CUBIC)
		a.value_track_set_update_mode(idx, Animation.UPDATE_CONTINUOUS)
		for k in keys:
			a.track_insert_key(idx, k[0], k[1][prop])
	# Remaining run tracks (sprite offsets, z_index, joint positions, shadow) held at their exit-phase value.
	for t in run.get_track_count():
		var path := run.track_get_path(t)
		var rel := String(path).trim_prefix("Skeleton2D/")
		if first.has(rel):
			continue
		var v: Variant
		var kind := run.track_get_type(t)
		if kind == Animation.TYPE_BEZIER:
			v = run.bezier_track_interpolate(t, RUN_EXIT_T)
		elif kind == Animation.TYPE_VALUE:
			v = run.value_track_interpolate(t, RUN_EXIT_T)
		else:
			continue
		var idx := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(idx, path)
		a.track_set_interpolation_type(idx, Animation.INTERPOLATION_NEAREST)
		a.value_track_set_update_mode(idx, run.value_track_get_update_mode(t) if kind == Animation.TYPE_VALUE else Animation.UPDATE_CONTINUOUS)
		a.track_insert_key(idx, 0.0, v)
	return a

func _install(ap: AnimationPlayer, anim: Animation) -> void:
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib.has_animation(DASH_ANIM):
		lib.remove_animation(DASH_ANIM)
	lib.add_animation(DASH_ANIM, anim)

func _pose_rig_at(r: Node2D, anim: String, t: float) -> void:
	var rap: AnimationPlayer = r.get_node("AnimationPlayer")
	rap.play(anim); rap.seek(t, true); rap.pause()

func _draw_jets(holder: Node2D, r: Node2D, jets: Dictionary, beam_len: float) -> void:
	for n in jets:
		var m: Marker2D = jets[n]
		var p := holder.to_local(m.global_position)
		var d := Vector2.from_angle(m.global_rotation)
		var primary: bool = n.ends_with("_F")
		var line := Line2D.new()
		line.width = 14.0 if primary else 8.0
		line.default_color = Color(0.3, 0.9, 1.0, 0.95) if primary else Color(0.3, 0.6, 1.0, 0.55)
		line.points = PackedVector2Array([p, p + d * beam_len])
		line.z_index = 50
		holder.add_child(line)
		var dot := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 12:
			pts.append(p + Vector2.from_angle(TAU * i / 12.0) * (16.0 if primary else 11.0))
		dot.polygon = pts
		dot.color = Color(1, 1, 0.3) if primary else Color(1, 0.6, 0.2)
		dot.z_index = 51
		holder.add_child(dot)

func run() -> void:
	rig = load(RIG).instantiate()
	var holder := Node2D.new()
	root.add_child(holder)
	holder.add_child(rig)
	var ap: AnimationPlayer = rig.get_node("AnimationPlayer")
	var run_anim: Animation = ap.get_animation(RUN_ANIM)

	# Starts and ends on the run stride (near leg back), so the dash comes out of the run and returns to it.
	var exit := _capture_run(ap, RUN_EXIT_T)
	var launch := exit.duplicate()
	ap.stop()
	var glide := _capture("glide")
	var lunge := _capture("lunge")   # last: rig stays posed at the lunge for the marker placement
	var dash := _make_dash(run_anim, [
		[0.0, launch],
		[KEY_LUNGE, lunge],
		[KEY_GLIDE, glide],
		[LENGTH, exit],
	])
	print("hip launch ", launch["root/hips:position"], " lunge ", lunge["root/hips:position"],
		" glide ", glide["root/hips:position"], " exit ", exit["root/hips:position"])

	# Marker local transforms, computed once at the lunge pose.
	var jets := _add_jets(rig, false)
	var jet_local := {}
	for n in jets:
		jet_local[n] = [String(rig.get_path_to(jets[n].get_parent())), jets[n].transform]
		print(n, " parent=", jet_local[n][0], " local=", jets[n].transform.origin, " rot=", rad_to_deg(jets[n].rotation))

	holder.queue_free()
	await process_frame

	# Preview row 1: big lunge with jet beams. Row 2: timeline (run, dash 0 → 0.25, run after dash).
	var big := Node2D.new()
	big.position = Vector2(330, 330); big.scale = Vector2(0.5, 0.5)
	root.add_child(big)
	var br: Node2D = load(RIG).instantiate()
	big.add_child(br)
	_install(br.get_node("AnimationPlayer"), dash.duplicate(true))
	_pose_rig_at(br, DASH_ANIM, KEY_LUNGE)
	var big_jets := _attach_saved_markers(br, jet_local)
	var gl := ColorRect.new()
	gl.color = Color(0.3, 0.6, 0.6); gl.position = Vector2(-600, 0); gl.size = Vector2(1200, 6)
	big.add_child(gl)
	await process_frame
	_draw_jets(big, br, big_jets, 420.0)
	var title := Label.new()
	title.text = "Dash (t=%.2f): 2 chân chạm đất  vàng = JetThigh_F / JetHeel_F  (cam = chân xa _B)" % KEY_LUNGE
	title.position = Vector2(620, 40)
	root.add_child(title)

	var shots := [[RUN_ANIM, 0.0, "run"], [DASH_ANIM, 0.0, "dash 0.00"], [DASH_ANIM, 0.03, "0.03"],
		[DASH_ANIM, KEY_LUNGE, "%.2f" % KEY_LUNGE], [DASH_ANIM, KEY_GLIDE, "%.2f" % KEY_GLIDE], [DASH_ANIM, 0.21, "0.21"], [DASH_ANIM, LENGTH, "0.25"],
		[RUN_ANIM, RUN_EXIT_T, "run sau dash"]]
	var cell := 1280.0 / shots.size()
	for i in shots.size():
		var h := Node2D.new()
		h.position = Vector2(cell * (i + 0.5), 640)
		h.scale = Vector2(0.17, 0.17)
		root.add_child(h)
		var g := ColorRect.new()
		g.color = Color(0.3, 0.6, 0.6); g.position = Vector2(-380, 0); g.size = Vector2(760, 6)
		h.add_child(g)
		var lbl := Label.new()
		lbl.text = shots[i][2]; lbl.position = Vector2(-200, 30); lbl.scale = Vector2(5, 5)
		h.add_child(lbl)
		var r: Node2D = load(RIG).instantiate()
		h.add_child(r)
		_install(r.get_node("AnimationPlayer"), dash.duplicate(true))
		_pose_rig_at(r, shots[i][0], shots[i][1])
		if shots[i][0] == DASH_ANIM:
			var js := _attach_saved_markers(r, jet_local)
			await process_frame
			_draw_jets(h, r, js, 300.0)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(PREVIEW)

	if "--no-save" in OS.get_cmdline_user_args():
		quit()
		return
	var save_rig: Node2D = load(RIG).instantiate()
	_install(save_rig.get_node("AnimationPlayer"), dash)
	_attach_saved_markers(save_rig, jet_local, true)
	var packed := PackedScene.new()
	packed.pack(save_rig)
	print("save ", ResourceSaver.save(packed, RIG))
	quit()

func _attach_saved_markers(r: Node2D, jet_local: Dictionary, set_owner := false) -> Dictionary:
	var out := {}
	for n in jet_local:
		var parent := r.get_node(jet_local[n][0])
		var old := parent.get_node_or_null(n)
		if old:
			parent.remove_child(old); old.free()
		var m := Marker2D.new()
		m.name = n
		m.transform = jet_local[n][1]
		parent.add_child(m)
		if set_owner:
			m.owner = r
		out[n] = m
	return out

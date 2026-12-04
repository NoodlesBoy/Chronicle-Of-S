extends SceneTree
## LEGACY (01/12/2026): the dash animation is now built by tools/make_dash_anim.py (on run_v4). Running this script
## rebuilds the rig from run_v3 and overwrites that dash; only use it to re-place the jet markers, then run
## `python tools/make_dash_anim.py` again.
## Builds scenes/actors/sam/sam_dash_v4_rig.tscn: Sam's Run V4 rig (assets/characters/sam/run_v4/sam_run_v4.tscn,
## run cycle "run_v3") + a one-shot "dash" animation + jet markers for the VFX team.
##
## Dash design (approved v2): starts from the run, drops into a low running stride with BOTH boots on the
## ground, then returns to the run. The near leg (F, drawn over the body) trails back-down so its thigh jet
## (on the orange thigh patch) and heel jet fire backward along the ground; the far leg (B) is planted in front.
## Body animation only: beams / afterimages are VFX work.
##
## Pose building:
##  - every run_v3 track is sampled at RUN EXIT phase (near leg back / far knee forward, found automatically);
##    the dash starts and ends on that frame, and the game/viewer resumes run_v3 there (root meta run_after_dash_t).
##  - upper body: small deltas on the run frame (torso leans further, head stays level, inner arm pumps forward).
##  - legs: absolute screen directions (0 = forward, 90 = down, 180 = back); hips are lowered until the near boot
##    touches the ground (y = 0) and the far thigh is solved so the far boot touches it too.
## Jet markers JetThigh_F/JetHeel_F (primary) and JetThigh_B/JetHeel_B: Marker2D on the leg bones, +X = exhaust.
##
## Run (window needed for the preview): godot --path . --script res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/tools/build_sam_dash_v4.gd  [-- --no-save]

const SRC := "res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/assets/characters/sam/run_v4/sam_run_v4.tscn"
const DST := "res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/scenes/actors/sam/sam_dash_v4_rig.tscn"
const PREVIEW := "res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/tools/sam_dash_v4_preview.png"
const RUN_ANIM := &"run_v3"
const DASH_ANIM := &"dash"
const LENGTH := 0.25        # = sam.gd dash_duration
const KEY_LUNGE := 0.06
const KEY_GLIDE := 0.18
const SK := "Skeleton2D/root/hips/"

# Upper-body deltas (local radians) on top of the run exit frame.
const UPPER := {
	"lunge": {"torso": 0.16, "torso/head": -0.12, "torso/arm_B_upper": -0.35, "torso/arm_B_upper/arm_B_lower": 0.15,
		"torso/arm_F_upper": 0.06},
	"glide": {"torso": 0.13, "torso/head": -0.10, "torso/arm_B_upper": -0.25, "torso/arm_B_upper/arm_B_lower": 0.10,
		"torso/arm_F_upper": 0.03},
}
# Legs, absolute degrees: near thigh, shin, foot (F) | far thigh (solved), shin, foot (B)
const LEGS := {
	"lunge": [126.0, 150.0, 118.0, 40.0, 100.0, 80.0],
	"glide": [130.0, 154.0, 122.0, 38.0, 104.0, 84.0],
}
const LEG_BONES := ["thigh_F", "thigh_F/shin_F", "thigh_F/shin_F/foot_F", "thigh_B", "thigh_B/shin_B", "thigh_B/shin_B/foot_B"]
const JET_DIR := {"thigh": 174.0, "heel": 180.0}

var rig: Node2D
var ap: AnimationPlayer
var run: Animation
var _pts := {}

func _initialize() -> void:
	call_deferred("_run")

func _bone(p: String) -> Bone2D:
	return rig.get_node(SK + p) as Bone2D

func _boot(side: String) -> Sprite2D:
	return rig.get_node(SK + ("thigh_F/shin_F/foot_F/spr_foot_front/v3" if side == "F" else "thigh_B/shin_B/foot_B/spr_foot_back/v3")) as Sprite2D

func _opaque(s: Sprite2D) -> PackedVector2Array:
	if _pts.has(s.texture):
		return _pts[s.texture]
	var img := s.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var out := PackedVector2Array()
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.5:
				out.append(Vector2(x, y))
	_pts[s.texture] = out
	return out

func _boot_low(side: String) -> float:
	var s := _boot(side)
	var xf: Transform2D = rig.global_transform.affine_inverse() * s.global_transform
	var lo := -1e9
	for p in _opaque(s):
		lo = maxf(lo, (xf * p).y)
	return lo

## Back of the heel on the boot texture: leftmost opaque pixels in the lower third (toe points right).
func _heel_px(s: Sprite2D) -> Vector2:
	var img := s.texture.get_image()
	if img.is_compressed():
		img.decompress()
	var h := img.get_height()
	var best := Vector2(1e9, 0)
	var ys := 0.0
	var n := 0
	for y in range(int(h * 0.6), h):
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				if x < best.x - 1:
					best = Vector2(x, y); ys = y; n = 1
				elif absf(x - best.x) <= 1:
					ys += y; n += 1
				break
	return Vector2(best.x + 6.0, ys / maxf(n, 1))

func _abs_deg(b: Bone2D) -> float:
	return rad_to_deg(b.global_rotation + b.get_bone_angle())

func _set_abs(b: Bone2D, deg: float) -> void:
	b.global_rotation = deg_to_rad(deg) - b.get_bone_angle()

## Seeks the run, returns {track index: value} for every run track at time t.
func _sample_run(t: float) -> Dictionary:
	var out := {}
	for i in run.get_track_count():
		if run.track_get_type(i) == Animation.TYPE_VALUE:
			out[i] = run.value_track_interpolate(i, t)
	return out

func _pose_run(t: float) -> void:
	ap.play(RUN_ANIM); ap.seek(t, true); ap.pause()

## Reads the current rig state for every run track.
func _read_tracks() -> Dictionary:
	var out := {}
	for i in run.get_track_count():
		if run.track_get_type(i) != Animation.TYPE_VALUE:
			continue
		var path := run.track_get_path(i)
		var node := rig.get_node(NodePath(path.get_concatenated_names()))
		out[i] = node.get_indexed(NodePath(path.get_concatenated_subnames()))
	return out

## Near leg back / far knee forward: maximise (near thigh dir - far thigh dir).
func _find_exit_t() -> float:
	var best_t := 0.0
	var best := -1e9
	var steps := 84
	for k in steps:
		var t := run.length * k / steps
		_pose_run(t)
		var sc := _abs_deg(_bone("thigh_F")) - _abs_deg(_bone("thigh_B"))
		if sc > best:
			best = sc; best_t = t
	return best_t

func _make_pose(name: String, exit_t: float) -> Dictionary:
	_pose_run(exit_t)
	for p in UPPER[name]:
		var b := _bone(p)
		b.rotation += UPPER[name][p]
	var legs: Array = LEGS[name].duplicate()
	var hips := _bone("")
	var apply_legs := func():
		for i in LEG_BONES.size():
			_set_abs(_bone(LEG_BONES[i]), legs[i])
	apply_legs.call()
	hips.position.y -= _boot_low("F")
	apply_legs.call()
	var lo: float = legs[3] - 45.0
	var hi: float = legs[3] + 45.0
	for i in 30:
		legs[3] = (lo + hi) * 0.5
		apply_legs.call()
		if _boot_low("B") > 0.0:
			hi = legs[3]
		else:
			lo = legs[3]
	apply_legs.call()
	print("%s: hips y=%.1f far thigh=%.1f boots F=%.1f B=%.1f" % [name, hips.position.y, legs[3], _boot_low("F"), _boot_low("B")])
	return _read_tracks()

func _make_dash(keys: Array) -> Animation:
	var a := Animation.new()
	a.length = LENGTH
	a.loop_mode = Animation.LOOP_NONE
	a.step = 1.0 / 60.0
	for i in run.get_track_count():
		if run.track_get_type(i) != Animation.TYPE_VALUE:
			continue
		var idx := a.add_track(Animation.TYPE_VALUE)
		var path := run.track_get_path(i)
		a.track_set_path(idx, path)
		var first: Variant = keys[0][1][i]
		var varies := false
		for k in keys:
			if not _same(k[1][i], first):
				varies = true
		var discrete := first is int or first is bool
		if discrete or not varies:
			a.track_set_interpolation_type(idx, Animation.INTERPOLATION_NEAREST)
			a.value_track_set_update_mode(idx, Animation.UPDATE_DISCRETE if discrete else Animation.UPDATE_CONTINUOUS)
			a.track_insert_key(idx, 0.0, first)
			continue
		# same interpolation family as run_v3 (blending Run <-> Dash warns when they differ); cubic for smoothness
		var it := run.track_get_interpolation_type(i)
		var angle := it == Animation.INTERPOLATION_LINEAR_ANGLE or it == Animation.INTERPOLATION_CUBIC_ANGLE
		a.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC_ANGLE if angle else Animation.INTERPOLATION_CUBIC)
		a.value_track_set_update_mode(idx, Animation.UPDATE_CONTINUOUS)
		for k in keys:
			a.track_insert_key(idx, k[0], k[1][i])
	return a

func _same(a: Variant, b: Variant) -> bool:
	if a is float and b is float:
		return absf(a - b) < 1e-5
	if a is Vector2 and b is Vector2:
		return (a - b).length() < 1e-4
	return a == b

func _make_marker(parent: Node2D, mname: String, gpos: Vector2, deg: float) -> Marker2D:
	var m := Marker2D.new()
	m.name = mname
	parent.add_child(m)
	m.global_position = gpos
	m.global_rotation = deg_to_rad(deg)
	return m

## Jet markers at the current (lunge) pose; returns {name: [parent path, local transform]}.
func _jets() -> Dictionary:
	var out := {}
	for side in ["F", "B"]:
		var thigh := _bone("thigh_" + side)
		var patch := thigh.get_node("spr_thigh_patch_" + ("front" if side == "F" else "back")) as Sprite2D
		var pc := patch.global_transform * (patch.texture.get_size() * 0.5)
		var m := _make_marker(thigh, "JetThigh_" + side, pc, JET_DIR.thigh)
		out[m.name] = [String(rig.get_path_to(thigh)), m.transform]
		m.free()
		var foot := _bone("thigh_%s/shin_%s/foot_%s" % [side, side, side])
		var boot := _boot(side)
		var hp := boot.global_transform * _heel_px(boot)
		m = _make_marker(foot, "JetHeel_" + side, hp, JET_DIR.heel)
		out[m.name] = [String(rig.get_path_to(foot)), m.transform]
		m.free()
	return out

func _attach_jets(r: Node, jets: Dictionary, owner_node: Node = null) -> Dictionary:
	var out := {}
	for n in jets:
		var parent := r.get_node(jets[n][0])
		var old := parent.get_node_or_null(NodePath(String(n)))
		if old:
			parent.remove_child(old); old.free()
		var m := Marker2D.new()
		m.name = n
		m.transform = jets[n][1]
		parent.add_child(m)
		if owner_node:
			m.owner = owner_node
		out[n] = m
	return out

## Strip what the dash rig does not need: the run demo script (Space/arrow input), hidden reference sprites.
func _clean(r: Node) -> void:
	r.set_script(null)
	for p in ["Run", SK + "torso/head/hair/spr_hair_strand"]:
		var n := r.get_node_or_null(p)
		if n:
			n.get_parent().remove_child(n)
			n.free()

func _install(r: Node, dash: Animation) -> void:
	var rap: AnimationPlayer = r.get_node("AnimationPlayer")
	var lib: AnimationLibrary = rap.get_animation_library(&"")
	if lib.has_animation(DASH_ANIM):
		lib.remove_animation(DASH_ANIM)
	lib.add_animation(DASH_ANIM, dash)
	rap.autoplay = RUN_ANIM

func _draw_jets(holder: Node2D, jets: Dictionary, beam: float) -> void:
	for n in jets:
		var m: Marker2D = jets[n]
		var p := holder.to_local(m.global_position)
		var d := Vector2.from_angle(m.global_rotation)
		var main: bool = n.ends_with("_F")
		var l := Line2D.new()
		l.width = 14.0 if main else 8.0
		l.default_color = Color(0.3, 0.9, 1.0, 0.95) if main else Color(0.3, 0.6, 1.0, 0.5)
		l.points = PackedVector2Array([p, p + d * beam])
		l.z_index = 50
		holder.add_child(l)
		var dot := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 12:
			pts.append(p + Vector2.from_angle(TAU * i / 12.0) * (16.0 if main else 11.0))
		dot.polygon = pts
		dot.color = Color(1, 1, 0.3) if main else Color(1, 0.6, 0.2)
		dot.z_index = 51
		holder.add_child(dot)

func _rig_at(parent: Node2D, dash: Animation, jets: Dictionary, anim: StringName, t: float) -> Dictionary:
	var r: Node2D = load(SRC).instantiate()
	_clean(r)
	parent.add_child(r)
	_install(r, dash.duplicate(true))
	var rap: AnimationPlayer = r.get_node("AnimationPlayer")
	rap.play(anim); rap.seek(t, true); rap.pause()
	return _attach_jets(r, jets)

func _run() -> void:
	rig = load(SRC).instantiate()
	_clean(rig)
	root.add_child(rig)
	ap = rig.get_node("AnimationPlayer")
	run = ap.get_animation(RUN_ANIM)
	var exit_t := _find_exit_t()
	print("run_v3 length=%.3f exit phase t=%.3f" % [run.length, exit_t])
	_pose_run(exit_t)
	var exit := _read_tracks()
	var glide := _make_pose("glide", exit_t)
	var lunge := _make_pose("lunge", exit_t)   # last: rig stays at the lunge for the markers
	var jets := _jets()
	for n in jets:
		print(n, " on ", jets[n][0].trim_prefix(SK), " at ", jets[n][1].origin)
	var dash := _make_dash([[0.0, exit], [KEY_LUNGE, lunge], [KEY_GLIDE, glide], [LENGTH, exit]])
	rig.queue_free()
	await process_frame

	# preview: big pose + timeline
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.14); bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var big := Node2D.new()
	big.position = Vector2(330, 420); big.scale = Vector2(0.55, 0.55)
	root.add_child(big)
	var gl := ColorRect.new()
	gl.color = Color(0.3, 0.6, 0.6); gl.position = Vector2(-560, 0); gl.size = Vector2(1120, 6)
	big.add_child(gl)
	var bj := _rig_at(big, dash, jets, DASH_ANIM, KEY_LUNGE)
	await process_frame
	_draw_jets(big, bj, 420.0)
	var title := Label.new()
	title.text = "Dash V4 (t=%.2f): 2 chan cham dat  vang = JetThigh_F / JetHeel_F (cam = chan xa)" % KEY_LUNGE
	title.position = Vector2(640, 40)
	root.add_child(title)
	var shots := [[RUN_ANIM, exit_t, "run"], [DASH_ANIM, 0.0, "dash 0.00"], [DASH_ANIM, 0.03, "0.03"],
		[DASH_ANIM, KEY_LUNGE, "%.2f" % KEY_LUNGE], [DASH_ANIM, KEY_GLIDE, "%.2f" % KEY_GLIDE],
		[DASH_ANIM, 0.21, "0.21"], [DASH_ANIM, LENGTH, "0.25"], [RUN_ANIM, fmod(exit_t + 0.1, run.length), "run sau dash"]]
	var cell := 1280.0 / shots.size()
	for i in shots.size():
		var h := Node2D.new()
		h.position = Vector2(cell * (i + 0.5), 690)
		h.scale = Vector2(0.2, 0.2)
		root.add_child(h)
		var g := ColorRect.new()
		g.color = Color(0.3, 0.6, 0.6); g.position = Vector2(-300, 0); g.size = Vector2(600, 5)
		h.add_child(g)
		var lbl := Label.new()
		lbl.text = shots[i][2]; lbl.position = Vector2(-150, 10); lbl.scale = Vector2(4, 4)
		h.add_child(lbl)
		var js := _rig_at(h, dash, jets, shots[i][0], shots[i][1])
		if shots[i][0] == DASH_ANIM:
			await process_frame
			_draw_jets(h, js, 300.0)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(PREVIEW)

	if "--no-save" in OS.get_cmdline_user_args():
		quit()
		return
	var out: Node2D = load(SRC).instantiate()
	_clean(out)
	_install(out, dash)
	_attach_jets(out, jets, out)
	out.set_meta(&"run_after_dash_t", exit_t)
	out.set_meta(&"dash_key_lunge", KEY_LUNGE)
	out.set_meta(&"dash_key_glide", KEY_GLIDE)
	var packed := PackedScene.new()
	packed.pack(out)
	print("save ", DST, " -> ", ResourceSaver.save(packed, DST))
	quit()

extends SceneTree
# Renders Sam's 1911 run cycle (run_refined) at 8 evenly spaced times and prints each bone's
# absolute screen direction in degrees (0 = forward/right, 90 = down). Used to pick dash source poses.
# Run (window needed): godot --path . --script res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/tools/preview_sam_run_cycle.gd

const RIG := "res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/scenes/actors/sam/sam_run_1911_rig.tscn"
const PREVIEW := "res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/tools/sam_run_cycle_preview.png"
const ANIM := "run_refined"
const BONES := [
	"root/hips", "root/hips/torso", "root/hips/torso/head",
	"root/hips/torso/arm_F_upper", "root/hips/torso/arm_F_upper/arm_F_lower",
	"root/hips/torso/arm_F_upper/arm_F_lower/hand_sword",
	"root/hips/torso/arm_B_upper", "root/hips/torso/arm_B_upper/arm_B_lower",
	"root/hips/thigh_F", "root/hips/thigh_F/shin_F", "root/hips/thigh_F/shin_F/foot_F",
	"root/hips/thigh_B", "root/hips/thigh_B/shin_B", "root/hips/thigh_B/shin_B/foot_B",
]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var count := 8
	var cell := 1280.0 / count
	var length := 0.75
	for i in count:
		var h := Node2D.new()
		h.position = Vector2(cell * (i + 0.5), 560)
		h.scale = Vector2(0.2, 0.2)
		root.add_child(h)
		var g := ColorRect.new()
		g.color = Color(0.3, 0.6, 0.6); g.position = Vector2(-400, 0); g.size = Vector2(800, 6)
		h.add_child(g)
		var lbl := Label.new()
		lbl.text = "t=%.3f" % (length * i / count)
		lbl.position = Vector2(-200, 40); lbl.scale = Vector2(5, 5)
		h.add_child(lbl)
		var r: Node2D = load(RIG).instantiate()
		h.add_child(r)
		var ap: AnimationPlayer = r.get_node("AnimationPlayer")
		ap.play(ANIM); ap.seek(length * i / count, true); ap.pause()
	for i in 4:
		await process_frame
	for i in count:
		var r: Node2D = root.get_child(root.get_child_count() - count + i).get_child(2)
		var line := "t=%.3f " % (length * i / count)
		for b in BONES:
			var bone := r.get_node("Skeleton2D/" + b) as Bone2D
			line += "%s=%d " % [b.get_file(), roundi(rad_to_deg(bone.global_rotation + bone.get_bone_angle()))]
		line += "hip=%s" % str((r.get_node("Skeleton2D/root/hips") as Node2D).position)
		print(line)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(PREVIEW)
	quit()

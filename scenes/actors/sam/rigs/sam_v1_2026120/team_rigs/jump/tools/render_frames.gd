extends SceneTree
## Render từng frame của một animation ra PNG + in độ cao đáy bàn chân (y > 0 = lún dưới đất).
## Chạy (KHÔNG dùng --headless, cần GPU):
##   Godot.exe --path <project> --script res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/jump/tools/render_frames.gd -- anim=run_to_jump out=D:/thu_muc
## Mặc định: anim=run_to_jump, out=<project>/renders/<anim>/

var scene: Node2D
var ap: AnimationPlayer
var out := ""
var anim_name := "run_to_jump"
var times: Array = []
var frame := 0
var wait := 0
var foot_pts := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("anim="):
			anim_name = a.substr(5)
		elif a.begins_with("out="):
			out = a.substr(4)
	if out == "":
		out = ProjectSettings.globalize_path("res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/jump/renders/" + anim_name)
	if not out.ends_with("/"):
		out += "/"
	DirAccess.make_dir_recursive_absolute(out)
	scene = (load("res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/jump/sam_jump.tscn") as PackedScene).instantiate()
	scene.set_script(null)
	root.add_child(scene)
	ap = scene.get_node("AnimationPlayer")
	ap.autoplay = ""
	var anim := ap.get_animation(anim_name)
	var t := 0.0
	while t <= anim.length + 0.0001:
		times.append(t)
		t += 1.0 / 24.0
	ap.play(anim_name)
	ap.pause()
	for n in ["Foot_F", "Foot_B"]:
		var s: Sprite2D = scene.get_node("Parts/" + n)
		var img := Image.load_from_file(ProjectSettings.globalize_path(s.texture.resource_path))
		var pts := PackedVector2Array()
		var sz := Vector2(img.get_width(), img.get_height())
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					pts.append(Vector2(x + 0.5, y + 0.5) - sz * 0.5)
		foot_pts[n] = pts


func _process(_d: float) -> bool:
	if frame >= times.size():
		print("render_frames: %d frames -> %s" % [times.size(), out])
		return true
	if wait == 0:
		ap.seek(times[frame], true)
		wait = 3
		return false
	wait -= 1
	if wait > 0:
		return false
	root.get_texture().get_image().save_png(out + "f_%02d.png" % frame)
	var line := "f%02d t=%.3f pelvis=%s" % [frame, times[frame], str(scene.get_node("Skeleton2D/Root/Pelvis").global_position.round())]
	for n in foot_pts:
		var s: Sprite2D = scene.get_node("Parts/" + n)
		var low := -INF
		var lx := 0.0
		for q in foot_pts[n]:
			var w: Vector2 = s.global_transform * q
			if w.y > low:
				low = w.y
				lx = w.x
		line += "  %s day=(%.0f, %.1f)" % [n, lx, low]
	print(line)
	frame += 1
	return false

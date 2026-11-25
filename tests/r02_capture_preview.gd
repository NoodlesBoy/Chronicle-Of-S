extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.set_meta("s1_color_unlocked", true)
		gm.set_meta("s1_intro_shown", true)
		gm.set_meta("r02_checkpoint_intro_shown", true)
	set_meta("opening_start_room", "Hanoi_R02")
	var packed := load("res://scenes/main/main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	await _wait_frames(4)

	var sam := main.get_node("Actors/Sam") as CharacterBody2D
	var cam := main.get_node("CameraRig/FollowCamera")
	var out_dir := "C:/Users/Noodles/.gemini/antigravity/brain/ecf676a0-db6d-4016-8a76-678ba7e38d45/scratch"
	DirAccess.make_dir_recursive_absolute(out_dir)

	# Shot 1: West Wing Mid-Tier (moving platforms, laser, crawler, spike trench)
	sam.global_position = Vector2(560.0, 720.0)
	if cam and cam.has_method("snap_to_target"):
		cam.snap_to_target(Vector2(660.0, 780.0))
	await _wait_frames(6)
	_save_shot(out_dir + "/r02_west_mid.png")

	# Shot 2: Upper Wing Ascent & Portal_To_R03
	sam.global_position = Vector2(460.0, 160.0)
	if cam and cam.has_method("snap_to_target"):
		cam.snap_to_target(Vector2(660.0, 260.0))
	await _wait_frames(6)
	_save_shot(out_dir + "/r02_upper_exit.png")

	print("PASS: Captured R02 screenshots")
	quit(0)


func _wait_frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _save_shot(path: String) -> void:
	var img := root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(path)

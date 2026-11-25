extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	set_meta("opening_start_room", "Danang_R06")
	var packed := load("res://scenes/main/main.tscn") as PackedScene
	var main := packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await process_frame

	var sam := main.get_node("Actors/Sam") as CharacterBody2D
	var cam := main.get_node("CameraRig/FollowCamera")
	var room := main.get("current_room") as Node2D
	var out_dir := "C:/Users/Noodles/.gemini/antigravity/brain/ecf676a0-db6d-4016-8a76-678ba7e38d45/scratch"
	DirAccess.make_dir_recursive_absolute(out_dir)

	# Shot 1: Zone 1 - Golden Shore Entry
	sam.global_position = Vector2(260.0, 560.0)
	if cam and cam.has_method("snap_to_target"):
		cam.snap_to_target(Vector2(460.0, 420.0))
	await _wait_frames(6)
	_save_shot(out_dir + "/r06_v2_zone1.png")

	# Shot 2: Zone 2 - Spacious Lagoon Crossing (x = 3200)
	sam.global_position = Vector2(3200.0, 390.0)
	if cam and cam.has_method("snap_to_target"):
		cam.snap_to_target(Vector2(3320.0, 400.0))
	await _wait_frames(6)
	_save_shot(out_dir + "/r06_v2_zone2.png")

	# Shot 3: Zone 3 - Tiki Combat Arena (trigger Wave 1 + view raised TikiGateRight)
	sam.global_position = Vector2(5180.0, 520.0)
	var gauntlet := room.get_node_or_null("R06BeachGauntlet")
	if gauntlet:
		gauntlet.call("start_gauntlet")
	if cam and cam.has_method("snap_to_target"):
		cam.snap_to_target(Vector2(5480.0, 400.0))
	await _wait_frames(30)
	_save_shot(out_dir + "/r06_v2_zone3.png")

	print("PASS: Captured 3 R06 v2 screenshots")
	quit(0)


func _wait_frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _save_shot(path: String) -> void:
	var img := root.get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png(path)

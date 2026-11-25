extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	set_meta("opening_start_room", "Danang_R06")
	var packed := load("res://scenes/main/main.tscn") as PackedScene
	if packed == null:
		push_error("FAIL: Could not load res://scenes/main/main.tscn")
		quit(1)
		return

	var main := packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await process_frame

	var sam := main.get_node_or_null("Actors/Sam") as CharacterBody2D
	if sam == null:
		push_error("FAIL: Sam not found in main.tscn")
		quit(1)
		return

	var room := main.get("current_room") as Node2D
	if room == null or room.get("room_id") != "Danang_R06":
		push_error("FAIL: Current room is not Danang_R06")
		quit(1)
		return

	var bounds: Rect2 = room.get("camera_bounds")
	if bounds.size.x < 8400.0:
		push_error("FAIL: Expected camera_bounds width >= 8400, got %s" % str(bounds.size.x))
		quit(1)
		return

	var gm := root.get_node_or_null("GameManager")
	if gm and bool(sam.get("double_jump_enabled")) != gm.has_skill("double_jump"):
		push_error("FAIL: Sam skills should follow Map 1 GameManager unlocks")
		quit(1)
		return

	var gauntlet := room.get_node_or_null("R06BeachGauntlet")
	if gauntlet == null:
		push_error("FAIL: R06BeachGauntlet missing")
		quit(1)
		return

	gauntlet.call("start_gauntlet")
	await process_frame
	await process_frame

	var active_enemies: Array = gauntlet.get("_active_enemies")
	if active_enemies.size() != 5:
		push_error("FAIL: Expected 5 enemies in Gauntlet Wave 1, got %d" % active_enemies.size())
		quit(1)
		return

	print("PASS: R06 8400px loaded with Map 1 controller, bounds=%s, wave1=%d" % [str(bounds), active_enemies.size()])
	quit(0)

extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func run_checks() -> void:
	if not check(ResourceLoader.exists("res://scenes/vfx/quiz_feedback.gd"), "Quiz needs an input-transparent paused-safe feedback overlay"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var player = load("res://scenes/actors/sam/sam.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.combat.set_physics_process(false)
	var gm = root.get_node("GameManager")
	gm.unlocked_skills.erase("dash")
	var q = load("res://resources/progression/upgrades/dash.tres")
	var panel = load("res://scenes/progression/upgrades/quiz_panel.tscn").instantiate()
	world.add_child(panel)
	panel.open(q,player)
	var vfx = panel.get_node("QuizVFX")
	if not check(paused and not panel.can_close and vfx.mouse_filter == Control.MOUSE_FILTER_IGNORE, "VFX cannot capture clicks or bypass the quiz close delay"): return
	var age: float = vfx.age
	await create_timer(0.06,true).timeout
	if not check(vfx.age > age, "Quiz VFX animates while the game is paused"): return
	var gold_before: int = gm.gold
	var wrong := 0 if q.correct_answer != 1 else 1
	panel.submit(wrong)
	if not check(vfx.last_result == "wrong" and not panel.finished and gm.gold == gold_before, "Wrong feedback does not lock answers or award gold"): return
	panel._move_answer_focus(1)
	if not check(panel.selected_answer_index == 1, "Existing keyboard navigation is preserved"): return
	panel.submit(q.correct_answer-1)
	panel.submit(q.correct_answer-1)
	if not check(vfx.last_result == "correct" and panel.finished and gm.gold == gold_before+10, "Correct feedback preserves exactly one skill reward"): return
	panel.close()
	if not check(panel.is_inside_tree(), "Early close remains blocked"): return
	panel.can_close = true
	panel.close()
	await process_frame
	await process_frame
	if not check(not paused and not is_instance_valid(vfx), "Closing restores play and removes the overlay"): return
	var review = load("res://scenes/progression/upgrades/quiz_panel.tscn").instantiate()
	world.add_child(review)
	var questions: Array[UpgradeQuestion] = [q,q]
	review.open_review(questions,player)
	review.can_close = true
	review.submit(q.correct_answer-1)
	review.close()
	if not check(not review.finished and review.get_node("QuizVFX").last_result.is_empty() and review.review_index == 1, "Review question change resets VFX without changing flow"): return
	review.submit(q.correct_answer-1)
	review.close()
	await process_frame
	await process_frame
	if not check(gm.gold == gold_before+20 and not paused, "Review still awards five gold per correct answer"): return
	print("PASS: pause-safe transparent quiz overlay, wrong/correct, close lock, navigation, rewards and review reset")
	world.queue_free()
	await process_frame
	await process_frame
	quit()

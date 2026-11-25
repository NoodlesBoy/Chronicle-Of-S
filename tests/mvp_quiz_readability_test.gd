extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func run() -> void:
	var world := Node2D.new(); root.add_child(world); current_scene = world
	var p = load("res://scenes/actors/sam/sam.tscn").instantiate(); world.add_child(p)
	p.set_physics_process(false); p.combat.set_physics_process(false)
	var gm = root.get_node("GameManager"); gm.unlocked_skills.erase("dash")
	var q = load("res://resources/progression/upgrades/dash.tres")
	var panel = load("res://scenes/progression/upgrades/quiz_panel.tscn").instantiate(); world.add_child(panel); panel.open(q,p)
	await process_frame; await process_frame
	var b: Button = panel.answers_box.get_child(1)
	b.mouse_entered.emit()
	check(panel.selected_answer_index == 1 and b.has_focus(),"Mouse hover, visible focus and keyboard confirm identify the same answer")
	var feedback = panel.get_node("QuizVFX")
	if not feedback.has_method("focused_answer"):
		push_error("Quiz decoration must follow the actual enabled keyboard focus")
		panel.can_close = true; panel.close()
		game_cleanup(world); return
	check(feedback.focused_answer() == b,"Hovered answer owns its focus decoration")
	panel.close_button.disabled = false; panel.close_button.grab_focus()
	check(feedback.focused_answer() == null,"Moving to Close removes the answer focus decoration")
	b.grab_focus(); b.disabled = true
	check(feedback.focused_answer() == null,"Disabled answers cannot retain focus decoration")
	b.disabled = false; b.grab_focus()
	var wrong := 0 if q.correct_answer != 1 else 1
	var before: int = gm.gold
	panel.submit(wrong)
	feedback._process(1.5)
	check(feedback.has_method("result_alpha") and feedback.call("result_alpha") > 0.5,"Wrong-answer color/symbol remains readable after the initial pulse")
	check(not panel.finished and gm.gold == before,"Wrong feedback leaves retries and rewards unchanged")
	panel._move_answer_focus(-1)
	check(panel.selected_answer_index == 0,"Keyboard can take over after mouse selection")
	panel.submit(q.correct_answer-1); panel.submit(q.correct_answer-1)
	feedback._process(1.5)
	check(feedback.has_method("result_alpha") and feedback.call("result_alpha") > 0.5 and feedback.last_result == "correct","Correct mark stays visible until closing, using its distinct status")
	check(panel.finished and gm.gold == before+10,"Repeated correct input still gives exactly one reward")
	panel.can_close = true; panel.close(); await process_frame; await process_frame
	check(not paused and not is_instance_valid(feedback),"Closing removes all quiz visual feedback and restores gameplay")
	world.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: unified mouse/keyboard selection, persistent correct/wrong symbols, retry/reward invariants and close cleanup")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

func game_cleanup(world: Node) -> void:
	world.queue_free()
	await process_frame
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1)

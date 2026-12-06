extends CanvasLayer

# Resolve the autoload by node path; parsing does not depend on editor globals.
var progression: Node:
	get:
		return get_node("/root/GameManager")

signal closed
signal skill_reward_accepted(skill: String)

@onready var title_label: Label = $Shade/Center/Panel/Margin/Content/Title
@onready var question_label: Label = $Shade/Center/Panel/Margin/Content/Question
@onready var answers_box: GridContainer = $Shade/Center/Panel/Margin/Content/Answers
@onready var feedback: Label = $Shade/Center/Panel/Margin/Content/Feedback
@onready var countdown_label: Label = $Shade/Center/Panel/Margin/Content/Countdown
@onready var close_button: Button = $Shade/Center/Panel/Margin/Content/Close

var data: UpgradeQuestion
var player: Node
var previous_pause: bool = false
var finished: bool = false
var can_close: bool = false
var selected_answer_index: int = 0
var review_questions: Array[UpgradeQuestion] = []
var review_index: int = 0
var is_checkpoint_quiz: bool = false
var checkpoint_on_correct: Callable
var _vfx: Control

const QUIZ_VFX := preload("res://scenes/vfx/quiz_feedback.gd")

func _ready() -> void:
	_vfx = QUIZ_VFX.new()
	_vfx.name = "QuizVFX"
	add_child(_vfx)
	_vfx.setup($Shade/Center/Panel)


func open_checkpoint(question_data: UpgradeQuestion, quiz_player: Node, on_correct: Callable = Callable()) -> void:
	is_checkpoint_quiz = true
	checkpoint_on_correct = on_correct
	open(question_data, quiz_player)
	title_label.text = Loc.t("TRẢ LỜI CÂU HỎI ĐỂ LƯU CHECKPOINT")
	feedback.text = Loc.t("Chọn đáp án đúng để lưu điểm hồi sinh.")

func open_review(questions: Array[UpgradeQuestion], quiz_player: Node) -> void:
	review_questions = questions.slice(0, 3)
	if review_questions.is_empty():
		progression.upgrade_dialog_open = false
		queue_free()
		return
	open(review_questions[0], quiz_player)
	_update_review_title()

func _update_review_title() -> void:
	title_label.text = Loc.t("ÔN TẬP · CÂU %d/%d") % [review_index + 1, review_questions.size()]
	feedback.text = Loc.t("Chọn đáp án đúng.")

func open(question_data: UpgradeQuestion, quiz_player: Node) -> void:
	data = question_data
	player = quiz_player
	add_to_group("gameplay_modal")
	progression.isolate_menu_input(player)
	previous_pause = get_tree().paused
	get_tree().paused = true
	title_label.text = Loc.t("Trả lời câu hỏi trắc nghiệm để mở khoá kĩ năng ") + Loc.t(data.skill_title)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question_label.text = Loc.t(data.question)
	question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_button.pressed.connect(close)
	close_button.disabled = true
	close_button.text = Loc.t("ĐÓNG SAU 3 GIÂY")
	countdown_label.visible = true
	_enable_close_after_delay()
	if not data.is_valid():
		feedback.text = Loc.t(data.validation_message())
		feedback.modulate = Color("ff9b86")
		return
	_build_answers()

func _build_answers() -> void:
	_vfx.reset_question()
	for child in answers_box.get_children():
		answers_box.remove_child(child)
		child.queue_free()
	selected_answer_index = 0
	for index in range(data.answers.size()):
		var button := Button.new()
		button.text = "%s. %s" % [String.chr(65 + index), Loc.t(data.answers[index])]
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(0, 54)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.pressed.connect(submit.bind(index))
		button.focus_entered.connect(_answer_focused.bind(index,button))
		button.mouse_entered.connect(_hover_answer.bind(button))
		answers_box.add_child(button)
	answers_box.get_child(0).grab_focus()

func _answer_focused(index: int, button: Button) -> void:
	selected_answer_index = index
	_vfx.focus(button)

func _hover_answer(button: Button) -> void:
	if not finished and not button.disabled:
		# One focus owner drives both the visible selection and keyboard confirmation.
		button.grab_focus()

func submit(index: int) -> void:
	if finished or not data.is_valid() or index < 0 or index >= data.answers.size():
		return
	_vfx.result(answers_box.get_child(index),index+1 == data.correct_answer)
	if index + 1 != data.correct_answer:
		feedback.text = Loc.t("Chưa đúng! Hãy thử đáp án khác.")
		feedback.modulate = Color("ff9b86")
		return
	finished = true
	var reward_position: Vector2 = answers_box.get_child(index).get_global_rect().get_center()
	if is_checkpoint_quiz:
		if checkpoint_on_correct.is_valid():
			checkpoint_on_correct.call()
		if is_instance_valid(player) and player is Node2D:
			progression.award_gold(5, player.global_position, self, reward_position)
		var msg := data.success_message.strip_edges()
		if msg.is_empty():
			msg = "Chính xác! Đã lưu Checkpoint."
		feedback.text = Loc.t(msg) + Loc.t("\nNhận thưởng: +5 vàng.")
	elif review_questions.is_empty():
		var was_unlocked: bool = progression.unlocked_skills.get(data.skill, false)
		progression.unlock_skill(data.skill)
		if not was_unlocked and progression.unlocked_skills.get(data.skill, false):
			skill_reward_accepted.emit(data.skill)
		if is_instance_valid(player) and player is Node2D:
			progression.award_gold(10, player.global_position, self, reward_position)
		feedback.text = Loc.t(data.success_message) + Loc.t("\nNhận thưởng: +10 vàng.")
	else:
		if is_instance_valid(player) and player is Node2D:
			progression.award_gold(5, player.global_position, self, reward_position)
		feedback.text = Loc.t("Chính xác!\nNhận thưởng: +5 vàng.")
	feedback.modulate = Color("8cf5c3")
	for button in answers_box.get_children():
		button.disabled = true
	close_button.text = Loc.t("TIẾP TỤC")
	close_button.grab_focus()

func _input(event: InputEvent) -> void:
	# Gameplay attack confirms a focused answer; Space cannot leak into jumping.
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.is_action_pressed("attack"):
		var focused_control := get_viewport().gui_get_focus_owner()
		if focused_control == close_button and can_close:
			close()
		elif not finished and answers_box.get_child_count() > 0:
			submit(selected_answer_index)
		get_viewport().set_input_as_handled()
		return
	if not finished and answers_box.get_child_count() > 0:
		if _event_matches(event, ["ui_left", "left"]):
			_move_answer_focus(-1)
			get_viewport().set_input_as_handled()
			return
		if _event_matches(event, ["ui_right", "right"]):
			_move_answer_focus(1)
			get_viewport().set_input_as_handled()
			return
		if _event_matches(event, ["ui_up", "look_up"]):
			_move_answer_focus(-2)
			get_viewport().set_input_as_handled()
			return
		if _event_matches(event, ["ui_down", "look_down"]):
			_move_answer_focus(2)
			get_viewport().set_input_as_handled()
			return

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if can_close:
			close()

func _event_matches(event: InputEvent, actions: Array[String]) -> bool:
	for action in actions:
		if event.is_action_pressed(action):
			return true
	return false

func _move_answer_focus(movement: int) -> void:
	var answer_count := answers_box.get_child_count()
	if movement == -1 and selected_answer_index % 2 == 1:
		selected_answer_index -= 1
	elif movement == 1 and selected_answer_index % 2 == 0 and selected_answer_index + 1 < answer_count:
		selected_answer_index += 1
	elif movement == -2 and selected_answer_index >= 2:
		selected_answer_index -= 2
	elif movement == 2 and selected_answer_index + 2 < answer_count:
		selected_answer_index += 2
	elif movement == 2 and selected_answer_index == 1 and answer_count > 2:
		# In a partial final row, down from the right column moves to its nearest answer.
		selected_answer_index = 2
	answers_box.get_child(selected_answer_index).grab_focus()

func navigate_touch(direction: Vector2) -> void:
	if finished or answers_box.get_child_count() == 0:
		return
	if absf(direction.y) > absf(direction.x):
		_move_answer_focus(2 if direction.y > 0 else -2)
	else:
		_move_answer_focus(1 if direction.x > 0 else -1)

func _enable_close_after_delay() -> void:
	for seconds_left in range(3, 0, -1):
		countdown_label.text = Loc.t("Có thể đóng menu sau %d giây") % seconds_left
		close_button.text = Loc.t("ĐÓNG SAU %d GIÂY") % seconds_left
		await get_tree().create_timer(1.0, true).timeout
		if not is_inside_tree():
			return
	can_close = true
	close_button.disabled = false
	close_button.text = Loc.t("TIẾP TỤC" if finished else "ĐÓNG")
	countdown_label.hide()
	close_button.grab_focus()

func close() -> void:
	if not can_close:
		return
	if not review_questions.is_empty() and finished and review_index + 1 < review_questions.size():
		review_index += 1
		data = review_questions[review_index]
		finished = false
		question_label.text = Loc.t(data.question)
		_update_review_title()
		_build_answers()
		close_button.text = Loc.t("ĐÓNG")
		return
	remove_from_group("gameplay_modal")
	progression.isolate_menu_input(player)
	get_viewport().gui_release_focus()
	get_tree().paused = previous_pause
	progression.upgrade_dialog_open = false
	closed.emit()
	queue_free()

func _exit_tree() -> void:
	# Also restore play if the panel is removed by a scene transition.
	if is_instance_valid(progression):
		progression.upgrade_dialog_open = false
	if is_inside_tree():
		get_tree().paused = previous_pause

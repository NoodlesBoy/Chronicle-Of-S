@tool
extends Area2D

# Resolve the autoload by node path; parsing does not depend on editor globals.
var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref

const QUIZ = preload("res://scenes/progression/upgrades/quiz_panel.tscn")
const CUE := preload("res://scenes/vfx/transient_cue.gd")
const WORLD_STYLE := preload("res://assets/vfx/world/polished_world.tres")
const LED := preload("res://scenes/vfx/environment/cyber_led.tscn")
const ARC := preload("res://scenes/vfx/environment/cyber_arc.tscn")
const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export_enum("dash", "double_jump", "air_dash") var skill: String = "dash":
	set(value):
		skill = value
		if skill == "dash" and skill_title in ["", "DOUBLE JUMP", "AIR DASH"]:
			skill_title = "DASH"
		elif skill == "double_jump" and skill_title in ["", "DASH", "AIR DASH"]:
			skill_title = "DOUBLE JUMP"
		elif skill == "air_dash" and skill_title in ["", "DASH", "DOUBLE JUMP"]:
			skill_title = "AIR DASH"
		if is_node_ready():
			update_visual()

@export var skill_title: String = "DASH":
	set(value):
		skill_title = value
		if is_node_ready():
			update_visual()

@export_group("Câu hỏi Mở khóa Kỹ năng")
## Nội dung câu hỏi trắc nghiệm để mở khóa kỹ năng tại trạm này.
@export_multiline var question: String = "Thương hiệu Samsung có nguồn gốc từ quốc gia nào?"
## Danh sách các đáp án lựa chọn (1 = A, 2 = B, 3 = C, 4 = D...).
@export var answers: PackedStringArray = ["Hàn Quốc", "Nhật Bản", "Mỹ", "Anh"]:
	set(value):
		var count_changed := answers.size() != value.size()
		answers = value
		if count_changed:
			correct_answer = clampi(correct_answer, 1, maxi(1, answers.size()))
			notify_property_list_changed()
## Số thứ tự đáp án đúng (bắt đầu từ 1: 1 = A, 2 = B, 3 = C, 4 = D...).
@export_range(1, 8) var correct_answer: int = 1:
	set(value):
		correct_answer = clampi(value, 1, maxi(1, answers.size()))
## Thông báo hiển thị khi trả lời đúng và mở khóa kỹ năng.
@export_multiline var success_message: String = "Đã mở khóa Dash! Bấm Shift để lướt trên đất."

var nearby: CharacterBody2D
var busy := false
var _question_pending := false
var _aura_fx: Node2D
var _aura_time := 0.0
var _aura_unlocked := false

func _validate_property(property: Dictionary) -> void:
	if property.name == "correct_answer":
		property.hint_string = "1,%d,1" % maxi(1, answers.size())

func _ready() -> void:
	if has_node("Caption"):
		$Caption.text = ""
		$Caption.visible = false
	if Engine.is_editor_hint():
		return
	if WORLD_STYLE.equipment_leds:
		var led := LED.instantiate()
		led.name = "EquipmentLED"
		led.length = 30.0
		led.position = Vector2(-15, -3)
		led.intensity = WORLD_STYLE.led_gain
		add_child(led)
		var arc := ARC.instantiate()
		arc.name = "EquipmentArc"
		arc.position = $Core.position + Vector2(19, -12)
		arc.endpoint = Vector2(13, -15)
		arc.intensity = WORLD_STYLE.led_gain * 1.6
		arc.flash_period = 3.2
		add_child(arc)
	_aura_fx = Node2D.new()
	_aura_fx.name = "StationAuraFX"
	_aura_fx.position = $Core.position
	_aura_fx.z_index = -1
	_aura_fx.material = VFX_ART.additive_material()
	_aura_fx.draw.connect(_draw_station_aura)
	add_child(_aura_fx)
	body_entered.connect(_on_body_entered)
	tree_exiting.connect(_cancel_pending_question)
	body_exited.connect(func(body):
		if body == nearby:
			nearby = null)
	if progression != null:
		progression.skills_changed.connect(update_visual)
	update_visual()

func update_visual() -> void:
	if has_node("Caption"):
		$Caption.text = ""
		$Caption.visible = false
	if Engine.is_editor_hint():
		return
	if not is_inside_tree() or progression == null:
		return
	var unlocked: bool = progression.has_skill(skill)
	_aura_unlocked = unlocked
	$Core.modulate = Color("8cf5c3") if unlocked else Color("5ee6ff")
	if is_instance_valid(_aura_fx):
		_aura_fx.queue_redraw()


func _process(dt: float) -> void:
	if Engine.is_editor_hint() or get_tree().paused:
		return
	_aura_time += dt
	if is_instance_valid(_aura_fx):
		_aura_fx.queue_redraw()


func _draw_station_aura() -> void:
	if not is_instance_valid(_aura_fx):
		return
	var pulse := 0.72 + 0.28 * sin(_aura_time * 3.4)
	var tint := Color(0.42, 1.0, 0.78, 1.0) if _aura_unlocked else Color(0.28, 0.92, 1.0, 1.0)
	VFX_ART.draw_soft_light(_aura_fx, Vector2.ZERO, Vector2(138.0, 138.0), tint, (0.24 if _aura_unlocked else 0.34) * pulse)
	VFX_ART.draw_emp_ring(_aura_fx, Vector2.ZERO, 30.0 + 3.0 * pulse, _aura_time * (0.8 if _aura_unlocked else 1.5), tint, (0.30 if _aura_unlocked else 0.48) * pulse)
	VFX_ART.draw_optical_flare(_aura_fx, Vector2.ZERO, Vector2(88.0, 20.0), 0.0, tint, (0.38 if _aura_unlocked else 0.62) * pulse)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	nearby = body

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if (event.is_action_pressed("attack") or event.is_action_pressed("interact")) and is_instance_valid(nearby):
		request_quiz()

func _build_question_data() -> UpgradeQuestion:
	var q := UpgradeQuestion.new()
	q.skill = skill
	q.skill_title = skill_title
	q.question = question
	q.answers = answers
	q.correct_answer = clampi(correct_answer, 1, maxi(1, answers.size()))
	q.success_message = success_message
	return q

func request_quiz() -> void:
	if busy or not is_instance_valid(nearby) or progression == null:
		return
	if nearby.is_dead or progression.upgrade_dialog_open or progression.has_skill(skill):
		return
	busy = true
	CUE.spawn(get_tree().current_scene, $Core.global_position, "skill")
	progression.upgrade_dialog_open = true
	progression.isolate_menu_input(nearby)
	nearby.menu_input_lock = maxf(nearby.menu_input_lock, 0.45)
	var smoke := PARTICLES.spawn(get_tree().current_scene, PARTICLES.smoke_puff(), $Core.global_position)
	smoke.process_mode = Node.PROCESS_MODE_ALWAYS
	smoke.z_index = 55
	_question_pending = true
	get_tree().create_timer(0.35).timeout.connect(show_question, CONNECT_ONE_SHOT)

func _cancel_pending_question() -> void:
	if _question_pending:
		_question_pending = false
		busy = false
		if progression != null:
			progression.upgrade_dialog_open = false

func show_question() -> void:
	_question_pending = false
	if not is_instance_valid(nearby) or progression == null or nearby.is_dead:
		busy = false
		if progression != null:
			progression.upgrade_dialog_open = false
		return
	var student := nearby
	var panel = QUIZ.instantiate()
	get_tree().root.add_child(panel)
	panel.closed.connect(func():
		busy = false
		if progression != null and progression.has_skill(skill) and progression.has_method("start_skill_trial"):
			progression.call_deferred("start_skill_trial", skill, student)
	)
	panel.skill_reward_accepted.connect(_on_skill_reward_accepted.bind(student), CONNECT_ONE_SHOT)
	panel.open(_build_question_data(), nearby)

func _on_skill_reward_accepted(unlocked_skill: String, student: CharacterBody2D) -> void:
	if unlocked_skill != "double_jump" or name != &"R04_SkillStation_DOUBLE_JUMP":
		return
	var room := get_parent().get_parent()
	if not ("room_id" in room and room.room_id == "Hanoi_R04"):
		return
	if not is_instance_valid(student) or student.is_dead:
		return
	var jump_feedback := student.get_node_or_null("JumpFeedback")
	if jump_feedback != null:
		jump_feedback.play_upgrade_charge($Core.global_position)

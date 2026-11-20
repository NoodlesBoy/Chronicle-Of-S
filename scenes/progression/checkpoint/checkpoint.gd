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
const COOLDOWN_SECONDS := 15.0

@export var checkpoint_id := "START"
@export var instant_save_on_touch := false
@export var cooldown_duration := COOLDOWN_SECONDS
@export var unlock_boss_id := ""

@export_group("Câu hỏi Checkpoint")
## Nội dung câu hỏi trắc nghiệm tại Checkpoint này.
@export_multiline var question: String = "Chiếc điện thoại Galaxy S1 do hãng nào sản xuất?"
## Danh sách các đáp án lựa chọn (1 = A, 2 = B, 3 = C, 4 = D...).
@export var answers: PackedStringArray = ["Samsung", "Nokia", "Sony", "LG"]:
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
## Thông báo hiển thị khi trả lời đúng và lưu Checkpoint.
@export_multiline var success_message: String = "Chính xác! Đã lưu Checkpoint."

var nearby: CharacterBody2D
var busy := false
var cooldown_left := 0.0
var _last_displayed_sec := -1
var _notice_cooldown := 0.0
var _pending_sparkle := false

func _validate_property(property: Dictionary) -> void:
	if property.name == "correct_answer":
		property.hint_string = "1,%d,1" % maxi(1, answers.size())

func _get_cooldown_key() -> String:
	return str(get_path()) + "::" + checkpoint_id

func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		return
	if progression != null and "checkpoint_cooldowns" in progression:
		var key := _get_cooldown_key()
		if progression.checkpoint_cooldowns.has(key):
			cooldown_left = maxf(0.0, float(progression.checkpoint_cooldowns[key]))
	if WORLD_STYLE.equipment_leds:
		var led := LED.instantiate()
		led.name = "EquipmentLED"
		led.length = 30.0
		led.position = Vector2(-15, -3)
		led.intensity = WORLD_STYLE.led_gain
		add_child(led)
	body_entered.connect(_on_body_entered)
	body_exited.connect(func(body):
		if body == nearby:
			nearby = null
			update_visual())
	if progression != null:
		progression.checkpoint_changed.connect(update_visual)
	update_visual()

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if _pending_sparkle:
		_pending_sparkle = false
		PARTICLES.spawn(get_tree().current_scene, PARTICLES.interact_sparkle(), $AnimatedSprite2D.global_position)
		CUE.spawn(get_tree().current_scene, $AnimatedSprite2D.global_position, "checkpoint")
	if _notice_cooldown > 0.0:
		_notice_cooldown = maxf(0.0, _notice_cooldown - dt)
	if cooldown_left > 0.0:
		cooldown_left = maxf(0.0, cooldown_left - dt)
		if progression != null and "checkpoint_cooldowns" in progression:
			var key := _get_cooldown_key()
			if cooldown_left > 0.0:
				progression.checkpoint_cooldowns[key] = cooldown_left
			else:
				progression.checkpoint_cooldowns.erase(key)
		var sec_left := int(ceil(cooldown_left))
		if sec_left != _last_displayed_sec:
			_last_displayed_sec = sec_left
			update_visual()
	elif _last_displayed_sec != 0:
		_last_displayed_sec = 0
		update_visual()

func is_on_cooldown() -> bool:
	return cooldown_left > 0.0001

func _notify_cooldown() -> void:
	if _notice_cooldown <= 0.0001 and progression != null:
		_notice_cooldown = 0.6
		var sec := maxi(1, int(ceil(cooldown_left)))
		progression.notice.emit("Checkpoint đang hồi, chờ %d giây nữa để tái kích hoạt!" % sec)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		nearby = body
		if instant_save_on_touch and body is CharacterBody2D and not is_on_cooldown():
			activate(body as CharacterBody2D)
		update_visual()

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not (event.is_action_pressed("attack") or event.is_action_pressed("interact")) or not is_instance_valid(nearby):
		return
	if is_on_cooldown():
		_notify_cooldown()
		return
	if instant_save_on_touch:
		activate(nearby)
		return
	request_quiz()

func request_quiz() -> void:
	if busy or is_on_cooldown() or not is_instance_valid(nearby) or progression == null:
		return
	if progression.upgrade_dialog_open or nearby.is_dead:
		return
	busy = true
	progression.upgrade_dialog_open = true
	call_deferred("show_review")

func _build_question_data() -> UpgradeQuestion:
	var q := UpgradeQuestion.new()
	q.skill = "dash"
	q.skill_title = checkpoint_id
	q.question = question
	q.answers = answers
	q.correct_answer = clampi(correct_answer, 1, maxi(1, answers.size()))
	q.success_message = success_message
	return q

func show_review() -> void:
	if not is_instance_valid(nearby) or progression == null:
		busy = false
		if progression != null:
			progression.upgrade_dialog_open = false
		return
	var panel = QUIZ.instantiate()
	get_tree().root.add_child(panel)
	panel.closed.connect(func(): busy = false)
	var target_player := nearby
	panel.open_checkpoint(_build_question_data(), target_player, func():
		if is_instance_valid(target_player):
			activate(target_player)
	)

func activate(player: CharacterBody2D) -> void:
	if is_on_cooldown():
		return
	cooldown_left = maxf(0.0, cooldown_duration)
	_last_displayed_sec = int(ceil(cooldown_left))
	if progression != null and "checkpoint_cooldowns" in progression:
		progression.checkpoint_cooldowns[_get_cooldown_key()] = cooldown_left
	var point: Vector2 = $SpawnPoint.global_position
	player.respawn_position = player.get_parent().to_local(point)
	if player.has_method("heal"):
		player.heal(player.max_hp)
	if progression != null:
		if not unlock_boss_id.is_empty() and "defeated_bosses" in progression:
			progression.defeated_bosses[unlock_boss_id] = true
		progression.set_checkpoint(checkpoint_id, point)
	_pending_sparkle = true
	update_visual()

func update_visual() -> void:
	if Engine.is_editor_hint() or not is_inside_tree() or progression == null:
		return
	var is_active: bool = progression.checkpoint_id == checkpoint_id
	$AnimatedSprite2D.play("Active" if is_active else "Idle")
	if has_node("Caption"):
		if is_on_cooldown():
			var sec := maxi(1, int(ceil(cooldown_left)))
			$Caption.text = "✓ ĐÃ LƯU · HỒI SAU %ds" % sec
		elif is_active:
			$Caption.text = "✓ ĐÃ LƯU · CHÉM: KÍCH HOẠT LẠI"
		else:
			$Caption.text = "CHECKPOINT · CHÉM: LƯU"

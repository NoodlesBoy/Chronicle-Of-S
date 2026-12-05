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
const COOLDOWN_SECONDS := 15.0
const R02_CHECKPOINT := "R02_CHECKPOINT_HANH_LANG"
const STAMP_LIFE := 0.64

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
var _r02_feedback := false
var _r02_saved := false
var _approach := 0.0
var _scan_time := 0.0
var _stamp_age := STAMP_LIFE
var _vfx_player: Node2D
var _aura_fx: Node2D
var _aura_time := 0.0
var _aura_active := false

func _validate_property(property: Dictionary) -> void:
	if property.name == "correct_answer":
		property.hint_string = "1,%d,1" % maxi(1, answers.size())

func _get_cooldown_key() -> String:
	return str(get_path()) + "::" + checkpoint_id

func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		return
	_r02_feedback = checkpoint_id == R02_CHECKPOINT and progression != null \
		and progression.current_room_id == "Hanoi_R02"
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
	_aura_fx = Node2D.new()
	_aura_fx.name = "CheckpointAuraFX"
	_aura_fx.z_index = -1
	_aura_fx.material = VFX_ART.additive_material()
	_aura_fx.draw.connect(_draw_checkpoint_aura)
	add_child(_aura_fx)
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
	if not get_tree().paused:
		_aura_time += dt
		if is_instance_valid(_aura_fx):
			_aura_fx.queue_redraw()
	if _r02_feedback and not get_tree().paused:
		_update_r02_feedback(dt)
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
		progression.notice.emit(Loc.t("Checkpoint đang hồi, chờ %d giây nữa để tái kích hoạt!") % sec)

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
	if _r02_feedback:
		if _has_r02_save():
			_stamp_age = 0.0
	else:
		_pending_sparkle = true
	update_visual()

func update_visual() -> void:
	if Engine.is_editor_hint() or not is_inside_tree() or progression == null:
		return
	var is_active: bool = progression.checkpoint_id == checkpoint_id
	if _r02_feedback:
		_r02_saved = _has_r02_save()
		is_active = _r02_saved
		if not _r02_saved:
			_stamp_age = STAMP_LIFE
		queue_redraw()
	_aura_active = is_active
	if is_instance_valid(_aura_fx):
		_aura_fx.queue_redraw()
	$AnimatedSprite2D.play("Active" if is_active else "Idle")
	if has_node("Caption"):
		if is_on_cooldown():
			var sec := maxi(1, int(ceil(cooldown_left)))
			$Caption.text = Loc.t("✓ ĐÃ LƯU · HỒI SAU %ds") % sec
		elif is_active:
			$Caption.text = Loc.t("✓ ĐÃ LƯU · CHÉM: KÍCH HOẠT LẠI")
		else:
			$Caption.text = Loc.t("CHECKPOINT · CHÉM: LƯU")


func _has_r02_save() -> bool:
	return progression != null and progression.has_checkpoint \
		and progression.checkpoint_room == "Hanoi_R02" and progression.checkpoint_id == checkpoint_id


func _clear_r02_transients() -> void:
	_stamp_age = STAMP_LIFE
	_approach = 0.0
	_scan_time = 0.0
	queue_redraw()


func _update_r02_feedback(delta: float) -> void:
	if not is_instance_valid(_vfx_player):
		_vfx_player = get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(_vfx_player) and _vfx_player.has_signal("respawned"):
			_vfx_player.connect("respawned", _clear_r02_transients)
	var target := 0.0
	if not _r02_saved and is_instance_valid(_vfx_player) and not _vfx_player.get("is_dead"):
		var feet := _vfx_player.global_position + Vector2.DOWN * 55.0
		target = 1.0 - smoothstep(55.0, 175.0, global_position.distance_to(feet))
	var previous := _approach
	var animated := _stamp_age < STAMP_LIFE
	_stamp_age = minf(_stamp_age + delta, STAMP_LIFE)
	_approach = move_toward(_approach, target, delta * 4.0)
	if _approach > 0.0 or previous > 0.0 or animated:
		_scan_time += delta
		queue_redraw()


func _draw() -> void:
	if not _r02_feedback:
		return
	var floor_contact := Vector2(0.0, -4.0)
	var light := Color("#8de5eb")
	if _r02_saved:
		# The stable check and solid brackets rebuild from checkpoint state on restore.
		var badge := Vector2(0.0, -114.0)
		draw_circle(badge, 11.0, Color(0.035, 0.13, 0.17, 0.94), true, -1.0, true)
		draw_polyline(PackedVector2Array([badge + Vector2(-5, 0), badge + Vector2(-1, 4),
			badge + Vector2(6, -4)]), Color("#d9fff8"), 2.0, true)
		for side in [-1.0, 1.0]:
			var edge := floor_contact + Vector2(side * 28.0, 0.0)
			draw_polyline(PackedVector2Array([edge + Vector2(0, -5), edge,
				edge - Vector2(side * 12.0, 0)]), Color(light, 0.78), 1.8, true)
		if _stamp_age < STAMP_LIFE:
			var phase := _stamp_age / STAMP_LIFE
			var spread := lerpf(4.0, 45.0, smoothstep(0.0, 1.0, phase))
			var alpha := 1.0 - smoothstep(0.12, STAMP_LIFE, _stamp_age)
			VFX_ART.draw_emp_ring(self, floor_contact + Vector2(0.0, -34.0), lerpf(16.0, 62.0, phase), phase * 2.4, Color(0.55, 1.0, 0.94, 1.0), alpha * 0.58)
			VFX_ART.draw_optical_flare(self, badge, Vector2(68.0, 20.0), 0.0, Color(0.75, 1.0, 0.95, 1.0), alpha * 0.82)
			for side in [-1.0, 1.0]:
				var point := floor_contact + Vector2(side * spread, -3.0)
				VFX_ART.draw_energy_beam(self, point, point + Vector2(side * 16.0, 0), 8.0, light, alpha * 0.85)
				var rail := Vector2(side * 29.0, lerpf(-5.0, -96.0, phase))
				VFX_ART.draw_energy_beam(self, rail, rail + Vector2.DOWN * 20.0, 7.0, light, alpha * 0.78)
	elif _approach > 0.0:
		# Two short sweep heads trace the console perimeter as Sam approaches.
		var scan_y := lerpf(-70.0, -15.0, fposmod(_scan_time * 0.82, 1.0))
		VFX_ART.draw_soft_light(self, Vector2(0.0, -42.0), Vector2(112.0, 128.0), light, _approach * 0.22)
		for side in [-1.0, 1.0]:
			var rail := Vector2(side * 28.0, -12.0)
			draw_line(rail, rail + Vector2.UP * 62.0, Color(light, _approach * 0.27), 1.2, true)
			var head := Vector2(rail.x, scan_y)
			VFX_ART.draw_optical_flare(self, head, Vector2(22.0, 14.0), 0.0, light, _approach * 0.78)
			draw_line(rail, rail - Vector2(side * 7.0, -5.0), Color(light, _approach * 0.60), 1.5, true)


func _draw_checkpoint_aura() -> void:
	if not is_instance_valid(_aura_fx):
		return
	var pulse := 0.70 + 0.30 * sin(_aura_time * (3.8 if _aura_active else 2.2))
	var tint := Color(0.36, 1.0, 0.84, 1.0) if _aura_active else Color(0.28, 0.84, 1.0, 1.0)
	var gold := Color(1.0, 0.86, 0.42, 1.0)
	var center := Vector2(0.0, -44.0)
	VFX_ART.draw_soft_light(_aura_fx, center, Vector2(138.0, 148.0), tint, (0.28 if _aura_active else 0.14) * pulse)
	VFX_ART.draw_optical_flare(_aura_fx, Vector2(0.0, -4.0), Vector2(118.0, 20.0), 0.0, gold if _aura_active else tint, (0.56 if _aura_active else 0.24) * pulse)
	if _aura_active:
		VFX_ART.draw_energy_beam(_aura_fx, Vector2(0.0, -4.0), Vector2(0.0, -104.0), 34.0, tint, 0.22 * pulse)
		var ring_tex := VFX_ART.painted_emp_ring()
		if ring_tex != null:
			var d := (40.0 + 3.0 * pulse) * 2.55
			_aura_fx.draw_set_transform(Vector2(0.0, -4.0), 0.0, Vector2(1.0, 0.30))
			_aura_fx.draw_texture_rect(ring_tex, Rect2(-d * 0.5, -d * 0.5, d, d), false, Color(gold.r, gold.g, gold.b, 0.46 * pulse))
			_aura_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

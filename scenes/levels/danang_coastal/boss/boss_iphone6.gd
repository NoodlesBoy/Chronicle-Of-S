extends CharacterBody2D
class_name BossIphone6

const DanangItemsScene = preload("res://scenes/levels/danang_coastal/mechanics/danang_items.tscn")
const JellyfishScene = preload("res://scenes/levels/danang_coastal/enemies/enemy_drone_jellyfish.tscn")
const ART = preload("res://scenes/levels/danang_coastal/mechanics/danang_realistic_art.gd")
const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")

signal defeated
signal phase_changed(new_phase: int)

@export var max_hp: float = 300.0 # ~28-32 đòn chém trúng (10/10/16)
@export var arena_x_min: float = 0.0
@export var arena_x_max: float = 0.0
var current_hp: float = 300.0
var internal_injury: float = 0.0

var health: float:
	get:
		return current_hp

var maximum_health: float:
	get:
		return max_hp

func get_boss_title() -> String:
	return "IPHONE 6 — KẺ CANH GIỮ BÃI TRƯỚC TRẠM ĐÊ (S4)"

func is_engaged() -> bool:
	if current_hp <= 0.0 or current_phase == Phase.DEAD:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		return false
	var diff := player.global_position - global_position
	return absf(diff.x) <= 850.0 and absf(diff.y) <= 350.0

enum Phase { INTRO, PHASE1_SLIDE, PHASE2_COUPLE, PHASE3_BENDGATE, DEAD }
var current_phase: Phase = Phase.PHASE1_SLIDE

var facing: float = -1.0
var state_timer: float = 0.0
var sub_state: int = 0 # 0=Telegraph (0.5s), 1=Slide (0.8s), 2=VulnerablePause (1.0s)
var floor_y: float = 0.0
var _time: float = 0.0

# Giai đoạn 2: Khóa cửa & Màn khóa năng lượng
var barrier_active: bool = false
var fan_shoot_timer: float = 0.0
var big_charge_timer: float = 0.0
var is_charging_big: bool = false
var plate_hold_duration: float = 0.0
var _had_plate_hold: bool = false
var stunned_timer: float = 0.0

# Hiệu ứng Neo bắn S Pen xuyên phá Lõi
var _spen_strike_active: bool = false
var _spen_strike_timer: float = 0.0
var _spen_strike_origin: Vector2 = Vector2.ZERO

# Giai đoạn 1 & Vòng sáng
var _phase1_jelly_timer: float = 0.0
var _ring_penalty_timer: float = 0.0

# Intro & Hải đăng rọi sáng
var _intro_active: bool = false
var _intro_spotlight_alpha: float = 0.0
var _intro_dialogue_opened: bool = false

@export var left_plate_node: NodePath
@export var right_plate_node: NodePath
var active_target_plate: Node2D = null
var _g_key_held: bool = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_G or event.physical_keycode == KEY_G:
			_g_key_held = event.pressed


@onready var hurtbox: Area2D = $Hurtbox
@onready var hitbox: Area2D = $Hitbox
@onready var boss_hud_bar: ProgressBar = $Visuals/HpBar

func _ready() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and bool(gm.get_meta("boss_iphone6_defeated", false)):
		# Nếu đã đánh bại boss, chỉ đảm bảo các vật phẩm chưa nhặt vẫn hiện diện
		_ensure_post_boss_pickups()
		queue_free()
		return

	add_to_group("enemies")
	add_to_group("bosses")
	current_hp = max_hp
	floor_y = global_position.y
	if hitbox:
		hitbox.body_entered.connect(_on_hitbox_body_entered)
	_update_hud()
	preload("res://scenes/vfx/boss_feedback.gd").attach(self)

	var intro_done := gm != null and bool(gm.get_meta("boss_iphone6_intro_done", false))
	if not intro_done:
		current_phase = Phase.INTRO
		_intro_active = true
		_intro_spotlight_alpha = 1.0

func _ensure_post_boss_pickups() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var p := get_parent()
	if p == null:
		return
	var chest_node := p.get_node_or_null("WardenChest_R09") as Node2D
	if chest_node != null:
		if gm == null or not bool(gm.get_meta("has_warden_chest", false)):
			chest_node.visible = true
			if chest_node.has_method("reveal_from_hold"):
				chest_node.call_deferred("reveal_from_hold")
	elif gm and not bool(gm.get_meta("has_warden_chest", false)):
		var chest = DanangItemsScene.instantiate()
		chest.name = "WardenChest_R09"
		chest.item_type = 12 # WARDEN_CHEST
		p.call_deferred("add_child", chest)
		chest.set_deferred("global_position", Vector2(global_position.x - 50.0, floor_y))

	var s4_node := p.get_node_or_null("MemoryShard_S4_R09") as Node2D
	if s4_node != null:
		if gm == null or not bool(gm.get_meta("has_shard_s4", false)):
			s4_node.visible = true
			if s4_node.has_method("reveal_from_hold"):
				s4_node.call_deferred("reveal_from_hold")
	elif gm and not bool(gm.get_meta("has_shard_s4", false)):
		var s4 = DanangItemsScene.instantiate()
		s4.name = "MemoryShard_S4_R09"
		s4.item_type = 11 # MEMORY_SHARD_S4
		p.call_deferred("add_child", s4)
		s4.set_deferred("global_position", Vector2(global_position.x + 480.0, floor_y))

func _physics_process(delta: float) -> void:
	_time += delta
	if current_phase == Phase.DEAD:
		queue_redraw()
		return

	# Xử lý Intro Hải đăng rọi sáng thức tỉnh Boss
	if current_phase == Phase.INTRO:
		_process_intro(delta)
		queue_redraw()
		return

	# Làm dịu và tắt hẳn luồng sáng hải đăng sau hội thoại
	if _intro_spotlight_alpha > 0.0:
		_intro_spotlight_alpha = maxf(0.0, _intro_spotlight_alpha - delta * 1.5)

	if _spen_strike_active:
		_spen_strike_timer -= delta
		if _spen_strike_timer <= 0.0:
			_spen_strike_active = false

	# Kiểm tra chuyển Giai đoạn dựa trên tỷ lệ HP (khi đang choáng ở GĐ2 thì đợi hết 6s choáng + bắn quạt xoáy rồi mới sang GĐ3)
	var hp_ratio := current_hp / max_hp
	if current_phase == Phase.PHASE1_SLIDE and hp_ratio <= 0.70:
		_transition_to_phase(Phase.PHASE2_COUPLE)
	elif current_phase == Phase.PHASE2_COUPLE and hp_ratio <= 0.35 and stunned_timer <= 0.0:
		_transition_to_phase(Phase.PHASE3_BENDGATE)

	match current_phase:
		Phase.PHASE1_SLIDE:
			_process_phase1(delta)
		Phase.PHASE2_COUPLE:
			_process_phase2(delta)
		Phase.PHASE3_BENDGATE:
			_process_phase3(delta)

	# Vòng sáng hải đăng khoanh sân (rời khỏi sân -> gọi 1 Sứa Drone truy kích)
	if arena_x_max > arena_x_min:
		_ring_penalty_timer = maxf(0.0, _ring_penalty_timer - delta)
		if is_engaged() and _ring_penalty_timer <= 0.0:
			var p := get_tree().get_first_node_in_group("player") as Node2D
			if is_instance_valid(p) and (p.global_position.x < arena_x_min or p.global_position.x > arena_x_max):
				_ring_penalty_timer = 8.0
				var jelly := JellyfishScene.instantiate()
				jelly.global_position = p.global_position + Vector2(0.0, -140.0)
				get_parent().add_child(jelly)
				var gm := get_node_or_null("/root/GameManager")
				if gm:
					gm.notice.emit("💡 Rời khỏi vòng sáng hải đăng — Boss thả 1 Sứa Drone truy kích!")

	queue_redraw()

var _intro_delay: float = 0.35

func _process_intro(delta: float) -> void:
	velocity = Vector2.ZERO
	if _intro_dialogue_opened:
		return
	var players := get_tree().get_nodes_in_group("player")
	if players.size() == 0:
		return
	# Đợi 0.35s sau khi vào phòng để màn hình rọi sáng và fade-in hoàn tất
	_intro_delay -= delta
	if _intro_delay <= 0.0:
		_intro_dialogue_opened = true
		_play_r09_intro_cutscene()

func _play_r09_intro_cutscene() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("💡 Ánh đèn hải đăng rọi thẳng sang R09 đánh thức Boss iPhone 6!")
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "boss_roar", 0.0)

	var players := get_tree().get_nodes_in_group("player")
	var player_node: Node = players[0] if players.size() > 0 else null

	var lines := PackedStringArray([
		"Boss: \"Ta không mở cửa. Các ngươi vẫn tự bước vào.\"",
		"Neo: \"Ngươi định làm gì bọn ta đây?\"",
		"Boss: \"Hahaha hai đứa người sẽ phải chết.\"",
		"Sam: \"Neo cẩn thận đó\"",
	])

	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "GIAO CHIẾN (J / Space) ⚔"
	get_tree().root.add_child(box)
	box.open_dialogue("KẺ CANH GIỮ — IPHONE 6", lines, ART.get_boss_iphone6_texture(), player_node)
	box.closed.connect(func():
		_intro_active = false
		if gm:
			gm.set_meta("boss_iphone6_intro_done", true)
			gm.notice.emit("⚔️ Ánh đèn hải đăng biến mất — Cuộc đại chiến bắt đầu!")
		_transition_to_phase(Phase.PHASE1_SLIDE)
	)

func _process_phase1(delta: float) -> void:
	# Thả 2 Sứa Drone mỗi 20 giây
	_phase1_jelly_timer += delta
	if _phase1_jelly_timer >= 20.0:
		_phase1_jelly_timer = 0.0
		for off_x in [-140.0, 140.0]:
			var jelly := JellyfishScene.instantiate()
			jelly.global_position = Vector2(global_position.x + off_x, floor_y - 170.0)
			get_parent().add_child(jelly)
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			gm.notice.emit("⚠️ Boss iPhone 6 triệu hồi 2 Sứa Drone quấy nhiễu!")

	state_timer -= delta
	match sub_state:
		0: # Vệt sáng báo trước 0,5 giây (Telegraph)
			velocity.x = 0.0
			if state_timer <= 0.0:
				sub_state = 1
				state_timer = 0.8
				velocity.x = facing * 440.0 # Trượt lao ngang bãi
		1: # Đang trượt lao ngang bãi 2 chiều
			move_and_slide()
			if state_timer <= 0.0 or is_on_wall():
				sub_state = 2
				state_timer = 1.0 # Cuối mỗi đường lao boss khựng 1 giây — cửa sổ chém
				velocity.x = 0.0
		2: # Khựng 1 giây — CỬA SỔ CHÉM CỦA SAM
			velocity.x = 0.0
			if state_timer <= 0.0:
				sub_state = 0
				state_timer = 0.5 # Báo trước đợt lao tiếp theo
				var players := get_tree().get_nodes_in_group("player")
				if players.size() > 0:
					facing = 1.0 if (players[0] as Node2D).global_position.x > global_position.x else -1.0

func _process_phase2(delta: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	var player: Node2D = players[0] if players.size() > 0 else null
	if is_instance_valid(player):
		facing = 1.0 if player.global_position.x > global_position.x else -1.0

	# Khi bị Neo bắn phá lõi -> Choáng 6 giây rơi xuống sàn cho Sam áp sát chém
	if stunned_timer > 0.0:
		stunned_timer -= delta
		velocity = Vector2.ZERO
		global_position.y = floor_y # Nằm bẹp dưới sàn đá
		move_and_slide()
		if stunned_timer <= 0.0:
			# Hết 6 giây choáng -> Boss hủy nạp, bắn quạt dày hơn và xoáy tròn 1 đợt (phạt nhẹ), rồi sang GĐ3 nếu HP <= 35% (hoặc đã bị chém trong lúc choáng)
			is_charging_big = false
			_had_plate_hold = false
			big_charge_timer = 0.0
			_shoot_spiral_and_dense_fan_burst()
			if current_hp <= max_hp * 0.65:
				current_hp = minf(current_hp, max_hp * 0.35)
				_update_hud()
				_transition_to_phase(Phase.PHASE3_BENDGATE)
			else:
				barrier_active = true
				var gm := get_node_or_null("/root/GameManager")
				if gm:
					gm.notice.emit("🛡️ Hết choáng! Boss hủy nạp, bắn quạt dày & đạn xoáy tròn rồi tái dựng Màn Khóa!")
		return

	# Đứng sau màn khóa và lơ lửng nhấp nhô nhẹ nhàng
	var hover_target_y := floor_y - 25.0 + sin(_time * 2.8) * 18.0
	global_position.y = lerpf(global_position.y, hover_target_y, delta * 5.0)
	velocity = Vector2.ZERO

	# Bắn đạn quạt 5 viên mỗi 3 giây hướng về phía người chơi
	fan_shoot_timer += delta
	if fan_shoot_timer >= 3.0:
		fan_shoot_timer = 0.0
		_shoot_fan_bullets(5, 0.0)

	# Mỗi ~5 giây lõi khóa nạp lại năng lượng: mắt laser cố định bên phải chiếu sáng
	big_charge_timer += delta
	if big_charge_timer >= 5.0 and not is_charging_big:
		_start_big_charge()

	if is_charging_big:
		state_timer -= delta

		# Kiểm tra Sam đứng trên công tắc (x trong khoảng 65px và y trong khoảng 80px quanh công tắc)
		var is_sam_on_plate := false
		if is_instance_valid(active_target_plate):
			if "is_pressed" in active_target_plate and bool(active_target_plate.is_pressed):
				is_sam_on_plate = true
			elif is_instance_valid(player):
				var p_pos := player.global_position
				var t_pos := active_target_plate.global_position
				if absf(p_pos.x - t_pos.x) <= 65.0 and absf(p_pos.y - (t_pos.y - 40.0)) <= 80.0:
					is_sam_on_plate = true

		# Phím G: Kiểm tra phím G (unhandled input, is_key_pressed, is_physical_key_pressed, và interact)
		var is_holding_g: bool = (
			_g_key_held
			or Input.is_key_pressed(KEY_G)
			or Input.is_physical_key_pressed(KEY_G)
			or Input.is_action_pressed("interact")
		)

		if is_sam_on_plate and is_holding_g:
			_had_plate_hold = true
			plate_hold_duration += delta

			# Bật hiệu ứng Sam co người gập mình giữ chặt công tắc
			if is_instance_valid(player):
				player.set("is_crouching_brace", true)
				player.velocity.x = 0.0

			if plate_hold_duration >= 2.0:
				# ĐỦ 2 GIÂY -> HỒI PHỤC DÁNG SAM VÀ NEO BẮN S PEN PHÁ LÕI!
				if is_instance_valid(player):
					player.set("is_crouching_brace", false)
				_neo_snipe_core()
		elif _had_plate_hold:
			# RỜI CÔNG TẮC HOẶC THẢ PHÍM G SỚM TRƯỚC 2 GIÂY: Boss hủy nạp, bắn quạt dày hơn và xoáy tròn 1 đợt (phạt nhẹ)
			if is_instance_valid(player):
				player.set("is_crouching_brace", false)
			is_charging_big = false
			_had_plate_hold = false
			big_charge_timer = 2.0
			plate_hold_duration = 0.0
			_shoot_spiral_and_dense_fan_burst()
			var gm := get_node_or_null("/root/GameManager")
			if gm:
				gm.notice.emit("⚠️ Thả phím G hoặc rời công tắc sớm! Boss hủy nạp, bắn quạt dày & xoáy tròn 1 đợt!")
		else:
			if is_instance_valid(player) and bool(player.get("is_crouching_brace")):
				player.set("is_crouching_brace", false)
			plate_hold_duration = 0.0

		if is_charging_big and state_timer <= 0.0:
			# Hết thời gian nạp mà Sam chưa giữ đủ 2 giây
			is_charging_big = false
			_had_plate_hold = false
			big_charge_timer = 0.0
			_shoot_spiral_and_dense_fan_burst()
			var gm := get_node_or_null("/root/GameManager")
			if gm:
				gm.notice.emit("⚠️ Hết thời gian nạp! Boss hủy nạp, bắn quạt dày & xoáy tròn 1 đợt!")

func _process_phase3(delta: float) -> void:
	# Bendgate (35% -> 0%): Thân boss cong dần theo sát thương, tốc độ lao +30%, đường lao hơi chéo, đạn lệch ngẫu nhiên ±10°
	state_timer -= delta
	match sub_state:
		0: # Telegraph vệt sáng đỏ cảnh báo đường lao hơi chéo
			velocity = Vector2.ZERO
			global_position.y = lerpf(global_position.y, floor_y, delta * 10.0)
			if state_timer <= 0.0:
				sub_state = 1
				state_timer = 0.65
				# Tốc độ lao +30% (440 * 1.3 = 572 px/s) và đường lao hơi chéo (nhấc lên rồi lao chéo xuống)
				velocity.x = facing * 572.0
				velocity.y = -115.0
				_shoot_fan_bullets(5, randf_range(-deg_to_rad(10.0), deg_to_rad(10.0)))
		1: # Đang lao hơi chéo
			velocity.y += 340.0 * delta # Đường bay chéo cắt xuống mặt sàn
			move_and_slide()
			if global_position.y > floor_y:
				global_position.y = floor_y
			if state_timer <= 0.0 or is_on_wall():
				sub_state = 2
				state_timer = 0.85
				velocity = Vector2.ZERO
				global_position.y = floor_y
		2: # Khựng tạm dừng ngắn cuối đường lao
			velocity = Vector2.ZERO
			global_position.y = floor_y
			if state_timer <= 0.0:
				sub_state = 0
				state_timer = 0.45
				var players := get_tree().get_nodes_in_group("player")
				if players.size() > 0:
					facing = 1.0 if (players[0] as Node2D).global_position.x > global_position.x else -1.0

func _start_big_charge() -> void:
	is_charging_big = true
	state_timer = 10.0 # Chiếu sáng nạp năng lượng 10 giây
	plate_hold_duration = 0.0
	_had_plate_hold = false

	# Cố định ở công tắc bên phải màn hình theo đúng yêu cầu
	active_target_plate = get_node_or_null(right_plate_node) as Node2D
	if active_target_plate == null:
		active_target_plate = get_node_or_null(left_plate_node) as Node2D

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("⚡ MẮT LASER CHIẾU SÁNG NẠP NĂNG LƯỢNG! Hãy tới công tắc bên phải và [GIỮ PHÍM G] 2 giây để Neo bắn phá lõi!")

func _neo_snipe_core() -> void:
	is_charging_big = false
	big_charge_timer = 0.0
	barrier_active = false
	stunned_timer = 6.0 # Boss choáng 6 giây

	# Neo xuất hiện vị trí yểm trợ và khai hỏa S Pen Laser cực đại phá tan Lõi
	var core_global_pos := global_position + Vector2(0.0, -165.0)
	var neos := get_tree().get_nodes_in_group("neo_companion")
	if neos.size() > 0:
		var neo = neos[0]
		var p_first := get_tree().get_first_node_in_group("player") as Node2D
		var neo_x := (p_first.global_position.x - 55.0) if is_instance_valid(p_first) else (global_position.x - facing * 240.0)
		neo.global_position = Vector2(neo_x, floor_y - 20.0)
		_spen_strike_origin = neo.global_position - global_position
		if neo.has_method("shoot_spen_at"):
			neo.call("shoot_spen_at", core_global_pos)
		if neo.has_method("say_short"):
			neo.call("say_short", "S PEN TỐI THƯỢNG — PHÁ NÁT LÕI KHÓA!", 2.5)
	else:
		_spen_strike_origin = Vector2(-facing * 320.0, -140.0)

	_spen_strike_active = true
	_spen_strike_timer = 1.2

	# Rung chấn màn hình mạnh mẽ
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.call("shake", 16.0, 0.45)

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("💥 NEO BẮN S PEN XUYÊN PHÁ LÕI KHÓA! Màn khóa vỡ tan, Boss CHOÁNG 6 GIÂY — Sam áp sát chém mau!")

func _transition_to_phase(new_phase: Phase) -> void:
	current_phase = new_phase
	phase_changed.emit(int(new_phase))
	sub_state = 0
	state_timer = 0.8
	is_charging_big = false

	var gm := get_node_or_null("/root/GameManager")
	if new_phase == Phase.PHASE2_COUPLE:
		barrier_active = true
		if gm:
			gm.notice.emit("🔒 GIAI ĐOẠN 2: \"KHÓA CỬA\" — Boss dựng Màn Khóa Năng Lượng & Lõi Khóa trên cao!")
	elif new_phase == Phase.PHASE3_BENDGATE:
		barrier_active = false
		global_position.y = floor_y
		if gm:
			gm.notice.emit("💥 GIAI ĐOẠN 3: \"BENDGATE\" — Thân boss cong dần theo sát thương, tốc độ lao +30%, đường lao hơi chéo & đạn lệch ±10°!")

func _shoot_spiral_and_dense_fan_burst() -> void:
	# 1. Bắn quạt dày 8 viên hướng về phía Sam
	_shoot_fan_bullets(8, 0.0)

	# 2. Bắn 1 đợt đạn xoáy tròn (12 viên tỏa xoáy 360 độ quanh thân Boss)
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()
	var center_origin := global_position + Vector2(0.0, -75.0)
	var spiral_count := 12
	for i in range(spiral_count):
		var ang := float(i) * (TAU / float(spiral_count)) + 0.25
		var dir := Vector2(cos(ang), sin(ang))
		var bullet := BossBullet.new()
		bullet.z_index = 10
		# Vận tốc xoáy nhẹ theo chiều kim đồng hồ
		var tangent := Vector2(-dir.y, dir.x) * 0.22
		bullet.velocity = (dir + tangent).normalized() * 275.0
		scene_root.add_child(bullet)
		bullet.global_position = center_origin + dir * 28.0

func _shoot_fan_bullets(count: int, angle_offset: float) -> void:
	var target_dir := Vector2(facing, 0.2).normalized()
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		var p_node := players[0] as Node2D
		target_dir = ((p_node.global_position + Vector2(0.0, 20.0)) - (global_position + Vector2(0.0, -70.0))).normalized()

	var base_angle := target_dir.angle() + angle_offset
	var spread := 0.72 if count >= 8 else 0.65
	var spawn_origin := global_position + Vector2(facing * 30.0, -70.0)
	var scene_root: Node = get_tree().current_scene
	if scene_root == null:
		scene_root = get_parent()

	for i in range(count):
		var frac := float(i) / float(maxi(1, count - 1)) - 0.5
		# Giai đoạn 3 (Bendgate): đạn lệch ngẫu nhiên ±10°
		var jitter := randf_range(-deg_to_rad(10.0), deg_to_rad(10.0)) if current_phase == Phase.PHASE3_BENDGATE else 0.0
		var angle := base_angle + frac * spread + jitter
		var dir := Vector2(cos(angle), sin(angle))

		var bullet := BossBullet.new()
		bullet.z_index = 10
		bullet.velocity = dir * 320.0
		scene_root.add_child(bullet)
		bullet.global_position = spawn_origin + dir * 25.0

func take_hit(damage: float, _hit_dir: Vector2) -> void:
	if current_phase == Phase.DEAD or current_phase == Phase.INTRO:
		return

	# Nếu Màn Khóa Năng Lượng đang bật và chưa bị phá (Giai đoạn 2):
	if current_phase == Phase.PHASE2_COUPLE and barrier_active and stunned_timer <= 0.0:
		var gm := get_node_or_null("/root/GameManager")
		if gm:
			gm.notice.emit("🛡️ MÀN KHÓA NĂNG LƯỢNG — Không thể chém trực diện! Hãy đợi nạp để Neo phá lõi!")
		# Hiệu ứng tóe tia lửa bảo vệ
		var tw_shield := create_tween()
		tw_shield.tween_property(self, "modulate", Color(0.4, 1.8, 2.5, 1.0), 0.08)
		tw_shield.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.12)
		return

	current_hp -= damage
	# Khi đang trong Giai đoạn 2 (đang choáng 6s), giữ ngưỡng tối thiểu 35% HP để hết 6s choáng Boss sẽ bắn quạt xoáy rồi chuyển sang Giai đoạn 3 (Bendgate)
	if current_phase == Phase.PHASE2_COUPLE and stunned_timer > 0.0:
		current_hp = maxf(current_hp, max_hp * 0.35)
	_update_hud()

	# Chớp trắng khi trúng đòn
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(2.5, 2.5, 2.5, 1.0), 0.05)
	tw.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.1)

	if current_hp <= 0.0:
		die()

func take_damage(dmg: float, _is_boss_attack: bool = false) -> void:
	take_hit(dmg, Vector2.ZERO)

func _update_hud() -> void:
	if boss_hud_bar:
		boss_hud_bar.max_value = max_hp
		boss_hud_bar.value = current_hp

func die() -> void:
	current_phase = Phase.DEAD
	barrier_active = false
	velocity = Vector2.ZERO
	global_position.y = floor_y
	if hurtbox:
		hurtbox.set_deferred("monitorable", false)
		hurtbox.set_deferred("monitoring", false)
	if hitbox:
		hitbox.set_deferred("monitorable", false)
		hitbox.set_deferred("monitoring", false)
	if boss_hud_bar:
		boss_hud_bar.visible = false
	defeated.emit()

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("boss_iphone6_defeated", true)
		gm.set_meta("boss_iphone6_memory", true)
		gm.fill_ultimate_full()
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0 and players[0].has_method("heal"):
			players[0].heal(999)
		gm.notice.emit("🏆 BOSS IPHONE 6 GỤC NGÃ (CONG GẬP ĐÔI & TÓE ĐIỆN)! Rơi Rương Báu Kẻ Canh Giữ + Hiện Mảnh Ký Ức S4 gần Điểm Lưu (+ Hồi đầy HP/Ultimate)!")
		if gm.has_method("spawn_golden_essence_orbs"):
			gm.spawn_golden_essence_orbs(global_position + Vector2(0, -60), 10)

	var p := get_parent()
	if p != null:
		# 1. Rương báu của kẻ canh giữ rơi từ thân Boss gục ngã xuống đất kèm hiệu ứng lóe sáng
		var chest_drop := p.get_node_or_null("WardenChest_R09") as Node2D
		var drop_x := global_position.x - 85.0 * facing
		var chest_start := global_position + Vector2(0.0, -70.0)
		if chest_drop != null:
			if chest_drop.has_method("reveal_drop_with_flash"):
				chest_drop.call("reveal_drop_with_flash", Vector2(drop_x, chest_start.y), floor_y, Color(1.0, 0.85, 0.25))
			elif chest_drop.has_method("reveal_from_hold"):
				chest_drop.global_position = Vector2(drop_x, floor_y)
				chest_drop.call("reveal_from_hold")
			else:
				chest_drop.global_position = Vector2(drop_x, floor_y)
				chest_drop.visible = true
		else:
			chest_drop = DanangItemsScene.instantiate()
			chest_drop.name = "WardenChest_R09"
			chest_drop.item_type = 12 # WARDEN_CHEST
			p.call_deferred("add_child", chest_drop)
			chest_drop.set_deferred("global_position", Vector2(drop_x, floor_y))

		# 2. Mảnh ghép ký ức S4 rơi lóe sáng rực rỡ ở gần khu vực Điểm Lưu cuối màn
		var shard_s4_drop := p.get_node_or_null("MemoryShard_S4_R09") as Node2D
		var cp_node := p.get_node_or_null("Checkpoint_R09_PostBoss_S4") as Node2D
		var s4_global_x := (cp_node.global_position.x - 85.0) if cp_node != null else (global_position.x + 480.0)
		var s4_start := Vector2(s4_global_x, floor_y - 120.0)
		if shard_s4_drop != null:
			if shard_s4_drop.has_method("reveal_drop_with_flash"):
				shard_s4_drop.call("reveal_drop_with_flash", s4_start, floor_y, Color(0.35, 0.92, 1.0))
			elif shard_s4_drop.has_method("reveal_from_hold"):
				shard_s4_drop.global_position = Vector2(s4_global_x, floor_y)
				shard_s4_drop.call("reveal_from_hold")
			else:
				shard_s4_drop.global_position = Vector2(s4_global_x, floor_y)
				shard_s4_drop.visible = true
		else:
			shard_s4_drop = DanangItemsScene.instantiate()
			shard_s4_drop.name = "MemoryShard_S4_R09"
			shard_s4_drop.item_type = 11 # MEMORY_SHARD_S4
			p.call_deferred("add_child", shard_s4_drop)
			shard_s4_drop.set_deferred("global_position", Vector2(s4_global_x, floor_y))

	# Làm hiện điểm lưu cuối màn R09 sau khi hạ Boss
	for cp in get_tree().get_nodes_in_group("checkpoints"):
		if cp.has_method("update_visual"):
			cp.call_deferred("update_visual")

	queue_redraw()

func _on_hitbox_body_entered(body: Node2D) -> void:
	if current_phase == Phase.DEAD or current_phase == Phase.INTRO or stunned_timer > 0.0:
		return
	if body.is_in_group("player"):
		# Đòn lao ở GĐ3 = 2 HP, đòn thường = 1 HP
		var dmg := 2.0 if current_phase == Phase.PHASE3_BENDGATE else 1.0
		var dir := Vector2(facing, -0.3).normalized()
		if body.has_method("take_hit"):
			body.take_hit(dmg, dir, true)
		elif body.has_method("take_damage"):
			body.take_damage(int(dmg), global_position, true)

func _draw() -> void:
	var pulse := 0.85 + 0.15 * sin(_time * 4.5)

	# 0. Vẽ luồng ánh sáng ngọn hải đăng rọi chiếu trong Intro
	if _intro_spotlight_alpha > 0.01:
		_draw_intro_spotlight()

	# 1. Vẽ Telegraph vệt sáng báo trước 0.5s ở Giai đoạn 1 & 3
	if sub_state == 0 and (current_phase == Phase.PHASE1_SLIDE or current_phase == Phase.PHASE3_BENDGATE):
		var laser_len := facing * 460.0
		if current_phase == Phase.PHASE3_BENDGATE:
			# Đường lao hơi chéo ở Giai đoạn 3 (Bendgate)
			var mid_pt := Vector2(laser_len * 0.48, -58.0)
			var end_pt := Vector2(laser_len, -4.0)
			draw_line(Vector2(0, -12), mid_pt, Color(1.0, 0.22, 0.18, 0.88 * pulse), 4.0)
			draw_line(mid_pt, end_pt, Color(1.0, 0.22, 0.18, 0.88 * pulse), 4.0)
			draw_line(Vector2(0, -12), mid_pt, Color(1.0, 0.95, 0.75, 0.92), 1.6)
			draw_line(mid_pt, end_pt, Color(1.0, 0.95, 0.75, 0.92), 1.6)
			draw_circle(end_pt, 6.5, Color(1.0, 0.3, 0.2, 0.92))
		else:
			draw_line(Vector2(0, -6), Vector2(laser_len, -6), Color(1.0, 0.25, 0.20, 0.85 * pulse), 3.5)
			draw_line(Vector2(0, -6), Vector2(laser_len, -6), Color(1.0, 0.95, 0.75, 0.90), 1.4)
			draw_circle(Vector2(laser_len, -6), 6.0, Color(1.0, 0.3, 0.2, 0.9))

	# 2. Vẽ Sprite Boss Monster iPhone 6
	var btex := ART.get_boss_iphone6_texture()
	var b_w := 160.0
	var b_h := 160.0
	var b_rect := Rect2(Vector2(-b_w * 0.5, -b_h), Vector2(b_w, b_h))

	# Tính độ cong Bendgate (Giai đoạn 3: cong dần theo sát thương từ 35% -> 0%)
	var bend_ratio := 0.0
	if current_phase == Phase.PHASE3_BENDGATE:
		var hp_r := current_hp / max_hp
		bend_ratio = clampf((0.35 - hp_r) / 0.35, 0.0, 1.0)

	if current_phase == Phase.DEAD:
		# Gục: Thân Boss CONG GẬP ĐÔI (nửa dưới và nửa trên gập hẳn vào nhau tại khớp lưng) + TÓE ĐIỆN liên tục!
		if btex:
			var tsz := btex.get_size()
			# Nửa thân dưới nằm đổ nghiêng trên mặt sàn
			draw_set_transform(Vector2(-10.0 * facing, -4.0), -0.35 * facing, Vector2(facing, 0.85))
			draw_texture_rect_region(
				btex,
				Rect2(Vector2(-b_w * 0.5, -b_h * 0.5), Vector2(b_w, b_h * 0.5)),
				Rect2(0.0, tsz.y * 0.5, tsz.x, tsz.y * 0.5),
				Color(0.55, 0.45, 0.45, 0.95)
			)
			# Nửa thân trên gập đôi hẳn về phía trước (~115 độ) tại điểm gãy Bendgate
			draw_set_transform(Vector2(8.0 * facing, -34.0), 1.38 * facing, Vector2(facing, 0.85))
			draw_texture_rect_region(
				btex,
				Rect2(Vector2(-b_w * 0.5, -b_h * 0.5), Vector2(b_w, b_h * 0.5)),
				Rect2(0.0, 0.0, tsz.x, tsz.y * 0.5),
				Color(0.50, 0.40, 0.40, 0.95)
			)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Tia điện xanh-vàng tóe ra liên tục tại vết gập đôi
		var spark_origin := Vector2(4.0 * facing, -30.0)
		draw_circle(spark_origin, 14.0 * pulse, Color(0.30, 0.92, 1.0, 0.32))
		for s in range(7):
			var sp_ang := _time * 9.0 + float(s) * (TAU / 7.0) + sin(_time * 15.0 + float(s)) * 0.4
			var sp_r := 18.0 + fmod(float(s * 13) + _time * 60.0, 34.0)
			var mid_sp := spark_origin + Vector2(cos(sp_ang + 0.25), sin(sp_ang + 0.25)) * (sp_r * 0.55)
			var end_sp := spark_origin + Vector2(cos(sp_ang), sin(sp_ang)) * sp_r
			var col_sp := Color(0.35, 0.95, 1.0, 0.92) if (s % 2 == 0) else Color(1.0, 0.92, 0.30, 0.92)
			draw_line(spark_origin, mid_sp, col_sp, 2.4)
			draw_line(mid_sp, end_sp, Color(1.0, 1.0, 1.0, 0.95), 1.6)
		return

	# Vẽ Boss đang hoạt động
	if btex:
		var draw_scale_x := float(facing)
		if current_phase == Phase.PHASE3_BENDGATE and bend_ratio > 0.02:
			# Vẽ thân Boss cong gập dần tại khớp giữa theo sát thương (Bendgate)
			var tsz := btex.get_size()
			var lower_lean := -0.14 * bend_ratio * facing
			var upper_bend := (0.22 + 0.62 * bend_ratio) * facing
			draw_set_transform(Vector2(0.0, 0.0), lower_lean, Vector2(draw_scale_x, 1.0))
			draw_texture_rect_region(
				btex,
				Rect2(Vector2(-b_w * 0.5, -b_h * 0.52), Vector2(b_w, b_h * 0.52)),
				Rect2(0.0, tsz.y * 0.48, tsz.x, tsz.y * 0.52),
				Color(1.0, 0.78, 0.72, 1.0)
			)
			var hinge_pos := Vector2(sin(lower_lean) * (-b_h * 0.48), -b_h * 0.48)
			draw_set_transform(hinge_pos, upper_bend, Vector2(draw_scale_x, 1.0))
			draw_texture_rect_region(
				btex,
				Rect2(Vector2(-b_w * 0.5, -b_h * 0.52), Vector2(b_w, b_h * 0.52)),
				Rect2(0.0, 0.0, tsz.x, tsz.y * 0.52),
				Color(1.0, 0.72 + 0.28 * (1.0 - bend_ratio), 0.68 + 0.32 * (1.0 - bend_ratio), 1.0)
			)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var bend_angle := 0.0
			if current_phase == Phase.PHASE2_COUPLE and stunned_timer <= 0.0:
				bend_angle = sin(_time * 2.8) * 0.05 * facing
			draw_set_transform(Vector2(0, 0), bend_angle, Vector2(draw_scale_x, 1.0))
			draw_texture_rect(btex, b_rect, false, Color(1.0, 1.0, 1.0, 1.0))
			draw_circle(Vector2(12 * facing, -100), 10.0, Color(1.0, 0.18, 0.12, 0.35 * pulse))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Tia sét quá tải thân máy ở Giai đoạn 3 (Bendgate)
	if current_phase == Phase.PHASE3_BENDGATE and bend_ratio > 0.15:
		for i in range(3):
			var arc_y := randf_range(-40.0, -120.0)
			draw_line(Vector2(-25, arc_y), Vector2(25, arc_y + randf_range(-15, 15)), Color(1.0, 0.3, 0.2, 0.75 * pulse), 2.0)

	# 3. Vẽ Màn Khóa Năng Lượng (Giai đoạn 2)
	if current_phase == Phase.PHASE2_COUPLE and barrier_active and stunned_timer <= 0.0:
		_draw_energy_barrier(pulse)

	# 4. Vẽ Lõi Khóa Năng Lượng trên cao (Giai đoạn 2)
	if current_phase == Phase.PHASE2_COUPLE and barrier_active:
		_draw_lock_core(pulse)

	# 5. Cột sáng chỉ định công tắc áp lực đang nạp
	if is_charging_big and is_instance_valid(active_target_plate):
		_draw_plate_beacon(pulse)

	# 6. Hiệu ứng Neo bắn S Pen xuyên phá Lõi Khóa
	if _spen_strike_active:
		_draw_spen_strike()

	# 7. Hiệu ứng Boss choáng 4 giây
	if stunned_timer > 0.0:
		_draw_stun_sparks(pulse)

func _draw_intro_spotlight() -> void:
	# Chùm sáng hải đăng cực đại rọi từ góc trên bên trái phủ trùm qua Boss và Sam
	var beam_origin := Vector2(-480.0, -420.0)
	var pts := PackedVector2Array([
		beam_origin,
		Vector2(-260.0, 0.0),
		Vector2(180.0, 0.0),
	])
	var beam_col := Color(1.0, 0.95, 0.72, 0.40 * _intro_spotlight_alpha)
	draw_colored_polygon(pts, beam_col)
	var core_pts := PackedVector2Array([
		beam_origin,
		Vector2(-140.0, 0.0),
		Vector2(60.0, 0.0),
	])
	var core_col := Color(1.0, 1.0, 0.95, 0.65 * _intro_spotlight_alpha)
	draw_colored_polygon(core_pts, core_col)
	draw_circle(Vector2(0, -60), 90.0, Color(1.0, 0.92, 0.65, 0.22 * _intro_spotlight_alpha))
	draw_circle(Vector2(-180, -30), 75.0, Color(1.0, 0.92, 0.65, 0.18 * _intro_spotlight_alpha))

func _draw_energy_barrier(pulse: float) -> void:
	# Màn chắn năng lượng lục giác vững chắc che chắn trực diện Boss
	var shield_h := 150.0
	var shield_w := 90.0
	var shield_center := Vector2(facing * 30.0, -75.0)

	# Quầng sáng lục giác bảo vệ
	draw_circle(shield_center, 78.0, Color(0.18, 0.85, 1.0, 0.20 * pulse))
	draw_circle(shield_center, 52.0, Color(0.85, 0.95, 1.0, 0.28 * pulse))

	# Khung năng lượng hình khiên
	var pts := PackedVector2Array([
		shield_center + Vector2(-shield_w * 0.5, -shield_h * 0.4),
		shield_center + Vector2(0.0, -shield_h * 0.55),
		shield_center + Vector2(shield_w * 0.5, -shield_h * 0.4),
		shield_center + Vector2(shield_w * 0.5, shield_h * 0.35),
		shield_center + Vector2(0.0, shield_h * 0.52),
		shield_center + Vector2(-shield_w * 0.5, shield_h * 0.35),
	])
	draw_colored_polygon(pts, Color(0.15, 0.75, 1.0, 0.25 * pulse))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.45, 0.95, 1.0, 0.95), 2.5)

	# Chữ hiển thị cảnh báo
	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, shield_center + Vector2(-42, -10), "LOCK SHIELD", HORIZONTAL_ALIGNMENT_CENTER, 84, 8, Color(0.8, 1.0, 1.0, 0.95 * pulse))

func _draw_lock_core(pulse: float) -> void:
	# Lõi khóa ở tầm cao (y = -165) ngoài tầm chém của Sam
	var core_pos := Vector2(0.0, -165.0)
	var core_col := Color(1.0, 0.25, 0.20) if is_charging_big else Color(0.25, 0.85, 1.0)

	# Vòng năng lượng xoay quanh lõi
	draw_circle(core_pos, 28.0, Color(core_col.r, core_col.g, core_col.b, 0.22 * pulse))
	draw_arc(core_pos, 22.0, _time * 3.0, _time * 3.0 + TAU * 0.75, 18, Color(1.0, 0.9, 0.4, 0.9), 2.5)
	draw_arc(core_pos, 15.0, -_time * 4.0, -_time * 4.0 + TAU * 0.75, 14, core_col, 2.0)

	# Hạt nhân lõi rực sáng
	draw_circle(core_pos, 9.0, core_col)
	draw_circle(core_pos, 4.5, Color(1.0, 1.0, 1.0, 0.95))

	# Dây dẫn năng lượng nối từ lõi xuống đỉnh đầu Boss
	draw_line(core_pos + Vector2(0, 12), Vector2(0, -140), Color(core_col.r, core_col.g, core_col.b, 0.75 * pulse), 2.0)

	var font := ThemeDB.fallback_font
	if font:
		var status_str := "⚡ LÕI NẠP: GIỮ CÔNG TẮC 2s!" if is_charging_big else "LÕI KHÓA (TRÊN CAO)"
		var txt_col := Color(1.0, 0.85, 0.2, 0.95) if is_charging_big else Color(0.7, 0.9, 1.0, 0.85)
		draw_string(font, core_pos + Vector2(-60, -30), status_str, HORIZONTAL_ALIGNMENT_CENTER, 120, 8, txt_col)

func _draw_plate_beacon(pulse: float) -> void:
	if not is_instance_valid(active_target_plate):
		return
	var rel_x := active_target_plate.global_position.x - global_position.x

	# 1. Trạm Mắt Laser Emitter gắn trên giàn khung trên cao (y = -460)
	var eye_y := -460.0
	# Giá đỡ kim loại công nghệ cao
	draw_rect(Rect2(rel_x - 36.0, eye_y - 32.0, 72.0, 24.0), Color(0.08, 0.12, 0.18, 0.95))
	draw_rect(Rect2(rel_x - 36.0, eye_y - 32.0, 72.0, 24.0), Color(0.28, 0.75, 0.95, 0.95), false, 2.0)
	draw_line(Vector2(rel_x, -540.0), Vector2(rel_x, eye_y - 32.0), Color(0.4, 0.5, 0.65, 0.9), 4.0)

	# Khối cầu mắt laser cơ khí
	draw_circle(Vector2(rel_x, eye_y), 24.0, Color(0.06, 0.10, 0.16, 0.95))
	draw_arc(Vector2(rel_x, eye_y), 24.0, 0.0, TAU, 28, Color(0.25, 0.9, 1.0, 0.95), 2.5)

	# Ống kính & con ngươi laser đỏ rực
	draw_circle(Vector2(rel_x, eye_y), 13.0, Color(1.0, 0.15, 0.15, 0.95))
	draw_circle(Vector2(rel_x, eye_y), 6.0, Color(1.0, 0.95, 0.75, 1.0))
	draw_arc(Vector2(rel_x, eye_y), 18.0, _time * 5.0, _time * 5.0 + PI * 0.9, 14, Color(1.0, 0.85, 0.3, 0.95), 2.5)

	# 2. Chùm tia Laser khổng lồ bắn thẳng từ Mắt Laser xuống công tắc
	var p_top_l := Vector2(rel_x - 32.0, eye_y + 12.0)
	var p_top_r := Vector2(rel_x + 32.0, eye_y + 12.0)
	var p_bot_l := Vector2(rel_x - 26.0, 0.0)
	var p_bot_r := Vector2(rel_x + 26.0, 0.0)
	draw_colored_polygon(PackedVector2Array([p_top_l, p_top_r, p_bot_r, p_bot_l]), Color(0.12, 0.88, 1.0, 0.32 * pulse))
	# Lõi laser trắng rực ở trung tâm tia sáng
	draw_line(Vector2(rel_x, eye_y + 12.0), Vector2(rel_x, 0.0), Color(1.0, 1.0, 0.85, 0.95 * pulse), 4.0)

	# 3. Vòng tròn đồng tâm và sóng năng lượng dưới chân công tắc
	draw_arc(Vector2(rel_x, 0.0), 32.0, 0.0, TAU, 32, Color(0.2, 0.95, 1.0, 0.90 * pulse), 3.0)
	draw_arc(Vector2(rel_x, 0.0), 48.0, 0.0, TAU, 36, Color(1.0, 0.85, 0.25, 0.70 * pulse), 2.0)

	# 4. Mũi tên nhấp nhô và huy hiệu hướng dẫn GIỮ PHÍM G
	var font := ThemeDB.fallback_font
	var arrow_y := -60.0 + sin(_time * 6.0) * 6.0
	var arrow_pts := PackedVector2Array([
		Vector2(rel_x - 12.0, arrow_y - 12.0),
		Vector2(rel_x + 12.0, arrow_y - 12.0),
		Vector2(rel_x, arrow_y),
	])
	draw_colored_polygon(arrow_pts, Color(1.0, 0.9, 0.2, 0.95))

	var badge_w := 180.0
	var badge_h := 28.0
	var badge_rect := Rect2(rel_x - badge_w * 0.5, arrow_y - 44.0, badge_w, badge_h)
	draw_rect(badge_rect, Color(0.03, 0.07, 0.14, 0.95))
	draw_rect(badge_rect, Color(0.25, 0.90, 1.0, 0.98), false, 2.0)

	# Vòng tiến trình nạp (0 -> 2 giây)
	var hold_ratio := clampf(plate_hold_duration / 2.0, 0.0, 1.0)
	if plate_hold_duration > 0.0:
		var gauge_pos := Vector2(rel_x + 72.0, arrow_y - 30.0)
		draw_arc(gauge_pos, 8.5, 0.0, TAU, 16, Color(0.2, 0.3, 0.4, 0.8), 2.5)
		draw_arc(gauge_pos, 8.5, -PI * 0.5, -PI * 0.5 + TAU * hold_ratio, 20, Color(1.0, 0.85, 0.2, 1.0), 3.5)

	if font:
		var prompt_txt: String
		var txt_col: Color
		if plate_hold_duration > 0.0:
			prompt_txt = "⚡ CO NGƯỜI GIỮ G: %.1fs / 2.0s" % plate_hold_duration
			txt_col = Color(1.0, 0.92, 0.3, 1.0)
		else:
			prompt_txt = "[GIỮ PHÍM G] (2s)"
			txt_col = Color(0.85, 0.98, 1.0, 0.95 * pulse)
		draw_string(font, Vector2(rel_x - badge_w * 0.5, arrow_y - 26.0), prompt_txt, HORIZONTAL_ALIGNMENT_CENTER, int(badge_w), 10, txt_col)

func _draw_spen_strike() -> void:
	var core_pos := Vector2(0.0, -165.0)
	var progress := 1.0 - (_spen_strike_timer / 1.0) # 0.0 -> 1.0

	# 1. Tia laser S Pen cực đại rực sáng từ Neo xuyên thẳng vào Lõi
	var beam_col := Color(0.2, 0.95, 1.0, 0.95 * (1.0 - progress * 0.35))
	draw_line(_spen_strike_origin, core_pos, beam_col, 16.0)
	draw_line(_spen_strike_origin, core_pos, Color(1.0, 1.0, 0.75, 1.0), 6.0)

	# 2. Đầu bút S Pen bằng vàng lao vút qua không gian
	var tip_pos := _spen_strike_origin.lerp(core_pos, clampf(progress * 2.2, 0.0, 1.0))
	draw_circle(tip_pos, 22.0, Color(0.25, 0.9, 1.0, 0.85))
	draw_circle(tip_pos, 12.0, Color(1.0, 0.9, 0.2, 1.0))
	draw_circle(tip_pos, 6.0, Color(1.0, 1.0, 1.0, 1.0))

	# 3. Vụ nổ năng lượng tại Lõi Khóa
	var expl_radius := 45.0 + progress * 70.0
	draw_circle(core_pos, expl_radius, Color(0.3, 0.9, 1.0, 0.45 * (1.0 - progress)))
	draw_arc(core_pos, expl_radius, 0.0, TAU, 32, Color(1.0, 0.95, 0.4, 0.95 * (1.0 - progress)), 4.5)

	# 4. Các mảnh vỡ màn khóa năng lượng vỡ tan bắn tung tóe
	for i in range(10):
		var shard_ang := float(i) * (TAU / 10.0) + _time * 3.0
		var shard_dist := 35.0 + progress * 130.0
		var shard_pos := core_pos + Vector2(cos(shard_ang), sin(shard_ang)) * shard_dist
		draw_rect(Rect2(shard_pos.x - 7, shard_pos.y - 7, 14, 14), Color(0.4, 0.95, 1.0, 0.85 * (1.0 - progress)))

func _draw_stun_sparks(pulse: float) -> void:
	# Vẽ các ngôi sao choáng và tia điện quanh đầu Boss khi bị hạ gục
	var head_pos := Vector2(0.0, -110.0)
	for i in range(4):
		var ang := _time * 4.0 + float(i) * (TAU / 4.0)
		var star_pos := head_pos + Vector2(cos(ang) * 36.0, sin(ang) * 14.0)
		draw_circle(star_pos, 6.0, Color(1.0, 0.9, 0.2, 0.95))
		draw_circle(star_pos, 3.0, Color(1.0, 1.0, 1.0, 1.0))

	var font := ThemeDB.fallback_font
	if font:
		draw_string(font, head_pos + Vector2(-65, -35), "⚡ CHOÁNG 6s! ÁP SÁT CHÉM! ⚡", HORIZONTAL_ALIGNMENT_CENTER, 130, 9, Color(1.0, 0.95, 0.3, 0.98 * pulse))

# --- Boss Bullet Inner Class ---
class BossBullet extends Area2D:
	var velocity: Vector2 = Vector2.ZERO
	var lifetime: float = 4.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2 # Player
		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 9.0
		col.shape = shape
		add_child(col)
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		global_position += velocity * delta
		lifetime -= delta
		queue_redraw()
		if lifetime <= 0.0:
			queue_free()

	func _draw() -> void:
		# Đuôi đạn năng lượng
		if velocity.length_squared() > 10.0:
			var tail_dir := -velocity.normalized()
			draw_line(Vector2.ZERO, tail_dir * 18.0, Color(1.0, 0.35, 0.2, 0.65), 5.0)
		# Vầng sáng và lõi đạn
		draw_circle(Vector2.ZERO, 13.0, Color(1.0, 0.25, 0.15, 0.35))
		draw_circle(Vector2.ZERO, 8.5, Color(0.98, 0.20, 0.15, 0.95))
		draw_circle(Vector2.ZERO, 4.5, Color(1.0, 0.95, 0.6, 1.0))

	func _on_body_entered(body: Node2D) -> void:
		if body.is_in_group("player"):
			if body.has_method("take_hit"):
				body.take_hit(1.0, velocity.normalized(), true)
			elif body.has_method("take_damage"):
				body.take_damage(1, global_position, true)
		queue_free()

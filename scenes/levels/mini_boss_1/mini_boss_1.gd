extends "res://scenes/world/room_base.gd"

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

const Drone := preload("res://scenes/levels/mini_boss_1/mini_boss_1_drone.gd")
const KienDialogue := preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const KIEN_PORTRAIT := preload("res://assets/characters/npc_kien/kien_portrait.png")

const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const ALARM_INK := Color("#f28f84")
const CLEAR_INK := Color("#81eadb")

const BOSS_KEY := "mini_boss_1"
const FLOOR_Y := 590.0
const DOOR_TOP_Y := 350.0
const DOOR_H := FLOOR_Y - DOOR_TOP_Y
const LEFT_DOOR_X := 52.0
const RIGHT_DOOR_X := 1228.0
const DOOR_W := 36.0
const CONTACT_COOLDOWN := 0.65

@export_group("💬 Lời thoại KCC (Báo động Mini Boss 1)")
@export var kcc_speaker_name: String = "Kiên Cún Con"
@export_multiline var kcc_alarm_lines: PackedStringArray = PackedStringArray([
	"Thôi chết, ta quên tắt hệ thống báo động mất rồi. Đây là các Robot bảo vệ phòng thí nghiệm này, hãy tấn công hoặc nhảy lên đầu chúng 3 lần để tiêu diệt chúng nhé Sam"
])
## Nhập nhanh lời thoại nhiều dòng (mỗi dòng Enter là 1 hộp thoại). Nếu để trống sẽ dùng kcc_alarm_lines ở trên.
@export_multiline var kcc_quick_text: String = ""
@export var kcc_portrait: Texture2D = KIEN_PORTRAIT

var player: CharacterBody2D
var _player_shape: CollisionShape2D
var _entry_spawn_pos := Vector2(1140.0, 534.0)
var _entry_spawn_captured := false
var _contact_cooldown_left := 0.0
var _idle_redraw_accum := 0.0

var drones: Array[Drone] = []
var active_drone: Drone
var won := false
var current_phase := 1
var ai_enabled: bool:
	get:
		return not won and not _intro_playing
var maximum_health: int:
	get:
		return drones.size() * Drone.STOMPS_TO_DEFEAT
var health: int:
	get:
		var remaining := 0
		for drone in drones:
			remaining += drone.health
		return remaining

var _clock := 0.0
var _next_attack_in := 2.3
var _turn := 0
var _last_foot := Vector2.ZERO
var _intro_playing := false
var _door_progress := 0.0
var _door_tween: Tween
var _slam_sparks: Array[Dictionary] = []
var _relay := 1.0
@onready var _glow := PARTICLES.soft_texture()

@onready var _left_door_shape: CollisionShape2D = $LeftDoor/CollisionShape2D
@onready var _right_door_shape: CollisionShape2D = $RightDoor/CollisionShape2D
@onready var _portal_to_r02: Area2D = $Portals/To_R02
@onready var _portal_to_r01: Area2D = $Portals/To_R01

func _init() -> void:
	room_id = "Hanoi_MiniBoss1"
	room_title = "MINI BOSS 1 — BUỒNG BÁO ĐỘNG"
	major_region_id = "HANOI_RND"
	major_region_title = "Hà Nội R&D Center"
	camera_bounds = Rect2(0, 0, 1280, 720)

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint() or get_parent() == get_tree().root:
		return

	player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		_player_shape = player.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if not player.respawned.is_connected(_reset_encounter):
			player.respawned.connect(_reset_encounter)

	for drone in $Drones.get_children():
		drones.append(drone)
		drone.defeated.connect(_on_defeated.bind(drone))

	if is_instance_valid(_player_shape):
		_last_foot = _player_foot()

	var gm := get_node_or_null("/root/GameManager")
	var already_defeated := gm != null and bool(gm.defeated_bosses.get(BOSS_KEY, false))
	if already_defeated:
		won = true
		_door_progress = 0.0
		_set_doors_locked(false)
		for drone in drones:
			drone.intro_paused = false
			drone.deactivate_defeated()
	else:
		won = false
		_door_progress = 0.0
		_set_doors_locked(true)
		_intro_playing = true
		for drone in drones:
			drone.intro_paused = true
		_run_alarm_intro.call_deferred()

	if not Engine.is_editor_hint():
		preload("res://scenes/vfx/boss_feedback.gd").attach(self)

func _exit_tree() -> void:
	if is_instance_valid(player):
		if player.respawned.is_connected(_reset_encounter):
			player.respawned.disconnect(_reset_encounter)

func _capture_entry_spawn() -> void:
	if _entry_spawn_captured:
		return
	var from_r01 := get_node_or_null("Spawns/from_r01") as Marker2D
	var from_r02 := get_node_or_null("Spawns/from_r02") as Marker2D
	var center_x := camera_bounds.get_center().x
	if is_instance_valid(player) and player.global_position.x < center_x and is_instance_valid(from_r02):
		_entry_spawn_pos = from_r02.global_position
	elif is_instance_valid(from_r01):
		_entry_spawn_pos = from_r01.global_position
	else:
		_entry_spawn_pos = Vector2(1140.0, 534.0)
	_entry_spawn_captured = true

func _inward_facing() -> float:
	return 1.0 if _entry_spawn_pos.x < camera_bounds.get_center().x else -1.0

func _play_sfx(key: String, variation: float = 0.04, origin: Vector2 = Vector2.INF) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("play_sfx"):
		gm.call("play_sfx", key, variation, origin)

func _sync_combat_bgm(active_fight: bool) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	if active_fight:
		if gm.has_method("set_zone_bgm"):
			gm.call("set_zone_bgm", "BOSS")
	elif gm.has_method("update_room_bgm"):
		gm.call("update_room_bgm", room_id, scene_file_path)

func _set_doors_locked(locked: bool) -> void:
	if is_instance_valid(_left_door_shape):
		_left_door_shape.set_deferred("disabled", not locked)
	if is_instance_valid(_right_door_shape):
		_right_door_shape.set_deferred("disabled", not locked)
	if is_instance_valid(_portal_to_r02):
		_portal_to_r02.set_deferred("monitoring", not locked)
	if is_instance_valid(_portal_to_r01):
		_portal_to_r01.set_deferred("monitoring", not locked)

func _run_alarm_intro() -> void:
	if not is_inside_tree():
		return
	# Chờ màn hình preload tài nguyên & chuyển phòng hoàn tất giống R01 trước khi đóng cửa / mở thoại
	while is_inside_tree() and get_tree().get_meta("room_preloading", false):
		await get_tree().process_frame
	var wc := get_tree().get_first_node_in_group("world_controller") if is_inside_tree() else null
	while is_inside_tree() and is_instance_valid(wc) and bool(wc.get("transitioning")):
		await get_tree().process_frame
	if not is_inside_tree() or won:
		_intro_playing = false
		for drone in drones:
			drone.intro_paused = false
		return
	_capture_entry_spawn()
	if is_instance_valid(player):
		player.facing = _inward_facing()
		player.velocity = Vector2.ZERO
		player.menu_input_lock = 0.65
	await get_tree().create_timer(0.10).timeout
	if not is_inside_tree() or won:
		return
	# Hai cánh cửa sập xuống 2 phía bên trái và bên phải của map
	if _door_tween != null and _door_tween.is_running():
		_door_tween.kill()
	_door_tween = create_tween()
	_door_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_door_tween.tween_property(self, "_door_progress", 1.0, 0.28)
	await _door_tween.finished
	if not is_inside_tree() or won:
		return
	_spawn_slam_sparks(LEFT_DOOR_X)
	_spawn_slam_sparks(RIGHT_DOOR_X)
	_play_sfx("door_break", 0.04, Vector2(camera_bounds.get_center().x, FLOOR_Y))
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 11.0, 0.28)
	await get_tree().create_timer(0.18).timeout
	if not is_inside_tree() or not is_instance_valid(player) or won:
		_intro_playing = false
		for drone in drones:
			drone.intro_paused = false
		return
	var dialogue := KienDialogue.new()
	add_child(dialogue)
	var lines_to_show := PackedStringArray()
	if not kcc_quick_text.strip_edges().is_empty():
		for raw_line in kcc_quick_text.split("\n"):
			var trimmed := raw_line.strip_edges()
			if not trimmed.is_empty():
				lines_to_show.append(trimmed)
	if lines_to_show.is_empty():
		lines_to_show = kcc_alarm_lines
	dialogue.open_dialogue(
		kcc_speaker_name,
		lines_to_show,
		kcc_portrait if kcc_portrait != null else KIEN_PORTRAIT,
		player
	)
	await dialogue.closed
	if not is_inside_tree():
		return
	_intro_playing = false
	for drone in drones:
		drone.intro_paused = false
	if not won:
		_sync_combat_bgm(true)
	if is_instance_valid(_player_shape):
		_last_foot = _player_foot()

func _spawn_slam_sparks(door_x: float) -> void:
	for i in range(14):
		var angle := randf_range(-PI * 0.92, -PI * 0.08)
		var speed := randf_range(90.0, 260.0)
		_slam_sparks.append({
			"pos": Vector2(door_x + randf_range(-14.0, 14.0), FLOOR_Y - 2.0),
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"life": randf_range(0.28, 0.52),
			"size": randf_range(2.5, 5.5),
			"color": Color(1.0, 0.78, 0.28, 1.0) if i % 2 == 0 else Color(0.45, 0.95, 1.0, 1.0)
		})

func _open_doors_after_victory() -> void:
	_set_doors_locked(false)
	_relay = 0.0
	_play_sfx("door_break", 0.06, Vector2(camera_bounds.get_center().x, FLOOR_Y))
	for x in [LEFT_DOOR_X,RIGHT_DOOR_X]:
		preload("res://scenes/vfx/event_vfx.gd").spawn(self,to_global(Vector2(x,DOOR_TOP_Y+DOOR_H*0.5)),"door",Vector2(DOOR_W,DOOR_H))
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 7.5, 0.22)
	if _door_tween != null and _door_tween.is_running():
		_door_tween.kill()
	_door_tween = create_tween()
	_door_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_door_tween.tween_property(self, "_door_progress", 0.0, 0.55)

func _on_defeated(drone: Drone) -> void:
	if drone == active_drone:
		active_drone = null
		_next_attack_in = 0.8
	if not won and remaining_drones() == 0:
		won = true
		var gm := get_node_or_null("/root/GameManager")
		if gm != null:
			gm.defeated_bosses[BOSS_KEY] = true
			gm.notice.emit("Đã tiêu diệt hết Robot bảo vệ! 2 cánh cửa đã mở — lối sang R02 ở phía bên trái!")
		_sync_combat_bgm(false)
		_open_doors_after_victory()

func _reset_encounter() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.defeated_bosses.get(BOSS_KEY, false)):
		return
	_capture_entry_spawn()
	won = false
	_intro_playing = false
	active_drone = null
	_turn = 0
	_next_attack_in = 2.3
	_contact_cooldown_left = 0.0
	_door_progress = 1.0
	_relay = 1.0
	_slam_sparks.clear()
	_set_doors_locked(true)
	if is_instance_valid(player):
		var parent_2d := player.get_parent() as Node2D
		player.respawn_position = parent_2d.to_local(_entry_spawn_pos) if parent_2d != null else _entry_spawn_pos
		player.global_position = _entry_spawn_pos
		player.velocity = Vector2.ZERO
		player.facing = _inward_facing()
		player.reset_physics_interpolation()
	if is_instance_valid(_player_shape):
		_last_foot = _player_foot()
	for drone in drones:
		drone.intro_paused = false
		drone.reset_fight()
	_sync_combat_bgm(true)

func remaining_drones() -> int:
	var remaining := 0
	for drone in drones:
		if drone.health > 0:
			remaining += 1
	return remaining

func get_boss_title() -> String:
	return "ROBOT BẢO VỆ PHÒNG THÍ NGHIỆM"

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D
		if is_instance_valid(player):
			_player_shape = player.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if is_instance_valid(_player_shape):
				_last_foot = _player_foot()
	if not is_instance_valid(player) or not is_instance_valid(_player_shape):
		return
	if won or player.is_dead or _intro_playing:
		return
	_contact_cooldown_left = maxf(0.0, _contact_cooldown_left - delta)
	_check_drone_contact()
	if won or player.is_dead or (active_drone != null and active_drone.state != Drone.State.PATROL):
		return
	active_drone = null
	_next_attack_in -= delta
	if _next_attack_in > 0.0:
		return
	for i in range(drones.size()):
		_turn = posmod(_turn - 1, drones.size())
		var drone := drones[_turn]
		if drone.health > 0:
			active_drone = drone
			drone.begin_charge()
			return

func _player_foot() -> Vector2:
	var half_height := (_player_shape.shape as RectangleShape2D).size.y * 0.5
	return _player_shape.to_global(Vector2(0.0, half_height))

func _check_drone_contact() -> void:
	var size := (_player_shape.shape as RectangleShape2D).size
	var foot := _player_foot()
	for drone in drones:
		if drone.try_stomp(_last_foot, foot, size.x * 0.5):
			player.global_position.y -= foot.y - drone.head_y()
			player.apply_pogo(610.0, 0.08)
			_last_foot = Vector2(foot.x, drone.head_y())
			return
	_last_foot = foot
	if _contact_cooldown_left > 0.0 or player.is_invincible:
		return
	var bounds := Rect2(_player_shape.global_position - size * 0.5, size)
	for drone in drones:
		if drone.touches_body(bounds):
			_contact_cooldown_left = CONTACT_COOLDOWN
			player.take_damage(1, drone.global_position)
			return

func _process(delta: float) -> void:
	_clock += delta
	_relay = minf(1.0, _relay + delta / 0.82)
	for i in range(_slam_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _slam_sparks[i]
		var life := float(sp["life"]) - delta
		if life <= 0.0:
			_slam_sparks.remove_at(i)
			continue
		sp["life"] = life
		var vel: Vector2 = sp["vel"]
		vel.y += 720.0 * delta
		sp["vel"] = vel
		sp["pos"] = (sp["pos"] as Vector2) + vel * delta
	if won and _door_progress <= 0.001 and _slam_sparks.is_empty() and _relay >= 1.0:
		_idle_redraw_accum += delta
		if _idle_redraw_accum < 0.033:
			return
		_idle_redraw_accum = 0.0
	queue_redraw()

func _draw() -> void:
	_draw_security_lighting()

	_draw_blast_door(LEFT_DOOR_X)
	_draw_blast_door(RIGHT_DOOR_X)

	for sp in _slam_sparks:
		var col: Color = sp["color"]
		col.a = clampf(float(sp["life"]) * 2.4, 0.0, 1.0)
		var head: Vector2 = sp["pos"]
		var velocity: Vector2 = sp["vel"]
		var sz_f := float(sp["size"])
		VFX_ART.draw_optical_flare(self, head, Vector2(sz_f * 4.2, sz_f * 1.6), velocity.angle(), col, col.a * 0.92)

	if won and _door_progress <= 0.25:
		var pulse := 0.65 + 0.35 * sin(_clock * 4.5)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(18.0, 336.0), Loc.t("← LỐI SANG R02"), HORIZONTAL_ALIGNMENT_LEFT, 180.0, 16, Color(0.42, 0.98, 0.88, pulse))
		draw_string(font, Vector2(1082.0, 336.0), "R01 →", HORIZONTAL_ALIGNMENT_RIGHT, 180.0, 16, Color(0.65, 0.88, 1.0, pulse * 0.85))

func _draw_security_lighting() -> void:
	var live := is_instance_valid(active_drone) and active_drone.state in [Drone.State.CHARGE, Drone.State.FIRE]
	var status := CLEAR_INK if won else ALARM_INK
	for door in [LEFT_DOOR_X, RIGHT_DOOR_X]:
		var inward := 1.0 if door == LEFT_DOOR_X else -1.0
		var panel := Vector2(door + inward * 33.0, DOOR_TOP_Y - 16.0)
		_draw_soft_light(panel, Vector2(157.0, 210.0), status, 0.16 if live else 0.32)
		_draw_soft_light(Vector2(door + inward * 71.0, FLOOR_Y + 8.0), Vector2(202.0, 30.0), status, 0.34)
		if _relay < 1.0:
			var cursor := Vector2(door + inward * lerpf(184.0, 23.0, ease(_relay, 0.46)), FLOOR_Y + 5.0)
			var power := sin(PI * _relay)
			_draw_soft_light(cursor, Vector2(78.0, 32.0), CLEAR_INK, power * 0.76)
			VFX_ART.draw_energy_beam(self, cursor, cursor + Vector2(inward * 42.0, 0.0), 8.0, CLEAR_INK, power * 0.85)
	for drone in drones:
		if not drone.visible or drone.health <= 0:
			continue
		var origin := Vector2(drone.position.x, FLOOR_Y + 4.0)
		var power := smoothstep(0.0, 1.0, drone.time / drone.duration) if drone.state == Drone.State.CHARGE else 0.0
		if drone.state == Drone.State.FIRE:
			power = 1.0
		_draw_soft_light(origin, Vector2(139.0, 37.0), drone.accent, 0.15 + power * 0.39)
		if power > 0.0:
			VFX_ART.draw_optical_flare(self, origin, Vector2(68.0, 16.0), 0.0, drone.accent.lightened(0.3), power * 0.65)


func _draw_soft_light(center: Vector2, extent: Vector2, tint: Color, power: float) -> void:
	draw_texture_rect(_glow, Rect2(center - extent * 0.5, extent), false, Color(tint, power))


func _draw_blast_door(center_x: float) -> void:
	var half_w := DOOR_W * 0.5
	# Vách thép cố định phía trên khung cửa (y = 0 .. DOOR_TOP_Y)
	var upper_rect := Rect2(center_x - half_w - 4.0, 0.0, DOOR_W + 8.0, DOOR_TOP_Y)
	SURFACE_ART.plate(self, upper_rect, Color(0.06, 0.09, 0.15, 0.98))

	# Cánh cửa sập từ DOOR_TOP_Y xuống FLOOR_Y theo _door_progress
	var cur_h := DOOR_H * clampf(_door_progress, 0.0, 1.0)
	if cur_h > 2.0:
		var door_rect := Rect2(center_x - half_w, DOOR_TOP_Y, DOOR_W, cur_h)
		SURFACE_ART.plate(self, door_rect, Color(0.16, 0.22, 0.32, 1.0))

		# Các tấm giáp ngang trên thân cửa sập
		var seg_count := 3
		for s in range(seg_count):
			var sy0 := DOOR_TOP_Y + (cur_h / float(seg_count)) * float(s) + 4.0
			var sh := (cur_h / float(seg_count)) - 8.0
			if sh > 6.0:
				SURFACE_ART.plate(self, Rect2(center_x - half_w + 4.0, sy0, DOOR_W - 8.0, sh), Color(0.11, 0.16, 0.24, 0.95))

		# Dải sọc vàng-đen cảnh báo ở mũi cửa sập phía dưới
		var stripe_h := minf(24.0, cur_h)
		var stripe_y := DOOR_TOP_Y + cur_h - stripe_h
		var stripe_rect := Rect2(center_x - half_w + 2.0, stripe_y, DOOR_W - 4.0, stripe_h)
		draw_rect(stripe_rect, Color(0.10, 0.12, 0.16, 0.98), true)
		var sx := center_x - half_w + 4.0
		while sx < center_x + half_w - 4.0:
			draw_line(Vector2(sx, stripe_y + 2.0), Vector2(minf(sx + 6.0, center_x + half_w - 2.0), stripe_y + stripe_h - 2.0), Color(0.96, 0.78, 0.18, 0.95), 2.2)
			sx += 9.0

	# Đèn báo khóa báo động trên hộp khung cửa
	var led_col := Color(0.28, 0.98, 0.68, 0.95) if won else Color(1.0, 0.24, 0.28, 0.75 + 0.25 * sin(_clock * 8.0))
	draw_circle(Vector2(center_x, DOOR_TOP_Y - 14.0), 5.0, led_col)
	draw_circle(Vector2(center_x, DOOR_TOP_Y - 14.0), 2.2, Color.WHITE)

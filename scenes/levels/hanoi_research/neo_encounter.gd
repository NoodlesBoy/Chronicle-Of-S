extends Node

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

const DIALOGUE_BOX_SCRIPT := preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const TEX_NEO_PORTRAIT: Texture2D = preload("res://assets/characters/boss_neo/boss_neo.png")
const TEX_SAM_PORTRAIT: Texture2D = preload("res://assets/characters/sam/idle/Sam_sprite_transparent.png")

const ARENA_VFX := preload("res://scenes/vfx/neo/neo_arena_vfx.gd")

const GATE_POS := Vector2(-565.0, -1110.0)
const GATE_OPEN_OFFSET_Y := -225.0

@export var neo_boss_path: NodePath
@export var gate_boss_id := "r05_neo_spared"
@export_range(0.0, 1.5, 0.05) var arena_vfx_gain := 1.0

var _stage := 0 # 0=Intro, 2=Fighting, 3=OutroDialogue, 4=Done
var _neo: NeoHornetBoss
var _blast_gate: _R05BlastGate
var _arena_vfx: Node2D

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	call_deferred("_init_encounter")

func _init_encounter() -> void:
	_neo = get_node_or_null(neo_boss_path) as NeoHornetBoss
	if not is_instance_valid(_neo):
		_neo = NeoHornetBoss.new()
		_neo.name = "NeoHornetBoss"
		_neo.position = Vector2(800.0, -1000.0)
		get_parent().add_child(_neo)
		neo_boss_path = get_path_to(_neo)

	_ensure_blast_gate()

	var gm := get_node_or_null("/root/GameManager")
	var already_cleared := false
	if gm != null:
		var defeated: Dictionary = gm.get("defeated_bosses")
		if (defeated != null and bool(defeated.get(gate_boss_id, false))) or bool(gm.get_meta("r05_neo_permanently_cleared", false)):
			already_cleared = true

	if already_cleared:
		_stage = 4
		_set_exit_door_locked(false)
		if is_instance_valid(_blast_gate):
			_blast_gate.set_open_immediate(true)
		_show_city_exit(false)
		_set_neo_active(false)
		if is_instance_valid(_neo):
			_neo.visible = false
		return

	_set_exit_door_locked(true)
	if is_instance_valid(_blast_gate):
		_blast_gate.set_open_immediate(true) # Open initially, slams shut after intro dialogue!
	_set_neo_active(false)
	if is_instance_valid(_neo):
		_neo.position = Vector2(800.0, -1000.0)
		_neo.facing = 1.0
		_neo.maximum_health = 60
		_neo.health = 60
		_neo.visible = true

	_stage = 0
	_attach_arena_vfx()
	_play_intro_sequence()


func _attach_arena_vfx() -> void:
	if arena_vfx_gain <= 0.0 or is_instance_valid(_arena_vfx):
		return
	var arena := get_parent()
	var floor := arena.get_node_or_null("R05_Floor") as Node2D
	var ceiling := arena.get_node_or_null("R05_Ceiling") as Node2D
	var sam := get_tree().get_first_node_in_group("player") as CharacterBody2D
	_arena_vfx = ARENA_VFX.new()
	_arena_vfx.name = "NeoArenaVFX"
	arena.add_child(_arena_vfx)
	_arena_vfx.bind(_neo, floor, ceiling, sam, arena_vfx_gain)

func _ensure_blast_gate() -> void:
	if is_instance_valid(_blast_gate):
		return
	_blast_gate = get_parent().get_node_or_null("R05_BlastGate") as _R05BlastGate
	if not is_instance_valid(_blast_gate):
		_blast_gate = _R05BlastGate.new()
		_blast_gate.name = "R05_BlastGate"
		_blast_gate.position = GATE_POS
		get_parent().add_child(_blast_gate)

func _play_intro_sequence() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("set_cinematic_focus") and is_instance_valid(_neo):
		cam.call("set_cinematic_focus", _neo.global_position + Vector2(0.0, -64.0), 1.38)

	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(_show_intro_dialogue)

func _show_intro_dialogue() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node
	var box := DIALOGUE_BOX_SCRIPT.new()
	get_tree().root.add_child(box)
	box.open_dialogue(
		"Neo",
		PackedStringArray([
			"Người là ai? Tại sao có thể vào được R&D Center! Muốn trộm cắp gì phải không ?",
			"Đừng hòng thoát khỏi đây"
		]),
		TEX_NEO_PORTRAIT,
		player
	)
	box.closed.connect(_on_intro_dialogue_closed, CONNECT_ONE_SHOT)

func _on_intro_dialogue_closed() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("set_cinematic_focus") and is_instance_valid(_blast_gate):
		cam.call("set_cinematic_focus", _blast_gate.global_position + Vector2(60.0, 0.0), 1.25)

	var tw := create_tween()
	tw.tween_interval(0.65)
	tw.tween_callback(func():
		if is_instance_valid(_blast_gate):
			_blast_gate.slam_shut()
			if is_instance_valid(_arena_vfx):
				_arena_vfx.lock_at(_blast_gate.global_position)
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "elevator_thud", 0.04)
		if is_instance_valid(cam) and cam.has_method("trigger_impulse"):
			cam.call("trigger_impulse", 11.0, 0.28)
	)
	tw.tween_interval(0.75)
	tw.tween_callback(_start_boss_fight)

func _start_boss_fight() -> void:
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("clear_cinematic_focus"):
		cam.call("clear_cinematic_focus")

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(true)

	_stage = 2
	_set_neo_active(true)
	if is_instance_valid(_arena_vfx):
		_arena_vfx.begin_duel()

func _process(_dt: float) -> void:
	if Engine.is_editor_hint() or _stage != 2:
		return
	if not is_instance_valid(_neo):
		return
	if _neo.health <= 0:
		_trigger_defeat_dialogue()

func _trigger_defeat_dialogue() -> void:
	if _stage >= 3:
		return
	_stage = 3
	_set_neo_active(false)
	if is_instance_valid(_neo):
		_neo.clear_active_hazards()
		if is_instance_valid(_arena_vfx):
			_arena_vfx.spare_at(_neo.global_position)

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	# Give the real final hit one clear visual beat before the dialogue occupies the arena.
	if is_instance_valid(_arena_vfx) and _arena_vfx.is_processing():
		await get_tree().create_timer(0.24, false).timeout
		if not is_inside_tree():
			return
	_run_outro_step(0)

func _run_outro_step(step: int) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node
	var box := DIALOGUE_BOX_SCRIPT.new()
	get_tree().root.add_child(box)

	match step:
		0:
			box.open_dialogue(
				"Neo",
				PackedStringArray(["Người cũng khá mạnh đó, tên ngươi là gì?"]),
				TEX_NEO_PORTRAIT,
				player
			)
			box.closed.connect(func(): _run_outro_step(1), CONNECT_ONE_SHOT)
		1:
			box.open_dialogue(
				"Sam",
				PackedStringArray(["Ta là Sam. Kiên Cún Con bảo muốn gặp ta ở ngoài cửa, đừng cản đường nữa"]),
				TEX_SAM_PORTRAIT,
				player
			)
			box.closed.connect(func(): _run_outro_step(2), CONNECT_ONE_SHOT)
		2:
			box.open_dialogue(
				"Neo",
				PackedStringArray(["Hoá ra là người quen của Kiên Cún Con, anhh em 1 nhà cả. Xin lỗi, ta không cản đường ngươi nữa, cửa ra ở ngay cuối căn phòng này"]),
				TEX_NEO_PORTRAIT,
				player
			)
			box.closed.connect(_on_outro_finished, CONNECT_ONE_SHOT)

func _on_outro_finished() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO

	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("set_cinematic_focus") and is_instance_valid(_blast_gate):
		cam.call("set_cinematic_focus", _blast_gate.global_position + Vector2(60.0, 0.0), 1.25)

	var tw := create_tween()
	tw.tween_interval(0.65)
	tw.tween_callback(func():
		if is_instance_valid(_blast_gate):
			_blast_gate.open_up()
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "gate_open", 0.03)
	)
	tw.tween_interval(0.95)
	tw.tween_callback(_finish_gate_open_sequence)

func _finish_gate_open_sequence() -> void:
	_stage = 4
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if is_instance_valid(cam) and cam.has_method("clear_cinematic_focus"):
		cam.call("clear_cinematic_focus")

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		player.set_physics_process(true)

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta("r05_neo_permanently_cleared", true)
		var defeated: Dictionary = gm.get("defeated_bosses")
		if defeated != null:
			defeated[gate_boss_id] = true
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "🚪 Cửa sập đã mở! Đi hết sang bên trái để ra City.")

	_set_exit_door_locked(false)
	_show_city_exit(true)
	var portal := _city_portal()
	if is_instance_valid(_arena_vfx) and is_instance_valid(_blast_gate) and is_instance_valid(portal):
		_arena_vfx.release_exit(_blast_gate.global_position, portal.global_position)

func _set_neo_active(active: bool) -> void:
	if not is_instance_valid(_neo):
		return
	_neo.ai_enabled = active
	_neo.set_physics_process(true)
	for c in _neo.find_children("*", "CollisionShape2D", true, false):
		c.set_deferred("disabled", not active)

func _set_exit_door_locked(locked: bool) -> void:
	var portal := _city_portal()
	if is_instance_valid(portal):
		portal.set_deferred("monitoring", not locked)

func _city_portal() -> Area2D:
	var room := get_parent().get_parent()
	if not is_instance_valid(room):
		return null
	return room.get_node_or_null("Portals/Portal_To_City") as Area2D

func _show_city_exit(animate: bool) -> void:
	var portal := _city_portal()
	if is_instance_valid(portal) and is_instance_valid(_blast_gate):
		_blast_gate.show_city_route(portal.global_position, animate)


class _R05BlastGate extends StaticBody2D:
	const APERTURE_BOTTOM := 110.0
	const APERTURE_HEIGHT := 220.0
	const EXIT_LIGHT := Color("#9cf5ff")
	const LOCK_LIGHT := Color("#efa894")
	const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")

	var _door_y: float = GATE_OPEN_OFFSET_Y
	var _col: CollisionShape2D
	var _opening_for_city := false
	var _city_direction := 0.0
	var _route_progress := 1.0
	var _latch_age := 1.0
	@onready var _soft := PARTICLES.soft_texture()

	func _ready() -> void:
		z_index = 4
		collision_layer = 1
		collision_mask = 0
		_col = CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(36.0, 220.0)
		_col.shape = rect
		add_child(_col)
		queue_redraw()

	func set_open_immediate(is_open: bool) -> void:
		_door_y = GATE_OPEN_OFFSET_Y if is_open else 0.0
		if is_instance_valid(_col):
			_col.set_deferred("disabled", is_open)
		queue_redraw()

	func slam_shut() -> void:
		if is_instance_valid(_col):
			_col.set_deferred("disabled", false)
		var tw := create_tween()
		tw.tween_method(func(v: float):
			_door_y = v
			queue_redraw()
		, _door_y, 0.0, 0.20).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_method(func(progress: float):
			_latch_age = progress
			queue_redraw()
		, 0.0, 1.0, 0.39)

	func open_up() -> void:
		_opening_for_city = true
		var tw := create_tween()
		tw.tween_method(func(v: float):
			_door_y = v
			queue_redraw()
		, _door_y, GATE_OPEN_OFFSET_Y, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			if is_instance_valid(_col):
				_col.set_deferred("disabled", true)
		)

	func show_city_route(portal_position: Vector2, animate: bool) -> void:
		_city_direction = signf(to_local(portal_position).x)
		_opening_for_city = true
		if animate:
			_set_route_progress(0.0)
			create_tween().tween_method(_set_route_progress, 0.0, 1.0, 1.15)
		else:
			_set_route_progress(1.0)

	func _set_route_progress(progress: float) -> void:
		_route_progress = progress
		queue_redraw()

	func _draw() -> void:
		if _opening_for_city:
			_draw_city_opening()
		elif _latch_age < 1.0:
			_draw_latch_impact()
		# Doorway frame rails
		SURFACE_ART.plate(self, Rect2(-22.0, -115.0, 6.0, 225.0), Color(0.10, 0.16, 0.24, 0.95))
		SURFACE_ART.plate(self, Rect2(16.0, -115.0, 6.0, 225.0), Color(0.10, 0.16, 0.24, 0.95))

		# Heavy cyber-steel blast gate panel sliding along _door_y
		var gate_rect := Rect2(-18.0, -110.0 + _door_y, 36.0, 220.0)
		SURFACE_ART.plate(self, gate_rect, Color(0.08, 0.13, 0.20, 0.98))

		# Hazard stripes & cyan lock core on the gate
		for sy in range(-85, 95, 36):
			var y := float(sy) + _door_y
			draw_line(Vector2(-14.0, y), Vector2(14.0, y + 14.0), Color(0.95, 0.65, 0.18, 0.75), 3.0)
		draw_circle(Vector2(0.0, _door_y), 8.0, Color(0.22, 0.92, 1.0, 0.88))


	func _draw_latch_impact() -> void:
		var fade := 1.0 - smoothstep(0.04, 1.0, _latch_age)
		var width := 103.0 + _latch_age * 202.0
		draw_texture_rect(_soft, Rect2(-width * 0.32, APERTURE_BOTTOM - 21.0, width, 37.0), false, Color(LOCK_LIGHT, fade * 0.72))
		for i in range(6):
			var lane := float(i - 2)
			var head := Vector2(lane * (8.0 + _latch_age * 28.0), APERTURE_BOTTOM - 4.0
				- sin(PI * _latch_age * 0.79) * (17.0 + i % 3 * 7.0))
			draw_polyline_colors(PackedVector2Array([head + Vector2(-lane * 5.0, 7.0), head]),
				PackedColorArray([Color(LOCK_LIGHT, 0.0), Color(LOCK_LIGHT.lightened(0.54), fade)]), 1.65, true)


	func _draw_city_opening() -> void:
		# The steel panel occludes everything above the moving lower edge.
		var height := clampf(-_door_y, 0.0, APERTURE_HEIGHT)
		if height < 1.0:
			return
		var top := APERTURE_BOTTOM - height
		var open_ratio := height / APERTURE_HEIGHT
		var ignition := 1.0 - smoothstep(0.0, 0.38, open_ratio)
		var threshold := Color(EXIT_LIGHT, 0.20 + ignition * 0.25)
		var inner := -_city_direction if not is_zero_approx(_city_direction) else 1.0
		var spread := 40.0 + 196.0 * open_ratio
		draw_polygon(PackedVector2Array([
			Vector2(-18.0, top), Vector2(18.0 * inner, top),
			Vector2(spread * inner, APERTURE_BOTTOM), Vector2(-18.0, APERTURE_BOTTOM)]),
			PackedColorArray([threshold, threshold, Color(EXIT_LIGHT, 0.0), threshold]))
		draw_line(Vector2(18.0 * inner, top + 1.0), Vector2(18.0 * inner, APERTURE_BOTTOM),
			Color(EXIT_LIGHT, 0.35 + 0.25 * open_ratio), 2.3, true)
		if is_zero_approx(_city_direction):
			return

		# A single pulse travels from inside the arena toward the accepted exit.
		for index in range(3):
			var x := (32.0 + float(index) * 39.0) * inner
			var tip := Vector2(x, APERTURE_BOTTOM - 11.0)
			var back := tip + Vector2(inner * 11.0, 0.0)
			var arrival := (2.0 - float(index)) * 0.19 + 0.11
			var pulse := maxf(0.0, 1.0 - absf(_route_progress - arrival) * 7.0)
			var points := PackedVector2Array([back + Vector2.UP * 5.0, tip, back + Vector2.DOWN * 5.0])
			draw_polyline(points, Color(EXIT_LIGHT, 0.19 + 0.41 * pulse), 7.0, true)
			draw_polyline(points, Color(EXIT_LIGHT.lightened(0.65), 0.48 + pulse * 0.52), 2.05, true)

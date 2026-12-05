@tool
extends Node2D
class_name NpcPirate

## NPC Cướp Biển:
## - R06: Sau khi dọn 3 đợt quái trên boong, Sam nhảy lên đầu boong tàu gần Rương khóa xích ->
##        Cướp Biển nhảy xuống chắn, nói thoại rồi ôm Rương chạy mất vào khoang dưới (Room 7).
## - R07: Đứng cạnh rương trong khoang tàu, đưa chìa rỉ cho Sam mở rương (Mảnh S3 + Gươm S-Beam).

enum PirateMode { R06_MAST_REVEAL, R07_DECK_KEYGIVER }

const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const ART = preload("res://scenes/levels/danang_coastal/mechanics/danang_realistic_art.gd")

@export var mode: PirateMode = PirateMode.R06_MAST_REVEAL
@export var linked_gate_path: NodePath
@export var target_chest_path: NodePath
@export var reveal_immediately: bool = false
@export var auto_trigger_dialogue: bool = true
@export var intercept_radius: float = 115.0

var _revealed := false
var _armed_intercept := false
var _interacted := false
var _fleeing := false
var _fled := false
var _player_near: Node2D = null
var _mast_offset_y := -136.0
var _facing := -1.0
var _carrying_chest: Node2D = null
var _sprite: Sprite2D = null
var _talking := false
var _talk_time := 0.0
var _talk_turn_timer := 0.0
var _talk_turn_phase := 0.0
var _talk_flipped_midturn := false
var _base_facing_before_talk := -1.0
var _idle_time := 0.0

static var _cached_pirate_tex: Texture2D = null

@onready var interact_area: Area2D = $InteractArea
@onready var prompt_label: Label = $PromptLabel

static func get_pirate_texture() -> Texture2D:
	if _cached_pirate_tex != null:
		return _cached_pirate_tex
	# Ưu tiên load ảnh thuyền trưởng hải tặc chuẩn mẫu từ người chơi
	const CAPTAIN_PATH := "res://assets/characters/pirate/pirate_captain.png"
	if ResourceLoader.exists(CAPTAIN_PATH):
		var t := load(CAPTAIN_PATH) as Texture2D
		if t != null:
			_cached_pirate_tex = t
			return _cached_pirate_tex
	var abs_p := ProjectSettings.globalize_path(CAPTAIN_PATH)
	if FileAccess.file_exists(abs_p):
		var img_cap := Image.load_from_file(abs_p)
		if img_cap != null and not img_cap.is_empty():
			_cached_pirate_tex = ImageTexture.create_from_image(img_cap)
			return _cached_pirate_tex

	var img := Image.create(48, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var px := func(x: int, y: int, c: Color) -> void:
		if x >= 0 and x < 48 and y >= 0 and y < 64:
			img.set_pixel(x, y, c)
	var rect := func(x0: int, y0: int, w: int, h: int, c: Color) -> void:
		for yy in range(y0, y0 + h):
			for xx in range(x0, x0 + w):
				px.call(xx, yy, c)

	var col_outline := Color(0.07, 0.06, 0.09)
	var col_hat := Color(0.14, 0.12, 0.18)
	var col_hat_hi := Color(0.26, 0.22, 0.30)
	var col_gold := Color(0.92, 0.72, 0.22)
	var col_bandana := Color(0.82, 0.15, 0.18)
	var col_bandana_dk := Color(0.55, 0.08, 0.11)
	var col_skin := Color(0.84, 0.65, 0.50)
	var col_skin_sh := Color(0.68, 0.49, 0.36)
	var col_beard := Color(0.18, 0.14, 0.13)
	var col_coat := Color(0.13, 0.18, 0.27)
	var col_coat_hi := Color(0.22, 0.29, 0.41)
	var col_coat_dk := Color(0.08, 0.11, 0.18)
	var col_vest := Color(0.32, 0.14, 0.16)
	var col_boot := Color(0.15, 0.10, 0.08)
	var col_boot_hi := Color(0.28, 0.19, 0.14)
	var col_steel := Color(0.76, 0.84, 0.92)
	var col_steel_hi := Color(0.95, 0.98, 1.0)
	var col_skull := Color(0.90, 0.90, 0.84)

	# Feather plume & tricorn pirate hat (facing right)
	rect.call(14, 2, 5, 4, col_bandana)
	rect.call(12, 5, 4, 4, col_bandana_dk)
	rect.call(16, 4, 15, 3, col_hat)
	rect.call(13, 7, 21, 5, col_hat)
	rect.call(10, 10, 27, 4, col_hat_hi)
	rect.call(10, 13, 27, 2, col_gold)
	# Hat skull emblem
	rect.call(22, 7, 4, 4, col_skull)
	px.call(23, 9, col_outline)
	px.call(25, 9, col_outline)

	# Red bandana & flowing tails behind head
	rect.call(15, 14, 17, 3, col_bandana)
	rect.call(9, 16, 6, 3, col_bandana)
	rect.call(6, 18, 5, 3, col_bandana_dk)
	rect.call(4, 20, 4, 2, col_bandana_dk)

	# Head, scar, eye-patch & beard
	rect.call(17, 16, 13, 10, col_skin)
	rect.call(17, 17, 2, 8, col_skin_sh)
	# Diagonal eye-patch strap & patch
	for i in range(9):
		px.call(17 + i, 17 + i / 3, col_outline)
	rect.call(24, 18, 4, 4, col_outline)
	px.call(21, 19, col_outline) # left menacing eye
	px.call(22, 19, Color(0.95, 0.95, 0.95))
	# Mustache & beard
	rect.call(17, 23, 13, 5, col_beard)
	rect.call(19, 27, 9, 3, col_beard)
	px.call(23, 24, Color(0.75, 0.45, 0.42))

	# Coat collar, shoulders & billowing long captain coat
	rect.call(12, 26, 23, 4, col_coat_hi)
	rect.call(11, 27, 4, 3, col_gold) # brass pauldron trim L
	rect.call(32, 27, 4, 3, col_gold) # brass pauldron trim R
	rect.call(14, 29, 19, 15, col_coat)
	rect.call(19, 29, 9, 14, col_vest) # crimson waistcoat center
	# Gold coat buttons
	px.call(20, 31, col_gold)
	px.call(20, 35, col_gold)
	px.call(27, 31, col_gold)
	px.call(27, 35, col_gold)
	# Crimson sash & heavy gold belt buckle
	rect.call(14, 41, 19, 3, col_bandana)
	rect.call(14, 42, 19, 2, col_outline)
	rect.call(21, 41, 5, 4, col_gold)
	px.call(23, 42, col_outline)
	# Lower billowing coat tails
	rect.call(10, 44, 10, 11, col_coat_dk)
	rect.call(11, 44, 7, 10, col_coat)
	rect.call(26, 44, 9, 10, col_coat_dk)
	rect.call(18, 44, 8, 9, col_coat)

	# Left arm behind + Right arm holding raised curved cutlass
	rect.call(10, 30, 4, 10, col_coat_hi)
	rect.call(10, 39, 4, 3, col_skin)
	rect.call(33, 30, 5, 9, col_coat_hi)
	rect.call(36, 36, 4, 4, col_skin)
	# Cutlass guard & curved blade
	rect.call(37, 33, 3, 5, col_gold)
	for i in range(14):
		var bx := 38 + (i / 3)
		var by := 33 - i
		rect.call(bx, by, 2, 2, col_steel)
		px.call(bx + 1, by, col_steel_hi)

	# Legs & cuffed pirate boots
	rect.call(16, 48, 5, 8, col_coat_dk)
	rect.call(25, 48, 5, 8, col_coat_dk)
	rect.call(15, 53, 6, 9, col_boot)
	rect.call(15, 53, 6, 2, col_boot_hi)
	rect.call(15, 60, 8, 3, col_boot)
	rect.call(25, 53, 6, 9, col_boot)
	rect.call(25, 53, 6, 2, col_boot_hi)
	rect.call(25, 60, 8, 3, col_boot)

	_cached_pirate_tex = ImageTexture.create_from_image(img)
	return _cached_pirate_tex

func _ensure_sprite() -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		_sprite = get_node_or_null("PirateSprite") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "PirateSprite"
		add_child(_sprite)
	var tex := get_pirate_texture()
	_sprite.texture = tex
	var oy := _mast_offset_y if not Engine.is_editor_hint() else 0.0
	var base_scale := Vector2.ONE
	var base_pos := Vector2.ZERO
	if tex != null and tex.get_height() > 200:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var target_h := 84.0
		var s := target_h / float(tex.get_height())
		base_scale = Vector2(s, s)
		_sprite.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
		base_pos = Vector2(0.0, oy)
	else:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		base_scale = Vector2(1.25, 1.25)
		_sprite.offset = Vector2.ZERO
		base_pos = Vector2(0.0, oy - 40.0)

	if _talking and not Engine.is_editor_hint():
		# Chuyển động sinh động khi đối thoại: quay qua quay lại mượt mà + nhún người & nghiêng nhẹ
		var turn_sx := 1.0
		if _talk_turn_phase > 0.0:
			turn_sx = maxf(0.16, absf(cos(_talk_turn_phase * PI)))
		var bounce := absf(sin(_talk_time * 7.2))
		var bob_y := -bounce * 4.5
		var stretch_y := 1.0 + bounce * 0.04
		var sway_x := sin(_talk_time * 3.6) * 2.2
		_sprite.scale = Vector2(base_scale.x * turn_sx, base_scale.y * stretch_y)
		_sprite.position = base_pos + Vector2(sway_x, bob_y)
		_sprite.rotation = sin(_talk_time * 5.0) * 0.06
	elif _revealed and not _fleeing and not Engine.is_editor_hint():
		var breathe := 1.0 + sin(_idle_time * 2.6) * 0.015
		_sprite.scale = Vector2(base_scale.x, base_scale.y * breathe)
		_sprite.position = base_pos
		_sprite.rotation = 0.0
	else:
		_sprite.scale = base_scale
		_sprite.position = base_pos
		_sprite.rotation = 0.0
	_sprite.flip_h = (_facing < 0.0)

func _start_talking_anim() -> void:
	_talking = true
	_talk_time = 0.0
	_talk_turn_timer = 0.55
	_talk_turn_phase = 0.0
	_talk_flipped_midturn = false
	_base_facing_before_talk = _facing
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_sprite()

func _stop_talking_anim() -> void:
	_talking = false
	_talk_turn_phase = 0.0
	_talk_flipped_midturn = false
	_facing = _base_facing_before_talk
	process_mode = Node.PROCESS_MODE_INHERIT
	_ensure_sprite()
	queue_redraw()

func _ready() -> void:
	_ensure_sprite()
	if Engine.is_editor_hint():
		queue_redraw()
		return
	if prompt_label:
		prompt_label.visible = false
	var gm := get_node_or_null("/root/GameManager")
	if mode == PirateMode.R06_MAST_REVEAL and gm and bool(gm.get_meta("r06_pirate_fled_to_r07", false)):
		_revealed = true
		_fled = true
		visible = false
		if not linked_gate_path.is_empty():
			var gate := get_node_or_null(linked_gate_path)
			if is_instance_valid(gate):
				gate.queue_free()
		if not target_chest_path.is_empty():
			var chest := get_node_or_null(target_chest_path) as Node2D
			if is_instance_valid(chest):
				chest.visible = false
		return
	if mode == PirateMode.R07_DECK_KEYGIVER and gm and bool(gm.get_meta("r07_pirate_key_given", false)):
		_interacted = true
	if mode == PirateMode.R07_DECK_KEYGIVER or reveal_immediately:
		_revealed = true
		_mast_offset_y = 0.0
		visible = true
	else:
		visible = false
	_ensure_sprite()
	if interact_area:
		interact_area.body_entered.connect(_on_body_entered)
		interact_area.body_exited.connect(_on_body_exited)

func arm_chest_intercept() -> void:
	if mode != PirateMode.R06_MAST_REVEAL or _revealed:
		return
	_armed_intercept = true

func trigger_mast_reveal() -> void:
	if _revealed:
		return
	_armed_intercept = false
	_revealed = true
	visible = true
	_facing = -1.0
	_mast_offset_y = -136.0

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("r06_pirate_intercepted", true)
		gm.notice.emit("🏴‍☠️ CƯỚP BIỂN: \"Ê, các ngươi là ai?, Sao dám đến nơi này hả, Muốn lấy Rương này của ta ư? đừng hòng\"")

	var tw := create_tween()
	tw.tween_property(self, "_mast_offset_y", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_open_pirate_intercept_dialogue)
	queue_redraw()

func _open_pirate_intercept_dialogue() -> void:
	if _fleeing or _fled:
		return
	var players := get_tree().get_nodes_in_group("player")
	var sam: Node = players[0] if players.size() > 0 else null
	var lines := PackedStringArray([
		"Ê, các ngươi là ai?",
		"Sao dám đến nơi này hả?",
		"Muốn lấy Rương này của ta ư? đừng hòng!"
	])
	_start_talking_anim()
	var box = DIALOGUE_BOX_SCRIPT.new()
	get_tree().root.add_child(box)
	box.open_dialogue("CƯỚP BIỂN", lines, get_pirate_texture(), sam)
	box.closed.connect(func():
		_stop_talking_anim()
		_flee_with_chest_into_hold()
	)

func _flee_with_chest_into_hold() -> void:
	if _fleeing or _fled:
		return
	_fleeing = true
	_facing = 1.0
	if prompt_label:
		prompt_label.visible = false

	# Mở cửa chắn khoang R06 -> R07 để Cướp Biển ôm rương chạy vào khoang dưới (Room 7)
	if not linked_gate_path.is_empty():
		var gate := get_node_or_null(linked_gate_path)
		if is_instance_valid(gate):
			if gate.has_method("open_passage"):
				gate.call("open_passage")
			else:
				gate.queue_free()

	if not target_chest_path.is_empty():
		var chest := get_node_or_null(target_chest_path) as Node2D
		if is_instance_valid(chest):
			_carrying_chest = chest
			if "is_collected" in chest:
				chest.set("is_collected", true)

	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("r06_pirate_fled_to_r07", true)
		gm.notice.emit("🏃 Tên Cướp Biển đã ôm Rương khóa xích chạy vào khoang dưới (Room 7)! Sam & Neo đuổi theo nào!")

	var target_x := global_position.x + 172.0
	var tw := create_tween()
	tw.tween_property(self, "global_position:x", target_x, 0.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "global_position:y", global_position.y + 36.0, 0.72)
	tw.tween_callback(func():
		_fleeing = false
		_fled = true
		visible = false
		if is_instance_valid(_carrying_chest):
			_carrying_chest.visible = false
	)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _talking:
		_talk_time += delta
		if _talk_turn_phase > 0.0:
			_talk_turn_phase += delta / 0.24
			if not _talk_flipped_midturn and _talk_turn_phase >= 0.5:
				_facing = -_facing
				_talk_flipped_midturn = true
			if _talk_turn_phase >= 1.0:
				_talk_turn_phase = 0.0
				_talk_flipped_midturn = false
		else:
			_talk_turn_timer -= delta
			if _talk_turn_timer <= 0.0:
				_talk_turn_phase = 0.001
				_talk_flipped_midturn = false
				_talk_turn_timer = 1.05
		if _revealed and visible:
			_ensure_sprite()
			queue_redraw()
		if get_tree().paused:
			return
	elif get_tree().paused:
		return
	_idle_time += delta
	if _armed_intercept and not _revealed and mode == PirateMode.R06_MAST_REVEAL:
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0 and is_instance_valid(players[0]):
			var sam := players[0] as Node2D
			var anchor := global_position
			if not target_chest_path.is_empty():
				var chest := get_node_or_null(target_chest_path) as Node2D
				if is_instance_valid(chest):
					anchor = chest.global_position
			if sam.global_position.distance_to(anchor) <= intercept_radius:
				trigger_mast_reveal()
				return
	if _fleeing and is_instance_valid(_carrying_chest):
		_carrying_chest.global_position = global_position + Vector2(18.0 * _facing, -14.0)
	elif not _talking and mode == PirateMode.R07_DECK_KEYGIVER and is_instance_valid(_player_near):
		_facing = 1.0 if (_player_near.global_position.x > global_position.x) else -1.0
	if _revealed and visible:
		_ensure_sprite()
		queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if not visible or not _revealed or not body.is_in_group("player"):
		return
	_player_near = body
	if prompt_label:
		prompt_label.visible = true
		if mode == PirateMode.R07_DECK_KEYGIVER and not _interacted:
			prompt_label.text = Loc.t("[E] Nói chuyện với Cướp Biển (Nhận chìa rỉ mở Rương S3)")
			if auto_trigger_dialogue:
				call_deferred("_open_r07_surrender_dialogue")
		elif mode == PirateMode.R07_DECK_KEYGIVER:
			prompt_label.text = Loc.t("Cướp Biển: \"Chìa trao rồi — chém mở Rương Bí Mật đi!\"")
		else:
			prompt_label.text = Loc.t("Cướp Biển: \"Muốn lấy Rương này của ta ư? Đừng hòng!\"")

func _on_body_exited(body: Node2D) -> void:
	if body == _player_near:
		_player_near = null
		if prompt_label:
			prompt_label.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not visible or not is_instance_valid(_player_near):
		return
	if event.is_action_pressed("interact") and mode == PirateMode.R07_DECK_KEYGIVER and not _interacted:
		_open_r07_surrender_dialogue()

func _open_r07_surrender_dialogue() -> void:
	if _interacted:
		return
	_interacted = true
	var players := get_tree().get_nodes_in_group("player")
	var sam: Node = players[0] if players.size() > 0 else _player_near
	var lines := PackedStringArray([
		"Cướp Biển: \"Hừm, ta biết mình ta thì cũng không thể ngăn nổi các ngươi\nCầm lấy chìa khóa này và mở rương kia đi… lâu rồi nó cũng chưa có ai để cùng trở về.\""
	])
	_start_talking_anim()
	var box = DIALOGUE_BOX_SCRIPT.new()
	get_tree().root.add_child(box)
	box.open_dialogue("CƯỚP BIỂN", lines, get_pirate_texture(), sam)
	box.closed.connect(func():
		_stop_talking_anim()
		_give_key_to_sam()
	)

func _give_key_to_sam() -> void:
	_interacted = true
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.set_meta("r07_pirate_key_given", true)
		gm.notice.emit("🗝️ CƯỚP BIỂN trao CHÌA KHÓA RỈ! Rương Bí Mật đã mở khóa — đánh/chạm để nhận Mảnh S3 + Gươm S-Beam!")
	if prompt_label:
		prompt_label.text = Loc.t("Cướp Biển: \"Mở Rương ngay trước mặt đi!\"")
	_spawn_rusty_key_toss_vfx()

func _spawn_rusty_key_toss_vfx() -> void:
	var key_node := Sprite2D.new()
	key_node.texture = ART.get_rusty_key_texture()
	key_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	key_node.scale = Vector2(1.25, 1.25)
	key_node.global_position = global_position + Vector2(-18.0, -34.0)
	key_node.z_index = 45
	if get_parent():
		get_parent().add_child(key_node)
	var players := get_tree().get_nodes_in_group("player")
	var dst := global_position + Vector2(-56.0, -24.0)
	if players.size() > 0 and is_instance_valid(players[0]):
		dst = (players[0] as Node2D).global_position + Vector2(0.0, 12.0)
	var tw := key_node.create_tween()
	tw.tween_property(key_node, "global_position", dst, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(key_node, "rotation", TAU * 0.5, 0.55)
	tw.tween_property(key_node, "modulate:a", 0.0, 0.18)
	tw.tween_callback(key_node.queue_free)

func _draw() -> void:
	if not visible and not Engine.is_editor_hint():
		return
	_ensure_sprite()
	var oy := _mast_offset_y if not Engine.is_editor_hint() else 0.0
	draw_circle(Vector2(0, oy - 2), 11.0, Color(0, 0, 0, 0.25))
	draw_line(Vector2(-15, oy - 1), Vector2(15, oy - 1), Color(0, 0, 0, 0.35), 4.0)
	if mode == PirateMode.R07_DECK_KEYGIVER and not _interacted:
		var ktex: Texture2D = ART.get_rusty_key_texture()
		if ktex:
			draw_texture_rect(ktex, Rect2(Vector2(-34.0, oy - 48.0), Vector2(26, 16)), false)

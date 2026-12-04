@tool
extends Area2D

const DIALOGUE_BOX_SCRIPT := preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const PICKUP_SHOWCASE := preload("res://scenes/ui/hud/item_pickup_showcase.gd")
const KCC_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const CHIP_TEX_PATH := "res://assets/items/galaxy_s1_memory_chip.png"
const PICKUP_META := "hanoi_r02_memory_chip_collected"
const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const SETTLE_LIFE := 0.66

@export var pickup_meta_key: String = PICKUP_META
@export var item_texture_path: String = CHIP_TEX_PATH
@export var evolved_texture_path: String = ""
@export var showcase_type_id: String = ""
@export var dialogue_title: String = "Kí ức Galaxy S1"
@export var dialogue_lines: PackedStringArray = PackedStringArray(["Mến nhớ điền chỗ này"])
@export var golden_aura: bool = false
@export var use_showcase_and_kcc: bool = false
@export var kcc_followup_lines: PackedStringArray = PackedStringArray()

var _sprite: Sprite2D
var _collected: bool = false
var _time: float = 0.0
var _redraw_accum: float = 0.0
var _base_y: float = 0.0
var _archive_glow: Texture2D
var _reflection_point := Vector2.ZERO
var _reflection_deck_width := 0.0
var _reflection_strength := 0.0
var _settle_age := -1.0
var _pickup_height := 0.0
var _observer: Node2D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	_base_y = position.y

	if not Engine.is_editor_hint():
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and bool(gm.get_meta(pickup_meta_key, false)):
			queue_free()
			return

		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 28.0
		col.shape = shape
		add_child(col)
		_setup_archive_reflection()

	_sprite = get_node_or_null("PreviewSprite") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "PreviewSprite"
		add_child(_sprite)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex_path := item_texture_path if not item_texture_path.is_empty() else CHIP_TEX_PATH
	if ResourceLoader.exists(tex_path):
		_sprite.texture = load(tex_path) as Texture2D
	_sprite.scale = Vector2(0.72, 0.72)

	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
	queue_redraw()

func _process(dt: float) -> void:
	if Engine.is_editor_hint() or (_archive_glow != null and get_tree().paused):
		return
	if _collected:
		if _archive_glow != null:
			if _settle_age >= 0.0:
				_settle_age += dt
				if _settle_age >= SETTLE_LIFE:
					queue_free()
				queue_redraw()
		else:
			set_process(false)
		return
	_time += dt
	if _archive_glow != null:
		_update_archive_reflection(dt)
	if is_instance_valid(_sprite):
		_sprite.position.y = sin(_time * 3.2) * 5.0
	_redraw_accum += dt
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()

func _setup_archive_reflection() -> void:
	var hall := get_parent()
	var room := hall.get_parent()
	if name != &"Secret_MemoryChip" or pickup_meta_key != PICKUP_META or room == null:
		return
	if not ("room_id" in room and room.room_id == "Hanoi_R02_Secret"):
		return
	var bay := hall.get_node_or_null("Secret_HighPlatform_Chest") as Node2D
	if is_instance_valid(bay):
		var deck_size: Vector2 = bay.get("size")
		var platform_top := bay.to_global(Vector2.UP * deck_size.y * 0.5)
		_reflection_point = Vector2(0.0, to_local(platform_top).y - 7.0)
		_reflection_deck_width = deck_size.x
		_archive_glow = PARTICLES.soft_texture()


func _update_archive_reflection(delta: float) -> void:
	if not is_instance_valid(_observer):
		_observer = get_tree().get_first_node_in_group("player") as Node2D
	var target := 0.0
	if is_instance_valid(_observer) and not _observer.get("is_dead"):
		var feet := _observer.global_position + Vector2.DOWN * 55.0
		target = 1.0 - smoothstep(70.0, 330.0, feet.distance_to(global_position))
	_reflection_strength = move_toward(_reflection_strength, target, delta * 2.8)


func _draw_archive_reflection() -> void:
	if _collected:
		var age := maxf(_settle_age, 0.0)
		var landing := smoothstep(0.0, 0.24, age)
		var point := Vector2(_reflection_point.x, lerpf(_pickup_height, _reflection_point.y, landing))
		var intensity := 1.0 - smoothstep(0.25, SETTLE_LIFE, age)
		_draw_reflected_light(point, lerpf(34.0, 158.0, landing), intensity)
	elif _reflection_strength > 0.0:
		var intensity := _reflection_strength * (0.85 + 0.15 * sin(_time * 3.2))
		# The large authored phone covers the center while it hovers over the deck.
		for side in [-1.0, 1.0]:
			var edge := _reflection_point + Vector2(side * _reflection_deck_width * 0.437, 0.0)
			_draw_reflected_light(edge, _reflection_deck_width * 0.13, intensity)


func _draw_reflected_light(point: Vector2, width: float, intensity: float) -> void:
	var tint := Color("#dbaefb")
	var pool := Vector2(width, 28.0)
	draw_texture_rect(_archive_glow, Rect2(point - pool * 0.5, pool), false, Color(tint, intensity * 0.62))
	for i in range(3):
		var offset := float(i) * 3.0 - 3.0
		var glint := point + Vector2(sin(_time * 2.3 + float(i)) * 5.0, offset)
		var span := width * (0.39 - float(i) * 0.065)
		draw_polyline_colors(PackedVector2Array([glint - Vector2(span, 0), glint,
			glint + Vector2(span, 0)]), PackedColorArray([Color(tint, 0.0),
			Color("#f3dbff", intensity * 0.72), Color(tint, 0.0)]), 1.7, true)


func _draw() -> void:
	if _archive_glow != null:
		_draw_archive_reflection()
		return
	if _collected:
		return
	var cy := sin(_time * 3.2) * 5.0
	var center := Vector2(0.0, cy)
	if golden_aura:
		var pulse_g := 0.80 + 0.20 * sin(_time * 4.4)
		VFX_ART.draw_soft_light(self, center, Vector2(148.0, 148.0) * pulse_g, Color(1.0, 0.84, 0.24), 0.42)
		VFX_ART.draw_optical_flare(self, center, Vector2(124.0, 48.0) * pulse_g, 0.0, Color(1.0, 0.92, 0.48), 0.62)
		for w_idx in range(2):
			var phase := fmod(_time * 0.78 + float(w_idx) * 0.5, 1.0)
			var ring_r := lerpf(16.0, 56.0, phase)
			VFX_ART.draw_emp_ring(self, center, ring_r, _time * 1.1 + float(w_idx), Color(1.0, 0.88, 0.34), (1.0 - phase) * 0.58)
		for i in range(6):
			var ang := _time * 1.4 + float(i) * TAU / 6.0
			var rad := 26.0 + 7.0 * sin(_time * 2.6 + float(i) * 1.3)
			var sp := center + Vector2(cos(ang), sin(ang) * 0.82) * rad
			var p_col := Color(1.0, 0.94, 0.42) if i % 2 == 0 else Color(0.42, 0.96, 1.0)
			VFX_ART.draw_optical_flare(self, sp, Vector2(14.0, 9.0), ang, p_col, 0.82)
	else:
		var pulse := 0.72 + 0.28 * sin(_time * 4.0)
		VFX_ART.draw_soft_light(self, center, Vector2(104.0, 104.0) * pulse, Color(0.32, 0.90, 1.0), 0.38)
		VFX_ART.draw_optical_flare(self, center, Vector2(88.0, 32.0) * pulse, 0.0, Color(0.55, 0.96, 1.0), 0.58)
		VFX_ART.draw_emp_ring(self, center, 24.0 * pulse, _time * 1.4, Color(0.38, 0.95, 1.0), 0.55)

func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	set_deferred("monitoring", false)
	if _archive_glow != null:
		if is_instance_valid(_sprite):
			_pickup_height = _sprite.position.y
			_sprite.hide()
		if body.has_signal("respawned"):
			body.connect("respawned", queue_free, CONNECT_ONE_SHOT)
		queue_redraw()
	else:
		visible = false

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta(pickup_meta_key, true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "secret_relic_fanfare", 0.02)

	var receipt := preload("res://scenes/vfx/environment/pickup_receipt.gd").new()
	receipt.source_position = global_position
	body.add_child(receipt)
	var item_tex := _sprite.texture if is_instance_valid(_sprite) else null
	if use_showcase_and_kcc:
		var pickup_pos := global_position
		var resolved_type := showcase_type_id
		var resolved_evo_path := evolved_texture_path
		if resolved_type.is_empty():
			if dialogue_title.contains("S2"):
				resolved_type = "shard_s2"
			elif dialogue_title.contains("S3"):
				resolved_type = "shard_s3"
			else:
				resolved_type = "generic"
		if resolved_evo_path.is_empty():
			if resolved_type == "shard_s2":
				resolved_evo_path = "res://assets/items/s2_chip_pixel.png"
			elif resolved_type == "shard_s3":
				resolved_evo_path = "res://assets/items/s3_chip_pixel.png"
		var evo_tex: Texture2D = null
		if not resolved_evo_path.is_empty() and ResourceLoader.exists(resolved_evo_path):
			evo_tex = load(resolved_evo_path) as Texture2D
		PICKUP_SHOWCASE.show_pickup(
			get_tree(),
			resolved_type,
			dialogue_title,
			dialogue_lines,
			pickup_pos,
			Color(1.0, 0.86, 0.22, 1.0),
			item_tex,
			func():
				if kcc_followup_lines.is_empty():
					_pickup_display_finished()
					return
				var kcc_box := DIALOGUE_BOX_SCRIPT.new()
				get_tree().root.add_child(kcc_box)
				kcc_box.open_dialogue(
					"Kiên Cún Con",
					kcc_followup_lines,
					KCC_PORTRAIT,
					body
				)
				kcc_box.closed.connect(_pickup_display_finished, CONNECT_ONE_SHOT),
			null,
			"",
			evo_tex
		)
	else:
		var box := DIALOGUE_BOX_SCRIPT.new()
		get_tree().root.add_child(box)
		box.open_dialogue(
			dialogue_title,
			dialogue_lines,
			item_tex,
			body
		)
		box.closed.connect(_pickup_display_finished, CONNECT_ONE_SHOT)


func _pickup_display_finished() -> void:
	if _archive_glow == null:
		queue_free()
		return
	_settle_age = 0.0
	queue_redraw()

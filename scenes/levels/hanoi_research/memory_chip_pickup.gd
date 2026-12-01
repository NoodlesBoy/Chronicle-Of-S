@tool
extends Area2D

const DIALOGUE_BOX_SCRIPT := preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const PICKUP_SHOWCASE := preload("res://scenes/ui/hud/item_pickup_showcase.gd")
const KCC_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")
const CHIP_TEX_PATH := "res://assets/items/galaxy_s1_memory_chip.png"
const PICKUP_META := "hanoi_r02_memory_chip_collected"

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
	if _collected:
		set_process(false)
		return
	if Engine.is_editor_hint():
		return
	_time += dt
	if is_instance_valid(_sprite):
		_sprite.position.y = sin(_time * 3.2) * 5.0
	_redraw_accum += dt
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()

func _draw() -> void:
	if _collected:
		return
	var cy := sin(_time * 3.2) * 5.0
	var center := Vector2(0.0, cy)
	if golden_aura:
		var pulse_g := 0.78 + 0.22 * sin(_time * 4.6)
		var px_scale := 2.0
		draw_circle(center, 34.0 * px_scale * pulse_g, Color(1.0, 0.82, 0.16, 0.10))
		draw_circle(center, 24.0 * px_scale * pulse_g, Color(1.0, 0.88, 0.24, 0.18))
		draw_circle(center, 15.0 * px_scale * pulse_g, Color(1.0, 0.95, 0.48, 0.28))
		for w_idx in range(2):
			var phase := fmod(_time * 0.85 + float(w_idx) * 0.5, 1.0)
			var ring_r := lerpf(10.0, 32.0, phase) * px_scale
			var ring_a := (1.0 - phase) * 0.65
			draw_arc(center, ring_r, 0.0, TAU, 24, Color(1.0, 0.88, 0.25, ring_a), 1.8)
		for i in range(8):
			var ang := _time * 1.4 + float(i) * TAU / 8.0
			var rad := (13.0 + 4.5 * sin(_time * 2.6 + float(i) * 1.3)) * px_scale
			var sp := center + Vector2(cos(ang), sin(ang) * 0.85) * rad
			var p_sz := px_scale * (1.2 if i % 2 == 0 else 0.9)
			var p_col := Color(1.0, 0.94, 0.38, 0.92) if i % 2 == 0 else Color(0.32, 0.96, 1.0, 0.88)
			draw_rect(Rect2((sp - Vector2.ONE * p_sz * 0.5).snapped(Vector2.ONE * (px_scale * 0.5)), Vector2.ONE * p_sz), p_col, true)
	else:
		var pulse := 0.55 + 0.35 * sin(_time * 4.0)
		draw_circle(center, 22.0, Color(0.28, 0.88, 1.0, 0.16 * pulse))
		draw_arc(center, 24.0, 0.0, TAU, 28, Color(0.35, 0.95, 1.0, 0.55 * pulse), 1.8, true)

func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	set_deferred("monitoring", false)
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
					queue_free()
					return
				var kcc_box := DIALOGUE_BOX_SCRIPT.new()
				get_tree().root.add_child(kcc_box)
				kcc_box.open_dialogue(
					"Kiên Cún Con",
					kcc_followup_lines,
					KCC_PORTRAIT,
					body
				)
				kcc_box.closed.connect(queue_free, CONNECT_ONE_SHOT),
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
		box.closed.connect(queue_free, CONNECT_ONE_SHOT)

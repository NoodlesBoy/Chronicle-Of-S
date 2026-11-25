@tool
extends Area2D

const DIALOGUE_BOX_SCRIPT := preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const CHIP_TEX_PATH := "res://assets/items/galaxy_s1_memory_chip.png"
const PICKUP_META := "hanoi_r02_memory_chip_collected"

@export var pickup_meta_key: String = PICKUP_META
@export var dialogue_title: String = "Kí ức Galaxy S1"
@export var dialogue_lines: PackedStringArray = PackedStringArray(["Mến nhớ điền chỗ này"])

var _sprite: Sprite2D
var _collected: bool = false
var _time: float = 0.0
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
	if ResourceLoader.exists(CHIP_TEX_PATH):
		_sprite.texture = load(CHIP_TEX_PATH) as Texture2D
	_sprite.scale = Vector2(0.72, 0.72)

	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
	queue_redraw()

func _process(dt: float) -> void:
	if _collected or Engine.is_editor_hint():
		return
	_time += dt
	if is_instance_valid(_sprite):
		_sprite.position.y = sin(_time * 3.2) * 5.0
	queue_redraw()

func _draw() -> void:
	if _collected:
		return
	var pulse := 0.55 + 0.35 * sin(_time * 4.0)
	draw_circle(Vector2(0.0, sin(_time * 3.2) * 5.0), 22.0, Color(0.28, 0.88, 1.0, 0.16 * pulse))
	draw_arc(Vector2(0.0, sin(_time * 3.2) * 5.0), 24.0, 0.0, TAU, 28, Color(0.35, 0.95, 1.0, 0.55 * pulse), 1.8, true)

func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	monitoring = false
	visible = false

	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gm.set_meta(pickup_meta_key, true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "secret_relic_fanfare", 0.02)

	var receipt := preload("res://scenes/vfx/environment/pickup_receipt.gd").new()
	receipt.source_position = global_position
	body.add_child(receipt)
	var portrait := _sprite.texture if is_instance_valid(_sprite) else null
	var box := DIALOGUE_BOX_SCRIPT.new()
	get_tree().root.add_child(box)
	box.open_dialogue(
		dialogue_title,
		dialogue_lines,
		portrait,
		body
	)
	box.closed.connect(queue_free, CONNECT_ONE_SHOT)

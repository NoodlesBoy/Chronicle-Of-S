@tool
extends "res://scenes/world/hazard/hazard.gd"

@export var size := Vector2(240, 36):
	set(value):
		size = Vector2(maxf(value.x, 16.0), maxf(value.y, 8.0))
		if is_node_ready():
			_refresh_geometry()

@export var fill_color := Color(0.75, 0.16, 0.24, 0.85):
	set(value):
		fill_color = value
		if is_node_ready():
			_refresh_geometry()

const DEFAULT_HAZARD_TEX := preload("res://assets/environment/lab_tiles/hazard_spikes.png")

@export var hazard_texture: Texture2D = DEFAULT_HAZARD_TEX:
	set(value):
		hazard_texture = value
		if is_node_ready():
			_refresh_geometry()

func _ready() -> void:
	if hazard_texture == null:
		hazard_texture = DEFAULT_HAZARD_TEX
	_refresh_geometry()
	if not Engine.is_editor_hint():
		super._ready()

func _refresh_geometry() -> void:
	if not has_node("CollisionShape2D") or not has_node("Visual"):
		return
	var half := size * 0.5
	var shape := $CollisionShape2D.shape as RectangleShape2D
	if shape != null:
		shape.size = size
	$Visual.polygon = PackedVector2Array([
		-half,
		Vector2(half.x, -half.y),
		half,
		Vector2(-half.x, half.y)
	])
	if hazard_texture != null:
		var tw := float(hazard_texture.get_width())
		var th := float(hazard_texture.get_height())
		var tile_w := maxf(1.0, tw * (size.y / maxf(1.0, th)))
		var u_max := (size.x / tile_w) * tw
		$Visual.uv = PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(u_max, 0.0),
			Vector2(u_max, th),
			Vector2(0.0, th)
		])
		$Visual.texture = hazard_texture
		$Visual.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		$Visual.color = Color.WHITE
	else:
		$Visual.uv = PackedVector2Array()
		$Visual.texture = null
		$Visual.color = fill_color

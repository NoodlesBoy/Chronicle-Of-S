extends Node2D

const SHOT_FRAMES: Array[Texture2D] = [
	preload("res://assets/monsters/phantom_moth/shot/frame_000.png"),
	preload("res://assets/monsters/phantom_moth/shot/frame_001.png"),
	preload("res://assets/monsters/phantom_moth/shot/frame_002.png"),
	preload("res://assets/monsters/phantom_moth/shot/frame_003.png"),
]
const SPRITE_SCALE := 1.25
const HIT_RADIUS := 12.0

static var _shared_frames: SpriteFrames
static var _shared_shape: CircleShape2D

var direction := Vector2.DOWN
var damage := 1
var source_position := Vector2.ZERO
var _life := 3.0
var _query := PhysicsShapeQueryParameters2D.new()
var _sprite: AnimatedSprite2D


static func _get_shared_frames() -> SpriteFrames:
	if _shared_frames == null:
		_shared_frames = SpriteFrames.new()
		_shared_frames.add_animation(&"fly")
		_shared_frames.set_animation_loop(&"fly", true)
		_shared_frames.set_animation_speed(&"fly", 14.0)
		for tex in SHOT_FRAMES:
			_shared_frames.add_frame(&"fly", tex)
	return _shared_frames


static func _get_shared_shape() -> CircleShape2D:
	if _shared_shape == null:
		_shared_shape = CircleShape2D.new()
		_shared_shape.radius = HIT_RADIUS
	return _shared_shape


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rotation = direction.angle()
	_query.shape = _get_shared_shape()
	_query.collision_mask = 3

	_sprite = AnimatedSprite2D.new()
	_sprite.name = "ShotSprite"
	_sprite.sprite_frames = _get_shared_frames()
	_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_sprite.play(&"fly")


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	var next := global_position + direction * 210.0 * delta
	_query.transform = Transform2D(0.0, next)
	var hits := get_world_2d().direct_space_state.intersect_shape(_query, 4)
	if not hits.is_empty():
		for hit in hits:
			var body: Node = hit.collider
			if body.is_in_group(&"player") and body.has_method(&"take_damage"):
				body.take_damage(damage, source_position)
				break
		queue_free()
		return
	global_position = next

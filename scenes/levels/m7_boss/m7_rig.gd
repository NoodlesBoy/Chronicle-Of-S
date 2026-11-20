extends Node2D

const SPRITE := preload("res://scenes/levels/m7_boss/m7_sprite.png")
const COMMAND_SPRITE := preload("res://scenes/levels/m7_boss/m7_command.png")
const WING_SHADER := preload("res://scenes/levels/m7_boss/m7_wings.gdshader")
const SPRITE_SCALE := 0.254
const ECHO_SCALE := 0.20
const FEET := Vector2(724, 1040)
const FINGERTIP := Vector2(1171, 169) - FEET
const ECHO := Color("#a0c9ff")

var _collapse := 0.0
var _lift := 0.0
var _sprite := Sprite2D.new()
var _material := ShaderMaterial.new()
var _command_side := 1.0

func _ready() -> void:
	_material.shader = WING_SHADER
	_material.set_shader_parameter("command_pose", COMMAND_SPRITE)
	_sprite.texture = SPRITE
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.centered = false
	_sprite.offset = -FEET
	_sprite.material = _material
	add_child(_sprite)

func pose(clock: float, charge: float, release: float, lean: float, collapse: float, flash: float, phase_two: bool,
		motion: Vector2, opening: bool, command: float, facing_left: bool) -> void:
	_collapse = collapse
	_lift = motion.x + absf(lean) * 13.0
	var drift := sin(clock * 3.1)
	var bank := clampf(lean, -1.0, 1.0)
	_command_side = -1.0 if facing_left else 1.0
	_sprite.position = Vector2(bank * 5.0 + command * _command_side * 2.0,
		-4.0 - 3.0 * drift - _lift + collapse * 49.0)
	_sprite.rotation = bank * 0.12 + collapse * 0.39
	_sprite.scale = Vector2.ONE * SPRITE_SCALE
	_sprite.modulate.a = 1.0 - collapse
	_material.set_shader_parameter("spread", 0.025 * drift + motion.y * 0.21 - release * 0.18)
	_material.set_shader_parameter("command_mix", command)
	_material.set_shader_parameter("command_left", facing_left)
	_material.set_shader_parameter("energy", charge * 0.6 + release * 0.4 + (0.16 if phase_two else 0.0))
	_material.set_shader_parameter("hit_flash", flash)
	_material.set_shader_parameter("opening", 1.0 if opening else 0.0)
	queue_redraw()

func command_hand() -> Vector2:
	return _sprite.to_global(Vector2(FINGERTIP.x * _command_side, FINGERTIP.y))

func _draw() -> void:
	draw_set_transform(Vector2(0, -1), 0, Vector2(1.0, 0.18))
	var opacity := clampf(0.37 - _lift * 0.0022, 0.09, 0.42) * (1.0 - _collapse)
	for i in range(4):
		draw_circle(Vector2.ZERO, 73.0 - i * 9.0, Color("#070c13", opacity * (0.22 + i * 0.06)), true, -1, true)
	draw_set_transform(Vector2.ZERO)

func draw_echo(canvas: CanvasItem, base: Vector2, opacity: float, lean: float, size: float = 1.06) -> void:
	canvas.draw_set_transform(base, lean, Vector2.ONE * ECHO_SCALE * size)
	canvas.draw_texture(SPRITE, -FEET, Color(ECHO, opacity))
	canvas.draw_set_transform(Vector2.ZERO)

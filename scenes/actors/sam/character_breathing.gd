@tool
extends Node2D
class_name CharacterBreathing
## Modular Breathing Controller for 2D Sprite Characters in Godot 4.
## Can be reused for ANY character by swapping textures & adjusting pivot.

@export_group("Breathing Timing")
@export_range(1.5, 8.0, 0.1) var breath_cycle_seconds: float = 3.8
@export var paused: bool = false
@export var animate_in_editor: bool = true

@export_group("Breathing Intensity Multipliers")
@export_range(0.0, 3.0, 0.05) var breathing_intensity: float = 1.0
@export_range(0.0, 5.0, 0.1) var arm_sway_degrees: float = 1.9
@export_range(0.0, 10.0, 0.5) var arm_lift_px: float = 2.0

var _time: float = 0.0
var _initial_arm_pivot_pos: Vector2 = Vector2.ZERO

@onready var _body: Sprite2D = get_node_or_null("Body")
@onready var _arm_pivot: Node2D = get_node_or_null("RightArmPivot")
@onready var _arm_sword: Sprite2D = get_node_or_null("RightArmPivot/RightArmSword")


func _ready() -> void:
	if _arm_pivot:
		_initial_arm_pivot_pos = _arm_pivot.position
	_apply_breathing(0.0)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() and not animate_in_editor:
		return
	if paused or not is_visible_in_tree():
		return

	_time += delta
	_apply_breathing(_time)


func reset_cycle() -> void:
	_time = 0.0
	_apply_breathing(0.0)


func _breath_wave(angle_rad: float) -> float:
	var warped := angle_rad + 0.24 * sin(angle_rad)
	return 0.5 - 0.5 * cos(warped)


func _apply_breathing(t: float) -> void:
	var cycle := maxf(breath_cycle_seconds, 0.5)
	var u := (t / cycle) * TAU

	var chest_breath := _breath_wave(u) * breathing_intensity
	var belly_breath := _breath_wave(u + 0.28) * breathing_intensity
	var head_breath := _breath_wave(u - 0.32) * breathing_intensity
	var arm_sway := _breath_wave(u - 0.45) * breathing_intensity

	if _body and _body.material is ShaderMaterial:
		var mat := _body.material as ShaderMaterial
		mat.set_shader_parameter("chest_breath", chest_breath)
		mat.set_shader_parameter("belly_breath", belly_breath)
		mat.set_shader_parameter("head_breath", head_breath)

	if _arm_sword and _arm_sword.material is ShaderMaterial:
		var smat := _arm_sword.material as ShaderMaterial
		smat.set_shader_parameter("glow_phase", clampf(chest_breath, 0.0, 1.0))

	if _arm_pivot:
		var lift := arm_lift_px * chest_breath
		_arm_pivot.position = _initial_arm_pivot_pos + Vector2(0, -lift)
		_arm_pivot.rotation = deg_to_rad(arm_sway_degrees * arm_sway)

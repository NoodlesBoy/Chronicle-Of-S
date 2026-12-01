extends Node2D

const Brush := preload("res://scenes/vfx/brush_stroke.gd")
const CYAN := Color(0.65, 0.97, 1.0)

var calf: Node2D
var ankle: Node2D
var facing := 1.0
var gain := 0.0
var age := 0.0
var _actor: CharacterBody2D

func _ready() -> void:
	name = "DashThrusters"
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scenes/vfx/particles/thruster_palette.gdshader")
	paint.set_shader_parameter("rim_color", Vector3(0.21, 0.46, 0.54))
	paint.set_shader_parameter("body_color", Vector3(0.46, 0.87, 0.93))
	paint.set_shader_parameter("core_color", Vector3(0.95, 0.99, 1.0))
	material = paint
	_actor = get_parent() as CharacterBody2D
	var hip := "Visuals/SamRun/Skeleton2D/root/hips/thigh_B/shin_B"
	calf = _actor.get_node_or_null(hip)
	ankle = _actor.get_node_or_null(hip + "/foot_B")

func _draw() -> void:
	if gain <= 0.001:
		return
	var fallback := _actor.global_position + Vector2(-facing * 12.0, 39.0)
	var upper := fallback if calf == null else calf.to_global(Vector2(-31.0, 17.0))
	var lower := fallback + Vector2(-facing * 10.0, 10.0) if ankle == null else ankle.to_global(Vector2(-24.0, 5.0))
	Brush.thrust(self, to_local(upper), Vector2(facing, -0.07), 72.0, 10.0, CYAN, gain, age)
	Brush.thrust(self, to_local(lower), Vector2(facing, 0.07), 55.0, 7.0, CYAN, gain * 0.78, maxf(0.0, age - 0.012))

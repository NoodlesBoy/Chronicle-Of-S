extends Sprite2D

const WALK_SHADER = preload("res://scenes/levels/city/city_walk.gdshader")

@export_range(20.0, 240.0) var route_radius := 115.0
@export_range(15.0, 100.0) var walk_speed := 46.0

var _origin: Vector2
var _elapsed := 0.0
var _direction := 1.0
var _last_travel := 0.0
var _distance_walked := 0.0
var _walk_material: ShaderMaterial

func _ready() -> void:
	_origin = position
	_direction = -1.0 if flip_h else 1.0
	_walk_material = ShaderMaterial.new()
	_walk_material.shader = WALK_SHADER
	material = _walk_material

func _process(delta: float) -> void:
	_elapsed += delta
	var phase := _elapsed * walk_speed / route_radius
	var stride := cos(phase) * _direction
	var travel := sin(phase) * route_radius * _direction
	_distance_walked += absf(travel - _last_travel)
	_last_travel = travel
	var step := _distance_walked * TAU / 32.0
	var effort := absf(stride)
	position = _origin + Vector2(travel, -absf(sin(step)) * 2.2 * effort)
	rotation = sin(step) * 0.022 * effort
	_walk_material.set_shader_parameter("stride", sin(step) * effort)
	if absf(stride) > 0.08:
		flip_h = stride < 0.0

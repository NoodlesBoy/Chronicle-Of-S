extends Node2D

@export var vehicles: Array[Texture2D]
@export var vehicle_width := 115.0
@export var cruise_speed := 420.0
@export var lane := Vector2(0.12, 0.26)
@export var delay_range := Vector2(8.0, 15.0)
@export var first_delay := 2.0

var _car: Sprite2D
var _direction := 1.0
var _time_left := 0.0
var _entered_view := false
var _lane_y := 0.0
var _flight_time := 0.0

func _ready() -> void:
	if vehicles.is_empty():
		set_process(false)
		return
	_time_left = first_delay
	_car = Sprite2D.new()
	_car.hide()
	add_child(_car)

func _process(delta: float) -> void:
	if not _car.visible:
		_time_left -= delta
		if _time_left <= 0.0:
			_depart()
		return
	_flight_time += delta
	_car.position.x += _direction * cruise_speed * delta
	_car.position.y = _lane_y + sin(_flight_time * 2.0) * vehicle_width * 0.035
	var screen := get_viewport_rect()
	var car_rect := _car.get_global_transform_with_canvas() * _car.get_rect()
	_entered_view = _entered_view or (car_rect.position.x < screen.end.x and car_rect.end.x > screen.position.x)
	var beyond_left := car_rect.end.x < screen.position.x - 24.0
	var beyond_right := car_rect.position.x > screen.end.x + 24.0
	var passed_exit := beyond_right if _direction > 0.0 else beyond_left
	if passed_exit or (_entered_view and (beyond_left or beyond_right)):
		_car.hide()
		_time_left = randf_range(delay_range.x, delay_range.y)

func _depart() -> void:
	var screen_to_local := get_global_transform_with_canvas().affine_inverse()
	var screen := get_viewport_rect().size
	var altitude := screen.y * randf_range(lane.x, lane.y)
	var left := screen_to_local * Vector2(0.0, altitude)
	var right := screen_to_local * Vector2(screen.x, altitude)
	_direction = -1.0 if randf() < 0.5 else 1.0
	var start := left if _direction > 0.0 else right
	_car.texture = vehicles.pick_random()
	_car.scale = Vector2.ONE * (vehicle_width / _car.texture.get_width())
	_car.flip_h = _direction < 0.0
	_car.position = start - Vector2(_direction * vehicle_width, 0.0)
	_lane_y = start.y
	_flight_time = 0.0
	_entered_view = false
	_car.show()

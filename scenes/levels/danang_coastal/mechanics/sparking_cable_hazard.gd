extends Area2D
class_name SparkingCableHazard

@export var spark_duration := 1.0
@export var rest_duration := 2.0
@export var warning_duration := 0.5
@export var cable_width := 80.0

var timer := 0.0
var state := 0 # 0=Rest, 1=Warning, 2=Sparking

func _ready() -> void:
	add_to_group("hazards")
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	timer += delta
	match state:
		0: # Rest
			if timer >= rest_duration - warning_duration:
				state = 1 # Warning
		1: # Warning sparks
			if timer >= rest_duration:
				state = 2 # Sparking active!
				timer = 0.0
				_check_damage_players()
		2: # Sparking
			if timer >= spark_duration:
				state = 0
				timer = 0.0

	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if state == 2 and body.is_in_group("player"):
		_damage_player(body)

func _check_damage_players() -> void:
	for b in get_overlapping_bodies():
		if b.is_in_group("player"):
			_damage_player(b)

func _damage_player(player: Node2D) -> void:
	if player.has_method("take_hit"):
		player.take_hit(1.0, Vector2.UP)
	elif player.has_method("take_damage"):
		player.take_damage(1)

func _draw() -> void:
	# Cable hanging wire
	draw_line(Vector2(-cable_width * 0.5, -30), Vector2(-10, -5), Color(0.2, 0.2, 0.25), 3.0)
	draw_line(Vector2(cable_width * 0.5, -30), Vector2(10, -5), Color(0.2, 0.2, 0.25), 3.0)

	match state:
		1: # Warning small sparks
			draw_circle(Vector2(0, -5), 4.0, Color(1.0, 0.8, 0.2, 0.8))
		2: # Massive electric burst
			draw_circle(Vector2(0, -5), 24.0, Color(0.3, 0.85, 1.0, 0.45))
			for i in range(6):
				var angle = randf() * TAU
				var len = randf_range(12.0, 32.0)
				draw_line(Vector2(0, -5), Vector2(cos(angle) * len, sin(angle) * len - 5), Color(0.8, 0.95, 1.0, 1.0), 2.5)

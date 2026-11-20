@tool
extends Area2D

@export var target_room := "Town"
@export var entry_marker := "left1"
@export var requires_interact := false
@export var size := Vector2(120, 220):
	set(value):
		size = Vector2(maxf(value.x, 16.0), maxf(value.y, 16.0))
		if is_node_ready():
			_refresh_shape()

var nearby: Node2D

func _ready() -> void:
	_refresh_shape()
	if Engine.is_editor_hint():
		return
	body_entered.connect(func(body):
		if body.is_in_group("player"):
			nearby = body
			if not requires_interact: enter())
	body_exited.connect(func(body):
		if body == nearby: nearby = null)

func _refresh_shape() -> void:
	if not has_node("CollisionShape2D") or not has_meta("use_inspector_size"):
		return
	var rect := $CollisionShape2D.shape as RectangleShape2D
	if rect != null:
		rect.size = size

func enter() -> void:
	var world := get_tree().get_first_node_in_group("world_controller")
	if world != null: world.call_deferred("travel", target_room, entry_marker, self)

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if requires_interact and is_instance_valid(nearby) and (event.is_action_pressed("attack") or event.is_action_pressed("interact")):
		enter()

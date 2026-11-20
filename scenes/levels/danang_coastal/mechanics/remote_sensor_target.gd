extends Node2D
class_name RemoteSensorTarget

signal sensor_hit
signal activated(duration: float)
signal deactivated

@export var linked_target: NodePath
@export var active_duration := 8.0
@export var move_speed := 0.0 # > 0 if moving horizontally
@export var move_distance := 80.0

var is_active := false
var active_timer := 0.0
var base_x := 0.0
var move_dir := 1.0

@onready var sensor_area: Area2D = $SensorHead
@onready var stand_marker: Area2D = $StandMarker
@onready var timer_label: Label = $SensorHead/TimerLabel

func _ready() -> void:
	add_to_group("remote_sensor")
	base_x = $SensorHead.position.x
	if is_instance_valid(sensor_area):
		sensor_area.add_to_group("remote_sensor")
	if is_instance_valid(stand_marker):
		stand_marker.body_entered.connect(_on_marker_entered)
		stand_marker.body_exited.connect(_on_marker_exited)
	timer_label.visible = false
	$SensorHead.draw.connect(_draw_sensor_head)
	$StandMarker.draw.connect(_draw_stand_marker)

func _physics_process(delta: float) -> void:
	# Handle horizontal movement if configured
	if move_speed > 0.0:
		$SensorHead.position.x += move_dir * move_speed * delta
		if absf($SensorHead.position.x - base_x) >= move_distance:
			move_dir = -move_dir

	# Handle 8.0s activation duration
	if is_active:
		active_timer -= delta
		timer_label.text = "%.1fs" % maxf(0.0, active_timer)
		if active_timer <= 0.0:
			deactivate_sensor()

	$SensorHead.queue_redraw()
	$StandMarker.queue_redraw()

func _on_marker_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		# Command Neo to aim and shoot this sensor
		var neos = get_tree().get_nodes_in_group("neo_companion")
		if neos.size() > 0:
			var neo = neos[0]
			if not neo.is_down:
				neo.command_aim_sensor($SensorHead)

func _on_marker_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		var neos = get_tree().get_nodes_in_group("neo_companion")
		if neos.size() > 0:
			neos[0].cancel_sensor_aim()

func trigger_sensor() -> void:
	is_active = true
	active_timer = active_duration
	timer_label.visible = true
	sensor_hit.emit()
	activated.emit(active_duration)
	_notify_linked(true)

	# Sound & visual effect
	var tw = create_tween()
	tw.tween_property($SensorHead, "scale", Vector2(1.3, 1.3), 0.08)
	tw.tween_property($SensorHead, "scale", Vector2(1.0, 1.0), 0.12)

func deactivate_sensor() -> void:
	is_active = false
	active_timer = 0.0
	timer_label.visible = false
	deactivated.emit()
	_notify_linked(false)

func _draw_sensor_head() -> void:
	var col_core = Color(0.2, 1.0, 0.4, 1.0) if is_active else Color(1.0, 0.25, 0.2, 1.0)
	var col_glow = Color(0.2, 1.0, 0.4, 0.3) if is_active else Color(1.0, 0.2, 0.1, 0.25)
	$SensorHead.draw_circle(Vector2.ZERO, 22.0, col_glow)
	$SensorHead.draw_circle(Vector2.ZERO, 15.0, Color(0.1, 0.15, 0.25, 0.9))
	$SensorHead.draw_circle(Vector2.ZERO, 9.0, col_core)
	$SensorHead.draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, col_core, 2.5)

func _draw_stand_marker() -> void:
	var has_player = $StandMarker.get_overlapping_bodies().any(func(b): return b.is_in_group("player"))
	var col_marker = Color(0.2, 0.9, 1.0, 0.9) if has_player else Color(0.3, 0.6, 0.8, 0.45)
	var rect = Rect2(-24, -18, 48, 16)
	$StandMarker.draw_rect(rect, col_marker * Color(1, 1, 1, 0.25), true)
	$StandMarker.draw_rect(rect, col_marker, false, 2.0)
	# Draw chevron arrow pointing up
	$StandMarker.draw_polyline([Vector2(-10, -5), Vector2(0, -14), Vector2(10, -5)], col_marker, 2.0)

func _notify_linked(active: bool) -> void:
	if linked_target.is_empty(): return
	var target = get_node_or_null(linked_target)
	if is_instance_valid(target):
		if target.has_method("set_gate_open"):
			target.set_gate_open(active)
		elif target.has_method("set_elevator_raised"):
			target.set_elevator_raised(active)
		elif target.has_method("set_active"):
			target.set_active(active)

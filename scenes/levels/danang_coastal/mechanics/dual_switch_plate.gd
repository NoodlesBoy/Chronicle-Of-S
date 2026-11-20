extends Area2D
class_name DualSwitchPlate

signal plate_pressed(plate_node: Node2D)
signal plate_released(plate_node: Node2D)
signal state_changed(is_active: bool)

@export var linked_target: NodePath
@export var prompt_neo_auto_hold := false
@export var release_delay := 0.5

var is_pressed := false
var release_timer := 0.0
var occupants: Array[Node2D] = []

@onready var plate_visual: Node2D = $PlateVisual
@onready var glow_light: PointLight2D = $GlowLight

func _ready() -> void:
	add_to_group("pressure_plates")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_update_visuals(false)
	if OS.has_feature("web") and is_instance_valid(glow_light):
		glow_light.enabled = false
		glow_light.visible = false

func _physics_process(delta: float) -> void:
	# Filter invalid or downed occupants (Neo gục -> tạm khóa cơ chế cặp đôi)
	occupants = occupants.filter(func(b):
		if not is_instance_valid(b) or not b.is_inside_tree():
			return false
		if b.is_in_group("neo_companion") and bool(b.get("is_down")):
			return false
		return true
	)

	var has_stepper = occupants.size() > 0

	if has_stepper:
		release_timer = release_delay
		if not is_pressed:
			is_pressed = true
			plate_pressed.emit(self)
			state_changed.emit(true)
			_update_visuals(true)
			_activate_linked(true)
	else:
		if is_pressed:
			release_timer -= delta
			if release_timer <= 0.0:
				is_pressed = false
				plate_released.emit(self)
				state_changed.emit(false)
				_update_visuals(false)
				_activate_linked(false)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.is_in_group("neo_companion") or body.is_in_group("allies"):
		if not occupants.has(body):
			occupants.append(body)

func _on_body_exited(body: Node2D) -> void:
	occupants.erase(body)

func _update_visuals(active: bool) -> void:
	queue_redraw()
	if active:
		plate_visual.position.y = 4.0 # Pressed down
		if glow_light: glow_light.energy = 1.6
	else:
		plate_visual.position.y = 0.0
		if glow_light: glow_light.energy = 0.3

func _activate_linked(active: bool) -> void:
	if linked_target.is_empty(): return
	var target = get_node_or_null(linked_target)
	if is_instance_valid(target):
		if target.has_method("set_gate_open"):
			target.set_gate_open(active)
		elif target.has_method("set_active"):
			target.set_active(active)
		elif target is CollisionObject2D:
			target.set_deferred("disabled", active)

func _draw() -> void:
	# Draw circular metal pressure plate
	var col_base = Color(0.18, 0.22, 0.3, 1.0)
	var col_rim = Color(0.3, 0.85, 1.0, 1.0) if is_pressed else Color(0.2, 0.45, 0.65, 0.8)
	var col_glow = Color(0.4, 0.95, 1.0, 0.4) if is_pressed else Color(0.1, 0.3, 0.4, 0.15)

	draw_circle(Vector2(0, 0), 28.0, col_glow)
	draw_circle(Vector2(0, 0), 24.0, col_base)
	draw_arc(Vector2(0, 0), 24.0, 0, TAU, 32, col_rim, 3.0)
	draw_circle(Vector2(0, 0), 10.0, col_rim)

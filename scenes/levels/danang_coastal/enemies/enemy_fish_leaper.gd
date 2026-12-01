extends CharacterBody2D
class_name EnemyFishLeaper

signal defeated

@export var max_hp: float = 22.0
@export var jump_force_y: float = -420.0
@export var arc_speed_x: float = 140.0
@export var rest_delay: float = 4.0

var current_hp: float = 22.0
var base_water_y: float = 0.0
var state: int = 0 # 0=Submerged, 1=Leaping, 2=Dead
var timer: float = 0.0
var leap_dir: float = 1.0
var _player_ref: Node2D = null
var _redraw_accum: float = 0.0

@onready var hurtbox: Area2D = $Hurtbox
@onready var hitbox: Area2D = $Hitbox

func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	base_water_y = global_position.y
	timer = randf_range(0.5, rest_delay)
	if hitbox:
		hitbox.body_entered.connect(_on_hitbox_body_entered)

func _physics_process(delta: float) -> void:
	if state == 2: return

	match state:
		0: # Submerged waiting
			timer -= delta
			visible = false
			velocity = Vector2.ZERO
			if timer <= 0.0:
				# Check if player is near (cached ref)
				if not is_instance_valid(_player_ref):
					_player_ref = get_tree().get_first_node_in_group("player") as Node2D
				if is_instance_valid(_player_ref):
					leap_dir = 1.0 if _player_ref.global_position.x >= global_position.x else -1.0
				state = 1
				visible = true
				velocity = Vector2(leap_dir * arc_speed_x, jump_force_y)
				queue_redraw()

		1: # Leaping arc
			velocity.y += 980.0 * delta
			move_and_slide()
			# When falling back below water level or touching the stone road/floor
			if is_on_floor() or (velocity.y > 0.0 and global_position.y >= base_water_y):
				state = 0
				if not is_on_floor():
					global_position.y = base_water_y
				timer = rest_delay
			else:
				_redraw_accum += delta
				if _redraw_accum >= 0.05:
					_redraw_accum = 0.0
					queue_redraw()

func is_dead() -> bool:
	return state == 2 or current_hp <= 0.0

func take_hit(damage: float, hit_dir: Vector2) -> void:
	if state == 2: return
	current_hp -= damage
	var tw = create_tween()
	tw.tween_property(self, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.05)
	tw.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.1)

	if current_hp <= 0.0:
		die()
		return
	var kb_dir := signf(hit_dir.x) if absf(hit_dir.x) > 0.01 else -leap_dir
	var mult := 1.35 if damage >= 5.0 else (1.15 if damage >= 3.0 else 1.0)
	velocity.x = kb_dir * 260.0 * mult
	velocity.y = minf(velocity.y, -180.0 * mult)

func take_damage(dmg: float) -> void:
	take_hit(dmg, Vector2.ZERO)

func die() -> void:
	state = 2
	defeated.emit()

	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2(0.2, 0.2), 0.15)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)

func _on_hitbox_body_entered(body: Node2D) -> void:
	if state != 1: return
	if body.is_in_group("player"):
		var dir = Vector2(leap_dir, -0.4).normalized()
		if body.has_method("take_hit"):
			body.take_hit(1.0, dir)
		elif body.has_method("take_damage"):
			body.take_damage(1)

func _draw() -> void:
	if state != 1: return
	var angle = velocity.angle()
	draw_set_transform(Vector2.ZERO, angle, Vector2.ONE)
	# Robotic fish body
	draw_colored_polygon([Vector2(18, 0), Vector2(-12, -8), Vector2(-20, 0), Vector2(-12, 8)], Color(0.3, 0.75, 0.95))
	# Glowing red sensor eye
	draw_circle(Vector2(10, -3), 3.0, Color(1.0, 0.2, 0.2))
	# Steel fin
	draw_line(Vector2(0, 0), Vector2(-8, -12), Color(0.8, 0.9, 1.0), 2.5)

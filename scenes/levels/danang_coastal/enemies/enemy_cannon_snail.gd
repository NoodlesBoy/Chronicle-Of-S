extends StaticBody2D
class_name EnemyCannonSnail

signal defeated

@export var max_hp: float = 22.0
@export var fire_interval: float = 3.0
@export var shoot_direction: Vector2 = Vector2(-1.0, -0.6) # Arc direction

var current_hp: float = 22.0
var shoot_timer: float = 0.0
var is_dead := false
var _touch_cooldown := 0.0
var _player_ref: Node2D = null
var _redraw_accum: float = 0.0

@onready var hurtbox: Area2D = $Hurtbox

func _ready() -> void:
	add_to_group("enemies")
	current_hp = max_hp
	shoot_timer = randf_range(1.0, fire_interval)

	# Bố trí ốc sên dính trên cột 2 bên: nếu Sam bám phải hoặc chạm vào sẽ bị trừ 1 HP
	var touch_area := Area2D.new()
	touch_area.name = "TouchHazardArea"
	touch_area.collision_layer = 0
	touch_area.collision_mask = 2
	var tcol := CollisionShape2D.new()
	var tshape := CircleShape2D.new()
	tshape.radius = 20.0
	tcol.shape = tshape
	touch_area.add_child(tcol)
	add_child(touch_area)
	touch_area.body_entered.connect(_on_touch_player)

func _physics_process(delta: float) -> void:
	if is_dead: return
	if _touch_cooldown > 0.0:
		_touch_cooldown = maxf(0.0, _touch_cooldown - delta)
	shoot_timer -= delta
	if shoot_timer <= 0.0:
		shoot_timer = fire_interval
		_shoot_cannon_ball()
	_redraw_accum += delta
	if _redraw_accum >= 0.10:
		_redraw_accum = 0.0
		queue_redraw()

func _on_touch_player(b: Node2D) -> void:
	if is_dead or _touch_cooldown > 0.0:
		return
	if b.is_in_group("player"):
		_touch_cooldown = 0.9
		var kdir := (b.global_position - global_position).normalized()
		if kdir.length_squared() < 0.01:
			kdir = Vector2.UP
		if b.has_method("take_hit"):
			b.take_hit(1.0, kdir)
		elif b.has_method("take_damage"):
			b.take_damage(1)

func _shoot_cannon_ball() -> void:
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	var dir = shoot_direction.normalized()
	if is_instance_valid(_player_ref):
		dir = (_player_ref.global_position - global_position).normalized()
		dir.y -= 0.35 # Arc upwards

	var ball = CannonBullet.new()
	ball.global_position = global_position + dir * 18.0
	ball.velocity = dir * 280.0
	get_parent().add_child(ball)

func take_hit(damage: float, _hit_dir: Vector2) -> void:
	if is_dead: return
	current_hp -= damage
	var tw = create_tween()
	tw.tween_property(self, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.06)
	tw.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.1)

	if current_hp <= 0.0:
		die()

func take_damage(dmg: float) -> void:
	take_hit(dmg, Vector2.ZERO)

func die() -> void:
	is_dead = true
	defeated.emit()

	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2(0.2, 0.2), 0.15)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)

func _draw() -> void:
	if is_dead: return
	# Heavy conch shell chassis
	draw_circle(Vector2.ZERO, 16.0, Color(0.35, 0.38, 0.45))
	draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, Color(0.6, 0.7, 0.8), 2.5)
	# Glowing mortar cannon barrel
	var barrel_dir = shoot_direction.normalized()
	draw_line(Vector2.ZERO, barrel_dir * 20.0, Color(0.2, 0.22, 0.28), 7.0)
	draw_circle(barrel_dir * 20.0, 4.0, Color(1.0, 0.35, 0.2))

# --- Cannon Bullet Inner Class ---
class CannonBullet extends Area2D:
	var velocity: Vector2 = Vector2.ZERO
	var lifetime: float = 4.0

	func _ready() -> void:
		add_to_group("enemy_bullets")
		collision_layer = 0
		collision_mask = 1 | 2 | 8 | 16 # World, Player, Slash, Water

		var col = CollisionShape2D.new()
		var shape = CircleShape2D.new()
		shape.radius = 9.0
		col.shape = shape
		add_child(col)

		body_entered.connect(_on_body_entered)
		area_entered.connect(_on_area_entered)

	func _physics_process(delta: float) -> void:
		velocity.y += 350.0 * delta # Gravity arc
		global_position += velocity * delta
		lifetime -= delta
		queue_redraw()
		if lifetime <= 0.0:
			queue_free()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 9.0, Color(1.0, 0.4, 0.1, 0.9))
		draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.9, 0.3, 1.0))

	func _on_body_entered(body: Node2D) -> void:
		if body.is_in_group("player"):
			if body.has_method("take_hit"):
				body.take_hit(1.0, velocity.normalized())
			elif body.has_method("take_damage"):
				body.take_damage(1)
		_explode()

	func _on_area_entered(area: Area2D) -> void:
		# S-Beam slash destroys the bullet!
		if area.name.contains("Slash") or area.is_in_group("player_attacks"):
			var gm = get_node_or_null("/root/GameManager")
			if gm: gm.notice.emit("🗡️ CHÉM PHÁ ĐẠN PHÁO!")
			_explode()
		elif area.is_in_group("water_zones"):
			deflect_by_water()

	func deflect_by_water() -> void:
		# Waterfall deflects / extinguishes bullet
		velocity.y = 400.0 # Falls straight down into water
		velocity.x *= 0.2
		modulate = Color(0.4, 0.6, 1.0, 0.5)

	func _explode() -> void:
		var spark = Node2D.new()
		spark.global_position = global_position
		get_parent().add_child(spark)
		spark.draw.connect(func():
			spark.draw_circle(Vector2.ZERO, 14.0, Color(1.0, 0.5, 0.1, 0.8))
		)
		var tw = spark.create_tween()
		tw.tween_property(spark, "scale", Vector2(1.6, 1.6), 0.08)
		tw.parallel().tween_property(spark, "modulate:a", 0.0, 0.12)
		tw.tween_callback(spark.queue_free)
		queue_free()

extends CharacterBody2D
class_name EnemyCrabClaw

signal defeated

@export var max_hp: float = 22.0
@export var patrol_distance: float = 160.0
@export var patrol_speed: float = 65.0
@export var lunge_speed: float = 240.0
@export var has_shield: bool = false
@export var set_meta_on_defeat: String = ""

var current_hp: float = 22.0
var facing: float = 1.0
var start_x: float = 0.0
var state: int = 0 # 0=Patrol, 1=Lunge, 2=Stunned, 3=Dead
var stun_timer: float = 0.0
var lunge_timer: float = 0.0
var lunge_cooldown: float = 0.0
var _knockback_left: float = 0.0
var _knockback_vel_x: float = 0.0
var _player_ref: Node2D = null
var _ray_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
var _redraw_accum: float = 0.0

@onready var hurtbox: Area2D = $Hurtbox
@onready var hitbox: Area2D = $Hitbox

func _ready() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm and not set_meta_on_defeat.is_empty() and bool(gm.get_meta(set_meta_on_defeat, false)):
		queue_free()
		return
	add_to_group("enemies")
	current_hp = max_hp
	start_x = global_position.x
	_ray_query.collision_mask = 1
	_ray_query.exclude = [get_rid()]
	if hitbox:
		hitbox.body_entered.connect(_on_hitbox_body_entered)

func _physics_process(delta: float) -> void:
	if state == 3: return # Dead

	if not is_on_floor():
		velocity.y += 980.0 * delta

	if lunge_cooldown > 0.0:
		lunge_cooldown -= delta

	if _knockback_left > 0.0:
		_knockback_left = maxf(0.0, _knockback_left - delta)
		velocity.x = _knockback_vel_x
		_knockback_vel_x = move_toward(_knockback_vel_x, 0.0, 1200.0 * delta)
		move_and_slide()
		start_x = global_position.x
		queue_redraw()
		return

	match state:
		0: # Patrol
			velocity.x = facing * patrol_speed
			if absf(global_position.x - start_x) >= patrol_distance or is_on_wall() or (is_on_floor() and not _has_ground_ahead(facing)):
				facing = -facing
				velocity.x = facing * patrol_speed

			# Detect Sam in front within 180px (cached player ref)
			if not is_instance_valid(_player_ref):
				_player_ref = get_tree().get_first_node_in_group("player") as Node2D
			if is_instance_valid(_player_ref) and lunge_cooldown <= 0.0:
				var dx := _player_ref.global_position.x - global_position.x
				if signf(dx) == facing and absf(dx) < 180.0 and absf(_player_ref.global_position.y - global_position.y) < 50.0 and _has_ground_ahead(facing):
					state = 1
					lunge_timer = 0.45
					velocity.x = facing * lunge_speed

		1: # Lunge forward with claw snap
			lunge_timer -= delta
			velocity.x = facing * lunge_speed
			if is_on_floor() and not _has_ground_ahead(facing):
				state = 0
				lunge_cooldown = 1.2
				velocity.x = 0.0
			elif lunge_timer <= 0.0:
				state = 0
				lunge_cooldown = 1.5

		2: # Stunned (chập điện)
			stun_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
			if stun_timer <= 0.0:
				state = 0

	move_and_slide()
	_redraw_accum += delta
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()


func _has_ground_ahead(check_facing: float) -> bool:
	var space := get_world_2d().direct_space_state
	if space == null:
		return true
	var probe_x := global_position.x + check_facing * 20.0
	_ray_query.from = Vector2(probe_x, global_position.y - 6.0)
	_ray_query.to = Vector2(probe_x, global_position.y + 26.0)
	var hit := space.intersect_ray(_ray_query)
	return not hit.is_empty()

func is_dead() -> bool:
	return state == 3

func has_frontal_shield() -> bool:
	return false

func deflect_spark(hit_pos: Vector2) -> void:
	var spark = Node2D.new()
	spark.global_position = hit_pos
	get_parent().add_child(spark)
	spark.draw.connect(func():
		spark.draw_circle(Vector2.ZERO, 12.0, Color(1.0, 0.7, 0.2, 0.9))
		spark.draw_arc(Vector2.ZERO, 18.0, 0, TAU, 16, Color(1.0, 0.9, 0.4), 2.0)
	)
	var tw = spark.create_tween()
	tw.tween_property(spark, "scale", Vector2(1.5, 1.5), 0.1)
	tw.parallel().tween_property(spark, "modulate:a", 0.0, 0.12)
	tw.tween_callback(spark.queue_free)

func apply_electric_stun(duration: float = 2.0) -> void:
	state = 2
	stun_timer = maxf(stun_timer, duration)
	velocity.x = 0.0
	# Electric spark pulse
	var tw = create_tween()
	tw.tween_property(self, "modulate", Color(0.3, 0.9, 1.8, 1.0), 0.1)
	tw.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.15)

func take_hit(damage: float, hit_dir: Vector2) -> void:
	if state == 3: return

	current_hp -= damage
	# Flash white
	var tw = create_tween()
	tw.tween_property(self, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.06)
	tw.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.1)

	if current_hp <= 0.0:
		die()
		return
	var kb_dir := signf(hit_dir.x) if absf(hit_dir.x) > 0.01 else -facing
	var mult := 1.35 if damage >= 5.0 else (1.15 if damage >= 3.0 else 1.0)
	_knockback_vel_x = kb_dir * 230.0 * mult
	_knockback_left = 0.18
	velocity.y = minf(velocity.y, -80.0 * mult)

func take_damage(dmg: float) -> void:
	take_hit(dmg, Vector2(-facing, 0.0))

func die() -> void:
	state = 3
	if hurtbox:
		hurtbox.set_deferred("monitorable", false)
	if hitbox:
		hitbox.set_deferred("monitoring", false)
	defeated.emit()
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		if not set_meta_on_defeat.is_empty():
			gm.set_meta(set_meta_on_defeat, true)

	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2(1.3, 0.4), 0.15)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)

func _on_hitbox_body_entered(body: Node2D) -> void:
	if state == 3 or state == 2: return
	if body.is_in_group("player"):
		var dir = Vector2(facing, -0.4).normalized()
		if body.has_method("take_hit"):
			body.take_hit(1.0, dir)
		elif body.has_method("take_damage"):
			body.take_damage(1)

func _draw() -> void:
	if state == 3: return
	var f := facing
	var t := Time.get_ticks_msec() * 0.005
	var walk_phase := sin(t * 8.0) if absf(velocity.x) > 5.0 else 0.0

	# 1. 6 Walking Legs (3 pairs, segmented chitin with joints)
	var leg_dark := Color(0.48, 0.18, 0.10)
	var leg_joint := Color(0.25, 0.10, 0.06)
	var leg_highlight := Color(0.85, 0.45, 0.22)
	for i in range(3):
		var base_x := -14.0 + float(i) * 14.0
		var leg_off := float(i - 1) * 8.0
		var swing := sin(t * 8.0 + float(i) * 1.8) * 4.0 if absf(velocity.x) > 5.0 else 0.0

		# Left leg
		var knee_l := Vector2(base_x - 14.0, -18.0 + swing)
		var foot_l := Vector2(base_x - 22.0 - leg_off * 0.5, -2.0)
		draw_line(Vector2(base_x, -10.0), knee_l, leg_dark, 3.2)
		draw_line(knee_l, foot_l, leg_highlight, 2.4)
		draw_circle(knee_l, 2.0, leg_joint)
		draw_circle(foot_l, 1.5, leg_joint)

		# Right leg
		var knee_r := Vector2(base_x + 14.0, -18.0 - swing)
		var foot_r := Vector2(base_x + 22.0 + leg_off * 0.5, -2.0)
		draw_line(Vector2(base_x, -10.0), knee_r, leg_dark, 3.2)
		draw_line(knee_r, foot_r, leg_highlight, 2.4)
		draw_circle(knee_r, 2.0, leg_joint)
		draw_circle(foot_r, 1.5, leg_joint)

	# 2. Main Carapace (Mai cua - mai dẹp ngang, có gai bên và vân vỏ mai gồ ghề)
	var col_shell_dk := Color(0.42, 0.14, 0.08)
	var col_shell_main := Color(0.82, 0.32, 0.15) if not has_shield else Color(0.68, 0.35, 0.20)
	var col_shell_hi := Color(0.96, 0.55, 0.28)
	var col_chitin_crease := Color(0.28, 0.08, 0.04, 0.85)

	# Carapace outer polygonal outline with lateral spines
	var carapace_pts := PackedVector2Array([
		Vector2(0.0, -26.0),         # Anterior rostral notch
		Vector2(10.0, -25.0),
		Vector2(20.0, -20.0),        # Anterolateral spine 1
		Vector2(26.0, -14.0),        # Anterolateral spine 2 (major lateral spine)
		Vector2(22.0, -7.0),
		Vector2(14.0, -3.0),
		Vector2(0.0, -2.0),          # Posterior margin
		Vector2(-14.0, -3.0),
		Vector2(-22.0, -7.0),
		Vector2(-26.0, -14.0),       # Left major lateral spine
		Vector2(-20.0, -20.0),
		Vector2(-10.0, -25.0),
	])
	draw_colored_polygon(carapace_pts, col_shell_main)
	draw_polyline(carapace_pts, col_shell_dk, 2.0)

	# Carapace central cardiac & gastric dorsal ridges (vân gồ mai gạch cua)
	var inner_carapace := PackedVector2Array([
		Vector2(0.0, -22.0),
		Vector2(12.0, -18.0),
		Vector2(16.0, -14.0),
		Vector2(9.0, -7.0),
		Vector2(0.0, -6.0),
		Vector2(-9.0, -7.0),
		Vector2(-16.0, -14.0),
		Vector2(-12.0, -18.0),
	])
	draw_colored_polygon(inner_carapace, col_shell_hi)
	# H-shaped cervical groove on shell
	draw_line(Vector2(-8.0, -17.0), Vector2(-4.0, -11.0), col_chitin_crease, 1.8)
	draw_line(Vector2(8.0, -17.0), Vector2(4.0, -11.0), col_chitin_crease, 1.8)
	draw_line(Vector2(-4.0, -11.0), Vector2(4.0, -11.0), col_chitin_crease, 1.8)
	draw_line(Vector2(0.0, -11.0), Vector2(0.0, -6.0), col_chitin_crease, 1.5)

	# 3. Eyestalks (2 cuống mắt nhô lên phía trước với tròng mắt đen óng)
	for side in [-1.0, 1.0]:
		var eye_base := Vector2(side * 6.0, -23.0)
		var eye_stalk := Vector2(side * 8.0, -28.0)
		draw_line(eye_base, eye_stalk, col_shell_dk, 2.8)
		draw_circle(eye_stalk, 3.2, Color(0.08, 0.08, 0.12)) # Black bead eye
		draw_circle(eye_stalk + Vector2(-0.8, -0.8), 1.0, Color(1.0, 1.0, 1.0, 0.95)) # Specular gleam

	# 4. Realistic Chelipeds / Pincers (Cặp càng cua có khớp và ngàm kẹp)
	# Back smaller claw
	var back_arm := Vector2(-f * 14.0, -12.0)
	var back_wrist := Vector2(-f * 20.0, -18.0)
	var back_claw := Vector2(-f * 26.0, -15.0)
	draw_line(Vector2(-f * 8.0, -12.0), back_wrist, col_shell_dk, 3.5)
	draw_circle(back_wrist, 3.0, col_shell_main)
	draw_line(back_wrist, back_claw, col_shell_main, 4.0)
	draw_line(back_claw, back_claw + Vector2(-f * 6.0, -3.0), col_shell_hi, 2.2)
	draw_line(back_claw, back_claw + Vector2(-f * 5.0, 3.0), col_shell_hi, 2.0)

	# Front giant crusher claw (Càng lớn phía trước uy lực)
	var arm_base := Vector2(f * 10.0, -12.0)
	var wrist := Vector2(f * 20.0, -18.0 + (sin(t * 6.0) * 2.0 if state == 1 else 0.0))
	var pincer_palm := Vector2(f * 28.0, -15.0)

	# Arm segments (merus + carpus)
	draw_line(arm_base, wrist, col_shell_dk, 5.0)
	draw_line(arm_base, wrist, col_shell_main, 3.5)
	draw_circle(wrist, 4.5, col_shell_dk)
	draw_circle(wrist, 3.2, col_shell_hi)

	# Palm of chela (Bầu càng dũng mãnh)
	var palm_pts := PackedVector2Array([
		wrist,
		Vector2(pincer_palm.x, wrist.y - 5.0),
		Vector2(pincer_palm.x + f * 7.0, -14.0),
		Vector2(pincer_palm.x, -7.0),
		Vector2(wrist.x, -9.0),
	])
	draw_colored_polygon(palm_pts, col_shell_main)
	draw_polyline(palm_pts, col_shell_dk, 2.0)

	# Upper moveable dactyl & lower fixed pollex (2 ngón kẹp của càng)
	var pinch_open := 4.0 + (sin(t * 7.0) * 2.5 if state == 1 else 1.0)
	var tip_top := pincer_palm + Vector2(f * 15.0, -pinch_open)
	var tip_bot := pincer_palm + Vector2(f * 13.0, pinch_open * 0.7)
	# Upper dactyl blade
	draw_line(Vector2(pincer_palm.x + f * 5.0, -16.0), tip_top, col_shell_hi, 3.0)
	draw_line(tip_top, tip_top + Vector2(f * 2.0, 2.0), Color(0.95, 0.95, 0.85), 2.0)
	# Lower pollex blade with serrated teeth
	draw_line(Vector2(pincer_palm.x + f * 5.0, -10.0), tip_bot, col_shell_dk, 3.0)
	draw_line(tip_bot, tip_bot + Vector2(f * 2.0, -1.5), Color(0.95, 0.95, 0.85), 2.0)
	# Teeth inside claw
	for tooth_i in range(3):
		var tx := pincer_palm.x + f * (6.0 + float(tooth_i) * 2.5)
		draw_line(Vector2(tx, -14.0), Vector2(tx, -12.0), Color(0.98, 0.98, 0.9), 1.6)

	# 5. Front Holographic Energy Shield (Khiên năng lượng lục giác công nghệ)
	if has_shield:
		var shield_x := f * 34.0
		var shield_y0 := -34.0
		var shield_y1 := -2.0
		var shield_mid_y := (shield_y0 + shield_y1) * 0.5
		var shield_curve_x := shield_x + f * 5.0

		var shield_pts := PackedVector2Array([
			Vector2(shield_x, shield_y0),
			Vector2(shield_curve_x, shield_mid_y - 8.0),
			Vector2(shield_curve_x, shield_mid_y + 8.0),
			Vector2(shield_x, shield_y1),
			Vector2(shield_x - f * 3.0, shield_mid_y + 6.0),
			Vector2(shield_x - f * 3.0, shield_mid_y - 6.0),
		])
		# Glowing cyan shield barrier
		draw_colored_polygon(shield_pts, Color(0.2, 0.85, 1.0, 0.35 + 0.15 * sin(t * 6.0)))
		draw_polyline(shield_pts, Color(0.4, 0.95, 1.0, 0.95), 2.5)
		draw_line(Vector2(shield_curve_x - f * 1.5, shield_mid_y - 10.0), Vector2(shield_curve_x - f * 1.5, shield_mid_y + 10.0), Color(1.0, 1.0, 1.0, 0.85), 1.8)

	# 6. Stunned lightning sparks (Tia điện khi bị choáng)
	if state == 2:
		for i in range(4):
			var rx := randf_range(-22.0, 22.0)
			var ry := randf_range(-34.0, 2.0)
			draw_circle(Vector2(rx, ry), 2.5, Color(0.4, 0.95, 1.0, 0.95))
			draw_line(Vector2(rx, ry), Vector2(rx + randf_range(-8, 8), ry + randf_range(-8, 8)), Color(1.0, 1.0, 0.6, 0.9), 1.5)

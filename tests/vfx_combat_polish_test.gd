extends SceneTree

func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		Engine.time_scale = 1.0
		quit(1)
	return ok

func run_checks() -> void:
	var style = load("res://assets/vfx/sam/hollow_knight_style.tres")
	if not check("pose_gain" in style and "hitstop_enabled" in style and "brush_body" in style, "Polish controls must be editable in a Local resource"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var p = load("res://scenes/actors/sam/sam.tscn").instantiate()
	world.add_child(p)
	p.set_physics_process(false)
	p.combat.set_physics_process(false)
	var c = p.combat
	c._start_charged_attack()
	var stroke = c.slash._active_stroke
	if not check(stroke.age < 0.0 and is_equal_approx(-stroke.age, c.startup_time), "VFX waits for actual damage startup"): return
	stroke.advance(c.startup_time * 0.5, c.slash.global_position)
	if not check(not stroke.visible, "Anticipation cannot display the released crescent"): return
	c.reset_combat()
	var enemy := Node2D.new()
	enemy.position = Vector2(100, 0)
	enemy.add_to_group("enemies")
	world.add_child(enemy)
	var hurtbox = load("res://scenes/combat/hurtbox/hurtbox.tscn").instantiate()
	enemy.add_child(hurtbox)
	var shape := hurtbox.get_node("CollisionShape2D") as CollisionShape2D
	shape.shape = RectangleShape2D.new()
	shape.shape.size = Vector2(20, 40)
	var feedback = c.get_node("HitFeedback")
	var contact: Vector2 = feedback._contact_point(hurtbox)
	if not check(is_equal_approx(contact.x, 90.0), "Contact is on the near hurtbox surface, not at its center"): return
	Engine.time_scale = 0.7
	feedback._hit_stop(0.03)
	if not check(Engine.time_scale < 0.7, "Accepted hit can briefly freeze"): return
	feedback._release()
	if not check(is_equal_approx(Engine.time_scale, 0.7), "Hit-stop restores the previous external time scale"): return
	feedback._hit_stop(0.03)
	Engine.time_scale = 0.5
	feedback._release()
	if not check(is_equal_approx(Engine.time_scale, 0.5), "A newer external time-scale change must remain authoritative"): return
	Engine.time_scale = 0.7
	feedback._hit_stop(0.03)
	paused = true
	feedback._process(0.0)
	if not check(not feedback._frozen and is_equal_approx(Engine.time_scale, 0.7), "Pause releases the hit-stop lease"): return
	paused = false
	Engine.time_scale = 1.0
	print("PASS: editable combat polish, synchronized release, surface contact, external time scale and pause")
	world.queue_free()
	await process_frame
	await process_frame
	await preload("res://tests/vfx_test_cleanup.gd").finish(self)

extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func run_checks() -> void:
	var style = load("res://assets/vfx/sam/hollow_knight_style.tres")
	if not check("clean_combo_enabled" in style, "Remaining attacks need their own editable clean profiles"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var slash = load("res://scenes/combat/nail/slash_visual.tscn").instantiate()
	world.add_child(slash)
	for kind in ["SECOND", "THIRD", "CHARGED", "COUNTER", "AIR"]:
		for aim in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			slash.play_slash(aim, kind == "SECOND", kind, 0.2, 0.04)
			var stroke = slash._active_stroke
			if not check(stroke.variant_name == "clean_" + kind.to_lower(), "Each remaining attack selects its native profile: " + kind): return
			if not check(not stroke.visible, "All profiles preserve anticipation"): return
			stroke.advance(0.06, Vector2.ZERO)
			if not check(stroke.visible and absf(wrapf(stroke.global_rotation - aim.angle(), -PI, PI)) < 0.001, "Native arc follows actual attack direction"): return
			slash.stop()
	if not check(style.third_size.x > style.second_size.x and style.charged_size.x > style.third_size.x, "Finisher and charge increase the visible reach"): return
	style.clean_combo_enabled = false
	slash.play_slash(Vector2.RIGHT, false, "THIRD")
	if not check(slash._active_stroke.variant_name == "torn", "Legacy third-hit fallback remains available"): return
	style.clean_combo_enabled = true
	slash.stop()
	var impact := MeshInstance2D.new()
	impact.set_script(load("res://scenes/combat/nail/flow_impact.gd"))
	world.add_child(impact)
	impact.pooled = true
	impact.setup(Vector2.RIGHT, 72.0, 2, false, 2, style)
	var names: Array[String] = []
	for uniform in impact.material.shader.get_shader_uniform_list(): names.append(uniform.name)
	if not check(not names.has("bloom"), "Fine electricity is native; no baked video rectangle or coarse star"): return
	if not check(impact.ray_count == 2 and not is_equal_approx(impact.ray_angles.x, impact.ray_angles.y), "Second contact keeps two distinct directions"): return
	impact._process(1.0)
	if not check(not impact.visible, "Refined contact still expires in its pool"): return
	var world_style = load("res://assets/vfx/world/polished_world.tres")
	if not check("mote_scale" in world_style and "smoke_gain" in world_style, "World accents expose useful Inspector controls"): return
	var dust = load("res://scenes/vfx/particles/particle_factory.gd").dust_burst()
	world.add_child(dust)
	var left = dust.get_child(0)
	var right_tint: Color = dust.modulate * dust.self_modulate
	var left_tint: Color = dust.modulate * left.modulate * left.self_modulate
	if not check(right_tint.is_equal_approx(left_tint), "Both dust sides receive the profile tint once, without inherited alpha squaring"): return
	var studio = load("res://scenes/vfx/vfx_studio.tscn").instantiate()
	world.add_child(studio)
	studio.autoplay = false
	studio.show_hit = false
	studio.attack = 5
	studio.replay()
	studio._process(0.10)
	if not check(not studio._impact.visible and studio._stroke.variant_name == "clean_counter", "Studio can preview a missed counter without contact rays"): return
	studio.show_hit = true
	studio.replay()
	studio._process(0.15)
	if not check(studio._impact.visible and studio._impact.ray_count == 3, "Studio contact occurs after the release"): return
	print("PASS: all native attack profiles/directions, legacy fallback, finite native contact, world controls and hit/miss studio")
	world.queue_free()
	await process_frame
	await process_frame
	await preload("res://tests/vfx_test_cleanup.gd").finish(self)

extends SceneTree
func _initialize() -> void: run_checks.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok
func run_checks() -> void:
	var style = load("res://assets/vfx/sam/hollow_knight_style.tres")
	if not check("clean_first_enabled" in style, "First strike needs a separate clean-mask Inspector section"): return
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var slash = load("res://scenes/combat/nail/slash_visual.tscn").instantiate()
	world.add_child(slash)
	slash.play_slash(Vector2.RIGHT, false, "CLEAN_FIRST", 0.16, 0.04)
	var stroke = slash._active_stroke
	if not check(stroke.variant_name == "clean_first", "First strike uses the new silhouette alone"): return
	if not check(style.clean_size.x >= 135.0 and style.clean_size.y >= 110.0, "New crescent has the intended larger visible dimensions"): return
	var names: Array[String] = []
	for uniform in stroke.material.shader.get_shader_uniform_list(): names.append(uniform.name)
	if not check(not names.has("brush_flipbook"), "Clean mask cannot bring back the video's baked contact needle"): return
	stroke.advance(0.02, Vector2.ZERO)
	if not check(not stroke.visible, "Preserve startup anticipation"): return
	stroke.advance(0.04, Vector2.ZERO)
	if not check(stroke.visible, "Release appears after startup"): return
	# Reuse the same pooled object across shader types, then mirror it.
	stroke.begin(Vector2.ZERO, Vector2.RIGHT, true, "NORMAL", 0.16, 0.0)
	if not check(stroke.variant_name == "standard" and stroke.material.shader.resource_path.ends_with("horizontal_slash.gdshader"), "Other attacks keep the previous renderer"): return
	style.clean_first_enabled = false
	stroke.begin(Vector2.ZERO, Vector2.RIGHT, false, "CLEAN_FIRST", 0.16, 0.0)
	if not check(stroke.variant_name == "standard", "Inspector toggle restores the legacy first strike"): return
	style.clean_first_enabled = true
	stroke.begin(Vector2.ZERO, Vector2.LEFT, false, "CLEAN_FIRST", 0.16, 0.0)
	if not check(stroke.scale.y < 0.0 and stroke.variant_name == "clean_first", "Left-facing clean slash mirrors correctly"): return
	slash.stop()
	if not check(not stroke.visible, "Cancel clears the new mask"): return
	print("PASS: large standalone mask, no baked needle, startup, legacy pool reuse, mirroring and cancellation")
	world.queue_free()
	await process_frame
	await process_frame
	await preload("res://tests/vfx_test_cleanup.gd").finish(self)

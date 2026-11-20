extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run() -> void:
	if not ResourceLoader.exists("res://scenes/vfx/environment/flow_vfx_clip.gd"):
		push_error("Approved videos need reusable alpha clip playback")
		quit(1)
		return
	for label in ["falling_dust","ground_mist","light_shafts","led_glow","cyber_arc"]:
		var clip = load("res://assets/vfx/environment/approved_flow/"+label+".tres")
		check(clip != null and clip.frame_count == 48 and clip.atlas != null,"Approved clip loaded: "+label)
		if clip == null: continue
		check(clip.frame_position(-0.1,3.84) >= 0.0 and clip.frame_position(999.0,3.84) < 48.0,"Loop stays in atlas range")
		check(clip.frame_position(1.0,1.0,false) == 47.0,"One shot holds its last frame")
		for i in 48:
			check(Rect2(Vector2.ZERO,clip.atlas.get_size()).encloses(clip.frame_rect(i)),"Frame bounds")
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var packed = load("res://scenes/vfx/environment/environment_overlay.tscn")
	var a = packed.instantiate()
	var b = packed.instantiate()
	a.style = load("res://assets/vfx/world/r01_environment_overlay.tres").duplicate(true)
	a.style.approved_arc_clip = load("res://assets/vfx/environment/approved_flow/cyber_arc.tres")
	a.style.approved_led_clip = load("res://assets/vfx/environment/approved_flow/led_glow.tres")
	a.style.approved_dust_clip = load("res://assets/vfx/environment/approved_flow/falling_dust.tres")
	a.style.approved_mist_clip = load("res://assets/vfx/environment/approved_flow/ground_mist.tres")
	b.style = a.style
	world.add_child(a); world.add_child(b)
	a.set_process(false); b.set_process(false)
	check(a.get_child_count() == 5,"Video playback adds no props or map nodes")
	check(not a.get_node("CeilingDust").emitting and a.get_node("CeilingDust").material is ShaderMaterial,"Approved dust replaces native emission")
	check(a.get_node("LightAccent").intensity == 0.0,"LED video replaces old LED draw")
	check(a.get_node("FloorMist").material != b.get_node("FloorMist").material,"Shared atlas, independent playback materials")
	check(a.get_node("FloorMist").material.get_shader_parameter("flip_y") and not a.get_node("CeilingDust").material.get_shader_parameter("flip_y"),"Mesh UV flips to keep mist on floor; dust canvas UV stays upright")
	a.clock = 1.5; a._process(0.0)
	b.clock = 0.1; b._process(0.0)
	check(a.get_node("FloorMist").material.get_shader_parameter("frame_position") != b.get_node("FloorMist").material.get_shader_parameter("frame_position"),"Independent clip phases")
	a.enabled = false
	var t: float = a.clock
	a._process(1.0)
	check(a.clock == t and not a.visible,"Disabled clips freeze and hide")
	a.enabled = true
	a.style = a.style.duplicate(true)
	a.style.approved_dust_clip = null
	a.style.approved_led_clip = null
	a.style.approved_arc_clip = null
	a.style.approved_mist_clip = null
	a.clock = a.style.dust_period-1.6; a.refresh(); a._process(0.0)
	check(a.get_node("CeilingDust").emitting and a.get_node("LightAccent").intensity > 0.0,"Removing clip restores native effects")
	# Inspector changes can arrive between the throttled profile polls.
	a._poll = 0.0
	a.style.approved_dust_clip = load("res://assets/vfx/environment/approved_flow/falling_dust.tres")
	a.style.approved_mist_clip = load("res://assets/vfx/environment/approved_flow/ground_mist.tres")
	a._process(0.01)
	check(a.get_node("CeilingDust").material is ShaderMaterial and not a.get_node("CeilingDust").emitting,"Live native-to-video edit binds sampler before playback")
	check(a.get_node("FloorMist").material.shader == a.style.approved_mist_clip.SHADER,"Live mist edit binds approved shader immediately")
	check(a.get_node("AirDraft").amount == 24 and is_equal_approx(a.get_node("AirDraft").process_material.scale_max,0.34),"Unselected wind retains current settings")
	var lab = load("res://scenes/vfx/environment/lab_atmosphere.tscn").instantiate()
	lab.style = lab.style.duplicate(true)
	lab.style.approved_shafts_clip = load("res://assets/vfx/environment/approved_flow/light_shafts.tres")
	lab.style.approved_led_clip = load("res://assets/vfx/environment/approved_flow/led_glow.tres")
	lab.style.approved_mist_clip = load("res://assets/vfx/environment/approved_flow/ground_mist.tres")
	world.add_child(lab); lab.set_process(false)
	check(lab.style.approved_shafts_clip != null and not lab.get_node("BeamDust").emitting,"Approved shaft clip already includes dust")
	check(not lab.get_node("LEDSpill").visible,"Avoid doubling selected LED glow")
	check(lab.get_node("VentSteam").process_material.scale_max <= 0.65 and lab.style.steam_gain <= 0.2 and is_equal_approx(lab.get_node("Water").puddle_width,170.0),"Boss feedback: compact faint steam; existing water dimensions retained")
	lab.style = lab.style.duplicate(true)
	lab.style.approved_mist_clip = null
	lab.style.approved_shafts_clip = null
	lab.refresh()
	lab._poll = 0.0
	lab.style.approved_mist_clip = load("res://assets/vfx/environment/approved_flow/ground_mist.tres")
	lab.style.approved_shafts_clip = load("res://assets/vfx/environment/approved_flow/light_shafts.tres")
	lab._process(0.01)
	check(lab.get_node("LightShafts").material.shader == lab.style.approved_shafts_clip.SHADER and not lab.get_node("BeamDust").emitting,"Live lab clip assignments bind before playback and stop duplicate dust")
	world.queue_free()
	await process_frame
	await process_frame
	if failures == 0: print("PASS: five approved alpha clips, bounded frames, independent phases, fallback, no new props, unchanged wind/steam/water")
	quit(1 if failures else 0)

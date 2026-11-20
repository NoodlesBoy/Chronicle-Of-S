extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func run() -> void:
	var path := "res://scenes/vfx/environment/ground_response.gd"
	if not ResourceLoader.exists(path):
		push_error("Need reactive pooled ground wisps and actual floor-mist displacement")
		quit(1); return
	var world := Node2D.new()
	root.add_child(world); current_scene = world
	var floor := MeshInstance2D.new()
	floor.name = "FloorMist"
	var quad := QuadMesh.new(); quad.size = Vector2(400,64); floor.mesh = quad
	var ink := ShaderMaterial.new(); ink.shader = load("res://scenes/vfx/environment/lab_mist.gdshader"); floor.material = ink
	world.add_child(floor)
	var fx = load(path).new(); world.add_child(fx); fx.set_process(false)
	fx.bind_room(world)
	fx.emit_wake(Vector2(60,0),1.0)
	fx._process(0.08)
	check(fx.active_wisps() == 2,"Ground impact pushes two asymmetric tapered wisps")
	var stamp: Vector4 = floor.material.get_shader_parameter("wake_a")
	check(absf(stamp.x-0.65) < 0.001 and stamp.w > 0.0,"Actual mist shader receives mesh-local impulse")
	for i in 10: fx.emit_wake(Vector2(i*6,0),1.0)
	check(fx.active_wisps() <= 8 and fx.impulses.size() <= 3,"Bounded pools under repeated dash/landing")
	var replacement := ShaderMaterial.new(); replacement.shader = ink.shader
	var old_owned: ShaderMaterial = floor.material
	floor.material = replacement
	fx._process(0.02)
	check(floor.material.get_shader_parameter("wake_a").w > 0.0,"Live material replacement keeps current wake")
	check(old_owned.get_shader_parameter("wake_a").w == 0.0,"Old detached shader does not retain a stale hole")
	fx.set_process(true)
	var age: float = fx.impulses[0].age
	paused = true; await process_frame; await process_frame
	check(fx.impulses[0].age == age,"Ground response pauses")
	paused = false; fx.set_process(false)
	fx._process(1.3)
	check(fx.active_wisps() == 0 and fx.impulses.is_empty(),"All local wisps and holes expire")
	fx.emit_wake(Vector2.ZERO,1.0); fx._process(0.02); fx.reset_response()
	check(fx.active_wisps() == 0 and floor.material.get_shader_parameter("wake_a").w == 0.0,"Room/death reset clears visuals immediately")
	var actor = load("res://scenes/actors/sam/sam.tscn").instantiate()
	world.add_child(actor); actor.set_physics_process(false); actor.combat.set_physics_process(false)
	var movement = load("res://scenes/vfx/particles/movement_particles.gd").new()
	movement.actor_path = actor.get_path(); movement.ambient_enabled = false
	world.add_child(movement); movement.set_physics_process(false)
	check(movement.has_node("GroundResponse"),"Actual movement VFX owns the ground response")
	if movement.has_node("GroundResponse"):
		var ground = movement.get_node("GroundResponse")
		ground.emit_wake(Vector2.ZERO,1.0); actor.respawned.emit()
		check(ground.active_wisps() == 0,"Short respawn signal clears a wake even without a large teleport")
		ground.emit_wake(Vector2.ZERO,1.0); actor.is_dead = true; movement._physics_process(0.016)
		check(ground.active_wisps() == 0,"Real actor death clears ground wake")
		actor.is_dead = false
		movement._update_ghosts(0.04,true)
		actor.respawn_position = Vector2(800,0)
		actor.respawn(false)
		movement._physics_process(0.016)
		check(movement._ghost_pool.all(func(g): return not g.visible),"Actual nonfatal respawn cannot leave the previous dash ghosts behind")
	var second_holder := Node2D.new(); world.add_child(second_holder)
	var second := MeshInstance2D.new(); second.name = "FloorMist"; second.mesh = quad
	second.position = Vector2(500,0); second_holder.add_child(second)
	var shared := ShaderMaterial.new(); shared.shader = ink.shader
	shared.set_shader_parameter("wake_a",Vector4.ZERO)
	floor.material = shared; second.material = shared
	fx.bind_room(world); fx.emit_wake(Vector2.ZERO,1.0); fx._process(0.02)
	check(floor.material != second.material,"Two floor meshes must own independent copies of one shared replacement")
	check(shared.get_shader_parameter("wake_a").w == 0.0,"A shared source also used by unrelated clips cannot receive floor wake uniforms")
	world.queue_free(); await process_frame; await process_frame
	if failures == 0: print("PASS: local mist displacement, paired finite wisps, caps, replaced materials, pause and reset")
	quit(1 if failures else 0)

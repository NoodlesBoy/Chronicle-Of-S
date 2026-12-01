extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func frames(n: int) -> void:
	for i in n: await physics_frame
func all_impacts_hidden(feedback: Node) -> bool:
	for burst in feedback._impact_pool:
		if is_instance_valid(burst) and burst.visible: return false
	return true
func run() -> void:
	var gm = root.get_node("GameManager"); gm.has_crowbar = true
	for key in ["s1_color_unlocked","s1_intro_shown","r02_checkpoint_intro_shown","r03_entry_intro_shown"]: gm.set_meta(key,true)
	set_meta("opening_start_room","Hanoi_R01")
	var game = load("res://scenes/main/main.tscn").instantiate(); root.add_child(game); current_scene = game
	for i in 4: await process_frame
	game.current_room.queue_free(); game.current_room = null
	await process_frame
	var p = game.player; var c = p.combat; var feedback = c.get_node("HitFeedback")
	var movement = game.get_node("ParticlePrototype")
	var floor_body := StaticBody2D.new(); var col := CollisionShape2D.new(); var rect := RectangleShape2D.new()
	rect.size = Vector2(2000,40); col.shape = rect; floor_body.add_child(col)
	floor_body.position = Vector2(100000,100100); game.add_child(floor_body)
	p.global_position = Vector2(100000,100024.375); p.fall_reset_y = 200000; p.velocity = Vector2.ZERO; p.reset_physics_interpolation()
	await frames(20)
	check(p.is_on_floor(),"Real actor settles on fixture floor")
	var enemy = load("res://scenes/monster/patrol_bot.tscn").instantiate()
	enemy.contact_damage = 0; game.add_child(enemy); enemy.set_physics_process(false); enemy._hits_remaining = 100
	enemy.global_position = p.global_position+Vector2(700,40)
	var serial: int = feedback._hit_serial
	c.start_attack()
	check(c.slash._active_stroke.age < 0.0 and not c.slash._active_stroke.visible,"Slash waits through real attack startup")
	await create_timer(0.35,true,false,true).timeout
	check(feedback._hit_serial == serial and all_impacts_hidden(feedback),"A real whiff cannot emit hit feedback")
	c.reset_combat(); p.facing = -1.0
	enemy.global_position = p.global_position+Vector2(-45,0)
	await frames(2)
	c.start_attack()
	check(c.direction == Vector2.LEFT and c.slash._active_stroke.scale.y < 0.0,"Real left attack mirrors presentation with the hit direction")
	await create_timer(0.18,true,false,true).timeout
	check(enemy._hits_remaining == 99 and feedback._hit_serial == serial+1,"V1.5 accepted contact hits PatrolBot and creates exactly one hit feedback (hits=%d serial=%d->%d)" % [enemy._hits_remaining, serial, feedback._hit_serial])
	c.reset_combat(); enemy._hits_remaining = 0
	serial = feedback._hit_serial
	c.start_attack(); await create_timer(0.28,true,false,true).timeout
	check(feedback._hit_serial == serial,"A real receiver rejecting damage cannot emit contact feedback")
	c.reset_combat()
	# Reproduce a discontinuity during active presentation, without changing combat outcomes.
	feedback._spawn_impact(p.global_position,Vector2.RIGHT,72,1,false,0)
	feedback._flash_enemy(enemy)
	var visual: CanvasItem = enemy.get_node("WalkingSprite")
	var previous: Material = feedback._flashes[0].previous
	Engine.time_scale = 0.75; feedback._hit_stop(0.1)
	p.respawn_position = p.get_parent().to_local(p.global_position)
	p.respawn(false)
	check(all_impacts_hidden(feedback) and feedback._flashes.is_empty(),"Respawn immediately clears active contact and flash")
	check(not feedback._frozen and is_equal_approx(Engine.time_scale,0.75) and visual.material == previous,"Respawn releases owned hit-stop and restores the prior material")
	# A different slow-motion owner must retain its time scale during cleanup.
	feedback._hit_stop(0.1); Engine.time_scale = 0.4
	p.respawn(false)
	check(is_equal_approx(Engine.time_scale,0.4),"Lifecycle cleanup cannot overwrite another system's slow motion")
	Engine.time_scale = 1.0
	feedback._spawn_impact(p.global_position,Vector2.RIGHT,72,1,false,1)
	game.load_room("Hanoi_R02")
	check(all_impacts_hidden(feedback),"Actual room load clears world-space old contact effects immediately")
	feedback._spawn_impact(p.global_position,Vector2.RIGHT,72,1,false,2)
	gm.play_sfx("heal")
	game.load_room("Hanoi_R02")
	check(all_impacts_hidden(feedback),"Same-room reload also clears contact effects")
	check(gm.get_node("GameAudio").voices.all(func(v): return not v.playing),"Same-room reload clears old one-shots while keeping zone music")
	game.queue_free(); await process_frame; await process_frame
	Engine.time_scale = 1.0
	if failures == 0: print("PASS: real whiff/contact/rejection, startup/mirroring, respawn/room/reload contact cleanup, audio cleanup and time-scale ownership")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

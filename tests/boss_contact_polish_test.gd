extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func run() -> void:
	var helper = load("res://scenes/vfx/boss_feedback.gd")
	if not helper.has_method("capture_contact"):
		check(false,"Boss contact needs an accepted HP snapshot and surface payload")
		await preload("res://tests/vfx_test_cleanup.gd").finish(self,1); return
	var world := Node2D.new(); root.add_child(world); current_scene = world
	var boss = load("res://scenes/levels/hanoi_research/neo_hornet_boss.gd").new()
	world.add_child(boss); boss.set_physics_process(false); boss.ai_enabled = true
	boss.global_position = Vector2(25000,31000)
	var hurtbox = boss.get_node("Hurtbox"); var observer = boss.get_node("BossVFX")
	for step in ["ATTACK1","ATTACK2","ATTACK3"]:
		boss._enter_state(boss.State.IDLE_RECOVER)
		var snapshot: Dictionary = helper.capture_contact(hurtbox)
		check(not snapshot.is_empty(),"Actual boss receiver is found")
		var point: Vector2 = boss.global_position+Vector2(-18,-50)
		boss.receive_hit(1,Vector2.RIGHT,point)
		helper.confirm_contact(snapshot,hurtbox,Vector2.RIGHT,point,step)
		check(observer.last_contact != null,"Accepted loss produces richer contact")
		var fx = observer.last_contact
		check(fx.kind == "boss_contact" and fx.attack_step == int(step.right(1)),"Combo retains its real attack step")
		check(fx.global_position.x < boss.get_node("Hurtbox/CollisionShape2D").global_position.x,"Contact is on attacker-facing armor surface")
		var serial: int = observer.counts.boss_contact
		helper.confirm_contact(snapshot,hurtbox,Vector2.RIGHT,point,step)
		check(observer.counts.boss_contact == serial,"One damage snapshot cannot replay a flash")
		var previous: Vector2 = fx.global_position
		boss.global_position += Vector2(8,0); fx._process(0.01)
		check(fx.global_position.distance_to(previous+Vector2(8,0)) < 0.1,"Short armor afterglow follows the actual boss")
		boss.global_position += Vector2(1000,0); fx._process(0.01)
		check(fx.is_queued_for_deletion(),"Teleport cancels the attached contact")
		await process_frame
	var before: int = observer.counts.boss_contact
	boss._enter_state(boss.State.COUNTER_STANCE)
	var blocked: Dictionary = helper.capture_contact(hurtbox)
	boss.receive_hit(2,Vector2.RIGHT,boss.global_position)
	helper.confirm_contact(blocked,hurtbox,Vector2.RIGHT,boss.global_position,"ATTACK3")
	check(observer.counts.boss_contact == before,"Counter without HP loss never creates armor damage")
	var profile = load("res://assets/vfx/world/polished_world.tres")
	var old: float = profile.boss_hit_gain; profile.boss_hit_gain = 0.0
	boss._enter_state(boss.State.IDLE_RECOVER)
	var muted: Dictionary = helper.capture_contact(hurtbox)
	boss.receive_hit(1,Vector2.LEFT,boss.global_position)
	helper.confirm_contact(muted,hurtbox,Vector2.LEFT,boss.global_position,"ATTACK2")
	check(observer.counts.boss_contact == before,"Hit gain zero mutes the richer presentation")
	profile.boss_hit_gain = old
	# A recent projectile cue belongs to its own loss, even if the next melee kills.
	boss.health = 2; observer._process(0.01)
	boss.receive_hit(1,Vector2.RIGHT,boss.global_position); observer._process(0.01)
	var projectile = observer._last_hit
	var lethal: Dictionary = helper.capture_contact(hurtbox)
	boss.receive_hit(1,Vector2.RIGHT,boss.global_position)
	helper.confirm_contact(lethal,hurtbox,Vector2.RIGHT,boss.global_position,"ATTACK3")
	check(observer.last_contact != projectile and projectile.kind == "boss_hit","Lethal melee cannot recycle a previous projectile contact")
	var gm = root.get_node("GameManager")
	gm.defeated_bosses.erase("mini_boss_1"); gm.set_meta("mini_boss_1",false)
	var mini = load("res://scenes/levels/mini_boss_1/mini_boss_1.tscn").instantiate()
	world.add_child(mini); mini.set_physics_process(false); mini.set_process(false)
	for drone in mini.drones: drone.set_physics_process(false)
	var drone = mini.drones[2]; var drone_box = drone.get_node("Hurtbox")
	var actual: Dictionary = helper.capture_contact(drone_box)
	drone.receive_hit(1,Vector2.UP,drone.global_position)
	helper.confirm_contact(actual,drone_box,Vector2.UP,drone.global_position,"ATTACK2")
	var mini_feedback = mini.get_node("BossVFX")
	check(mini_feedback.last_contact != null and mini_feedback.last_contact.global_position.distance_to(drone.global_position) < 100.0,"Contact follows the actual damaged drone, not the first drone")
	gm.set_meta("boss_iphone6_defeated",false); gm.set_meta("boss_iphone6_intro_done",true)
	var phone = load("res://scenes/levels/danang_coastal/boss/boss_iphone6.tscn").instantiate()
	world.add_child(phone); phone.set_physics_process(false)
	phone.current_phase = phone.Phase.PHASE2_COUPLE; phone.barrier_active = true
	var phone_box = phone.get_node("Hurtbox")
	var shield: Dictionary = helper.capture_contact(phone_box)
	phone_box.receive_hit(3,Vector2.LEFT,phone.global_position)
	helper.confirm_contact(shield,phone_box,Vector2.LEFT,phone.global_position,"ATTACK3")
	check(phone.get_node("BossVFX").counts.boss_contact == 0,"iPhone true-return shield never displays armor damage")
	var sam = load("res://scenes/actors/sam/sam.tscn").instantiate()
	world.add_child(sam); sam.set_physics_process(false); sam.combat.set_physics_process(false)
	phone.current_phase = phone.Phase.PHASE1_SLIDE
	var real_hit: Dictionary = helper.capture_contact(phone_box)
	phone_box.receive_hit(3,Vector2.RIGHT,phone.global_position)
	helper.confirm_contact(real_hit,phone_box,Vector2.RIGHT,phone.global_position,"ATTACK3")
	var feedback = sam.combat.get_node("HitFeedback")
	sam.combat.current_state_name = "ATTACK3"
	feedback._on_hit_confirmed(phone_box,Vector2.RIGHT)
	check(feedback._impact_pool.all(func(fx): return not fx.visible),"Boss armor detail replaces the old pooled starburst")
	check(feedback._hit_serial == 1,"Boss hit still retains normal feedback event accounting")
	feedback.reset_feedback()
	world.queue_free(); await process_frame
	check(get_nodes_in_group("interaction_vfx").is_empty(),"Room deletion removes finite contact and afterglow")
	if failures == 0: print("PASS: real boss loss, surface placement, combo, replay guards, movement, teleport, counter and mute")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,0 if failures == 0 else 1)

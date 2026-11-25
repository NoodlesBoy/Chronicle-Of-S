extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; push_error(message)
func run() -> void:
	var world := Node2D.new(); root.add_child(world); current_scene = world
	var gm = root.get_node("GameManager"); gm.defeated_bosses.clear()
	gm.set_meta("boss_iphone6_defeated",false); gm.set_meta("boss_iphone6_intro_done",false)
	var neo = load("res://scenes/levels/hanoi_research/neo_hornet_boss.gd").new()
	world.add_child(neo); neo.set_physics_process(false)
	var feedback = neo.get_node("BossVFX"); var fx = neo.get_node("CombatVFX")
	neo.ai_enabled = false; neo._enter_state(neo.State.GROUND_DASH_WINDUP)
	fx._process(0.016); check(not fx.windup,"Inactive Neo does not warn")
	neo.ai_enabled = true; fx._process(0.016)
	check(fx.windup and fx.progress < 0.01,"Neo reads actual windup entry")
	var timer: float = neo._state_timer
	neo._state_timer = timer*0.5; fx._process(0.016)
	check(fx.progress > 0.49 and fx.progress < 0.51,"Actual remaining timer drives convergence")
	check(is_equal_approx(neo._state_timer,timer*0.5),"VFX never advances AI time")
	neo._enter_state(neo.State.GROUND_DASH_ACTIVE); fx._process(0.016); fx._process(0.016)
	check(fx.counts.attack == 1,"One Neo release per attack entry")
	neo._enter_state(neo.State.COUNTER_STANCE)
	var health: int = neo.health
	neo.receive_hit(3,Vector2.RIGHT,neo.global_position); feedback._process(0.016)
	check(neo.health == health and feedback.counts.boss_hit == 0,"Counter acceptance without health loss has no damage flash")
	neo._enter_state(neo.State.IDLE_RECOVER); neo.receive_hit(1,Vector2.RIGHT,neo.global_position); feedback._process(0.016)
	check(feedback.counts.boss_hit == 1,"Actual Neo damage flashes once")
	neo.queue_free(); await process_frame
	var phone = load("res://scenes/levels/danang_coastal/boss/boss_iphone6.tscn").instantiate()
	world.add_child(phone); phone.set_physics_process(false)
	fx = phone.get_node("CombatVFX"); feedback = phone.get_node("BossVFX")
	fx._process(0.016); check(not fx.windup,"Intro stays silent")
	phone._intro_active = false; phone.current_phase = phone.Phase.PHASE1_SLIDE
	phone.sub_state = 0; phone.state_timer = 0.5
	feedback._process(0.016); fx._process(0.016)
	check(feedback.counts.boss_phase == 0,"First playable phase is not a false escalation")
	check(fx.windup,"Phone telegraphs its real slide")
	phone.sub_state = 1; fx._process(0.016); fx._process(0.016)
	check(fx.active and fx.counts.attack == 1,"Phone release is deduplicated")
	phone.current_phase = phone.Phase.PHASE2_COUPLE; phone.barrier_active = true
	phone.is_charging_big = true; phone.stunned_timer = 2.0
	fx._process(0.016); check(not fx.windup,"Stunned phone cannot advertise a cancelled charge")
	phone.stunned_timer = 0; var hp: float = phone.current_hp
	phone.take_hit(2,Vector2.RIGHT); feedback._process(0.016)
	check(phone.current_hp == hp and feedback.counts.boss_hit == 0,"Shield block has no accepted-damage flash")
	phone.queue_free(); await process_frame
	var m8 = load("res://scenes/actors/m8/m8.tscn").instantiate()
	world.add_child(m8); m8.set_physics_process(false); m8.set_process(false)
	m8.ai_enabled = true; fx = m8.get_node("CombatVFX")
	m8._enter_state(m8.State.P1_SLAM_WINDUP,0.6); fx._process(0.016)
	check(fx.windup,"Retained M8 prefab telegraphs")
	m8._enter_state(m8.State.P1_SLAM_IMPACT,0.2); fx._process(0.016)
	check(fx.active and fx.counts.attack == 1,"Retained M8 impact cue")
	m8.queue_free(); await process_frame
	gm.defeated_bosses.erase("r03_htc_one_m7")
	var m7 = load("res://scenes/levels/m7_boss/m7_boss_room.tscn").instantiate()
	world.add_child(m7); m7.set_physics_process(false); m7.set_process(false)
	m7._sam.set_physics_process(false); m7._intro_playing = false
	fx = m7.get_node("CombatVFX"); m7._enter(m7.Stage.CHARGE,0.7); fx._process(0.016)
	check(fx.windup and fx.anchor().distance_to(m7._boss.global_position) < 110,"M7 cues anchor on boss, not controller origin")
	m7._enter(m7.Stage.ACTIVE,0.4); fx._process(0.016)
	check(fx.counts.attack == 1,"M7 actual stage releases one cue")
	check(get_nodes_in_group("interaction_vfx").back().get_parent() == m7,"Controller-boss release is owned by current room")
	m7.queue_free(); await process_frame
	var drone = load("res://scenes/levels/mini_boss_1/mini_boss_1_drone.tscn").instantiate()
	world.add_child(drone); drone.set_physics_process(false); fx = drone.get_node("CombatVFX")
	var target := CharacterBody2D.new(); world.add_child(target); drone._player = target
	drone.begin_charge(); fx._process(0.016); check(fx.windup,"Mini boss drones warn individually")
	drone._set_state(drone.State.FIRE,0.17); fx._process(0.016); check(fx.counts.attack == 1,"Mini drone release")
	drone.deactivate_defeated(); fx._process(0.016)
	check(not fx.active and not fx.windup and fx._trail.is_empty(),"Saved / defeated drone has no lingering cues")
	drone.queue_free(); await process_frame
	if failures == 0: print("PASS: five boss adapters, real state timing, blocked hits, intro, stun and defeated suppression")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,0 if failures == 0 else 1)

extends Node2D
## VFX for R05's existing surfaces. All combat cues observe the boss and authored geometry.

const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const RELAY := preload("res://scenes/vfx/neo/neo_arena_relay.gdshader")
const COLD := Color("#61cafe")
const HOT := Color("#f578b5")
const LOCK := Color("#f59886")
const CITY := Color("#9affdb")
const STEEL_DEPTH := 50.0

enum Act { OFF, LOCKING, DUEL, SPARED, EXIT }

var _boss: NeoHornetBoss
var _sam: CharacterBody2D
var _panels: Array[ShaderMaterial] = []
var _floor_y := 0.0
var _gain := 1.0
var _act := Act.OFF
var _age := 0.0
var _clock := 0.0
var _phase := 1
var _phase_mix := 0.0
var _phase_age := 2.0
var _phase_x := 0.0
var _focus := Vector2.ZERO
var _gate_x := 0.0
var _city_x := 0.0
var _pen_recent := Vector2.ZERO
var _pen_seen := false
var _paused_after_death := false
var _ambient := 0.0
var _last_state := -1
var _contact := Vector4.ZERO
var _contact_ink := COLD
var _barb_charge := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 1
	set_process(false)

func bind(boss: NeoHornetBoss, floor: Node2D, ceiling: Node2D, actor: CharacterBody2D, gain: float) -> void:
	_boss = boss
	_sam = actor
	_gain = gain
	if not is_instance_valid(floor) or not is_instance_valid(ceiling) or gain <= 0.0:
		return
	var deck := _bounds(floor)
	var roof := _bounds(ceiling)
	if not deck.has_area() or not roof.has_area() or roof.end.y >= deck.position.y:
		return
	_floor_y = deck.position.y
	_make_surface(Rect2(deck.position, Vector2(deck.size.x, minf(deck.size.y, STEEL_DEPTH))), 0, 0)
	var roof_depth := minf(roof.size.y, STEEL_DEPTH)
	_make_surface(Rect2(roof.position.x, roof.end.y - roof_depth, roof.size.x, roof_depth), 1, 0)
	_make_surface(Rect2(deck.position.x, roof.end.y, deck.size.x, deck.position.y - roof.end.y), 2, -11)
	if is_instance_valid(_sam) and _sam.has_signal("respawned"):
		_sam.connect("respawned", _reset_visual_tails)
	hide()

func _bounds(terrain: Node2D) -> Rect2:
	var polygon: PackedVector2Array = terrain.get("polygon")
	if polygon.size() < 3:
		return Rect2()
	var result := Rect2(to_local(terrain.to_global(polygon[0])), Vector2.ZERO)
	for point in polygon:
		result = result.expand(to_local(terrain.to_global(point)))
	return result

func _make_surface(area: Rect2, surface: int, depth_z: int) -> void:
	var rectangle := ColorRect.new()
	rectangle.position = area.position
	rectangle.size = area.size
	rectangle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rectangle.z_as_relative = false
	rectangle.z_index = depth_z
	var ink := ShaderMaterial.new()
	ink.shader = RELAY
	ink.set_shader_parameter("grain", ART.noise_multi())
	ink.set_shader_parameter("surface", surface)
	ink.set_shader_parameter("horizontal_span", Vector2(area.position.x, area.size.x))
	rectangle.material = ink
	_panels.append(ink)
	add_child(rectangle)

func lock_at(world_point: Vector2) -> void:
	_gate_x = to_local(world_point).x
	_set_act(Act.LOCKING)

func begin_duel() -> void:
	_reset_visual_tails()
	_set_act(Act.DUEL)

func spare_at(world_point: Vector2) -> void:
	_focus = to_local(world_point)
	_contact = Vector4.ZERO
	_pen_seen = false
	_barb_charge = 0.0
	_set_act(Act.SPARED)

func release_exit(gate: Vector2, portal: Vector2) -> void:
	_gate_x = to_local(gate).x
	_city_x = to_local(portal).x
	_set_act(Act.EXIT)

func _set_act(next: Act) -> void:
	if _panels.is_empty():
		return
	_act = next
	_age = 0.0
	visible = true
	set_process(true)
	queue_redraw()

func _reset_visual_tails() -> void:
	_contact = Vector4.ZERO
	_pen_seen = false
	_last_state = -1
	_barb_charge = 0.0
	_phase_age = 2.0
	_ambient = 0.0
	_paused_after_death = false
	if is_instance_valid(_boss):
		_phase = _boss.current_phase
		_phase_mix = 1.0 if _phase == 2 else 0.0

func _process(dt: float) -> void:
	# The existing surrender dialogue pauses the play field. Its soft local fade finishes underneath it.
	if get_tree().paused and _act != Act.SPARED:
		return
	if _act == Act.DUEL and is_instance_valid(_sam) and bool(_sam.get("is_dead")):
		if not _paused_after_death:
			_reset_visual_tails()
			_paused_after_death = true
		hide()
		return
	if not visible:
		show()
	_age += dt
	_clock += dt
	if _act == Act.DUEL:
		_update_combat(dt)
	var strength := _ambient
	var sweep := Vector4.ZERO
	var room_ink := COLD.lerp(HOT, _phase_mix)
	var pulse_ink := room_ink
	match _act:
		Act.LOCKING:
			var power := smoothstep(0.16, 0.28, _age) * (1.0 - smoothstep(0.48, 0.79, _age))
			sweep = Vector4(_gate_x, maxf(0.0, _age - 0.19) * 2070.0, power * 0.68, 1.0)
			pulse_ink = LOCK
			strength = 0.15 * minf(_age * 4.0, 1.0)
		Act.DUEL:
			var pulse := smoothstep(0.025, 0.14, _phase_age) * (1.0 - smoothstep(0.50, 1.29, _phase_age))
			sweep = Vector4(_phase_x, maxf(0.0, _phase_age - 0.055) * 1350.0, pulse * 0.83, 0.0)
		Act.SPARED:
			strength = 0.32 * (1.0 - smoothstep(0.03, 0.62, _age))
			var power := 1.0 - smoothstep(0.04, 0.86, _age)
			sweep = Vector4(_focus.x, _age * 940.0, power * 0.61, 0.0)
			pulse_ink = COLD.lerp(Color.WHITE, 0.44)
			if _age >= 0.86:
				hide()
				set_process(false)
		Act.EXIT:
			var direction := signf(_city_x - _gate_x)
			var start := _gate_x - direction * 254.0
			var power := 1.0 - smoothstep(0.42, 1.16, _age)
			var distance := clampf(_age / 0.68, 0.0, 1.0) * absf(start - _city_x)
			sweep = Vector4(start, distance, power * 0.66, direction)
			pulse_ink = CITY
			strength = 0.08 * power
			if _age >= 1.18:
				hide()
				set_process(false)
	for ink in _panels:
		ink.set_shader_parameter("idle_power", strength * _gain)
		ink.set_shader_parameter("clock", _clock)
		ink.set_shader_parameter("room_light", room_ink)
		ink.set_shader_parameter("pulse_light", pulse_ink)
		ink.set_shader_parameter("sweep", Vector4(sweep.x, sweep.y, sweep.z * _gain, sweep.w))
		ink.set_shader_parameter("contact", Vector4(_contact.x, _contact.y, _contact.z * _gain, _contact.w))
		ink.set_shader_parameter("contact_light", _contact_ink)
	queue_redraw()

func _update_combat(dt: float) -> void:
	if not is_instance_valid(_boss) or not _boss.ai_enabled or _boss.health <= 0:
		return
	if _boss.current_phase != _phase:
		_phase = _boss.current_phase
		_phase_age = 0.0
		_phase_x = to_local(_boss.global_position).x
	_phase_age += dt
	_phase_mix = move_toward(_phase_mix, 1.0 if _phase == 2 else 0.0, dt * 1.8)
	var state := _boss.state
	var action := _boss.ai_enabled and state not in [
		NeoHornetBoss.State.IDLE_RECOVER, NeoHornetBoss.State.REPOSITION_RUN, NeoHornetBoss.State.STAGGER]
	var target := lerpf(0.48, 0.67, _phase_mix) * (0.48 if action else 1.0)
	_ambient = move_toward(_ambient, target, dt * (3.8 if action else 1.25))
	_contact.z = move_toward(_contact.z, 0.0, dt * 2.25)
	_barb_charge = move_toward(_barb_charge, 0.0, dt * 2.4)
	var body := to_local(_boss.global_position)
	if _boss._pen_active:
		var pen := to_local(_boss._pen_pos)
		if not _pen_seen:
			_pen_recent = pen
		var recalling := state == NeoHornetBoss.State.THROW_RETURN
		var ink := LOCK if recalling else COLD
		var reflection := pen.lerp(_pen_recent, 0.32)
		_contact = Vector4(reflection.x, 79.0 + absf(pen.x - _pen_recent.x) * 1.1,
			0.55 * _floor_proximity(pen.y), 0.08)
		_contact_ink = ink
		_pen_recent = pen
	elif state == NeoHornetBoss.State.GROUND_DASH_ACTIVE:
		var trail_x := body.x - _boss.facing * 52.0
		_contact = Vector4(trail_x, 127.0, 0.52 * _floor_proximity(body.y), 0.04)
		_contact_ink = COLD if _phase == 1 else HOT
	elif state == NeoHornetBoss.State.AIR_DIVE_LAND and state != _last_state and _boss._dive_landed:
		_contact = Vector4(to_local(_boss._dive_impact).x, 148.0, 0.88, 0.04)
		_contact_ink = HOT
	elif state == NeoHornetBoss.State.STORM_ACTIVE:
		var distance := absf(_floor_y - (body.y - 52.0))
		var reach := sqrt(maxf(0.0, pow(NeoHornetBoss.STORM_RADIUS, 2.0) - distance * distance))
		_contact = Vector4(body.x, lerpf(81.0, maxf(reach, 81.0), 0.75),
			lerpf(0.27, 0.65, reach / NeoHornetBoss.STORM_RADIUS), 0.09)
		_contact_ink = HOT
	if state == NeoHornetBoss.State.BARB_DEPLOY and state != _last_state:
		_barb_charge = 1.0
	_pen_seen = _boss._pen_active
	_last_state = state

func _floor_proximity(y: float) -> float:
	return 1.0 - smoothstep(24.0, 290.0, absf(_floor_y - y))

func _draw() -> void:
	if _act == Act.SPARED and _age < 0.7:
		var flash := 1.0 - smoothstep(0.025, 0.20, _age)
		var breath := 1.0 - smoothstep(0.11, 0.70, _age)
		var armor := _focus - Vector2(0.0, 49.0)
		ART.draw_optical_flare(self, armor, Vector2(196.0 - _age * 79.0, 33.0),
			-0.08, Color("#ebfaff"), flash * 0.79 * _gain)
		ART.draw_soft_light(self, armor, Vector2(156.0, 111.0), COLD, breath * 0.41 * _gain)
		var floor_contact := Vector2(armor.x, _floor_y - 2.0)
		ART.draw_soft_light(self, floor_contact, Vector2(168.0 + _age * 196.0, 29.0),
			COLD, breath * 0.56 * _gain)
		var fall := smoothstep(0.05, 0.53, _age)
		for shard in range(6):
			var bias := float(shard) - 2.5
			var angle := 1.03 + bias * 0.22
			var point := armor + Vector2(bias * (13.0 + fall * 25.0), -11.0 + fall * (19.0 + shard % 4 * 12.0))
			ART.draw_optical_flare(self, point, Vector2(42.0 - fall * 25.0, 13.0), angle,
				COLD.lightened(0.51), breath * fall * 0.64 * _gain)
	elif _act == Act.DUEL and _barb_charge > 0.0 and is_instance_valid(_boss):
		for trap in _boss._active_traps:
			if is_instance_valid(trap) and trap is Node2D:
				var center := to_local(trap.global_position)
				ART.draw_optical_flare(self, center, Vector2(43.0, 16.0), -0.23,
					HOT.lightened(0.53), _barb_charge * _barb_charge * 0.64 * _gain)

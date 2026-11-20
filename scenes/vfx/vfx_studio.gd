extends Node2D
## F6 visual workbench. Edit the two shared Resources in Local, then run again.
const FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")
const CUE := preload("res://scenes/vfx/transient_cue.gd")
const STROKE := preload("res://scenes/combat/nail/horizontal_slash.gd")
const IMPACT := preload("res://scenes/combat/nail/flow_impact.gd")
const SAM := preload("res://resources/characters/sam_frames.tres")
const WORLD := preload("res://assets/vfx/world/polished_world.tres")
@export var combat_style: Resource = preload("res://assets/vfx/sam/hollow_knight_style.tres")
@export var world_style: Resource = WORLD
@export_enum("Normal 1", "Normal 2", "Third", "Charged", "Air", "Counter") var attack := 2
@export var show_hit := true
@export var autoplay := true
@export_range(0.2, 1.5, 0.05) var playback_speed := 0.65
var _clock := 1.9
var _age := 0.0
var _stroke: MeshInstance2D
var _impact: MeshInstance2D
var _sam: AnimatedSprite2D
var _dash: GPUParticles2D
var _impact_pending := false

func _ready() -> void:
	_label("VFX STUDIO · CHRONICLES OF S", Vector2(35, 18), 27)
	_label("1–6: đổi đòn · H: trúng / hụt · Space: phát lại · F6 scene này để xem riêng", Vector2(35, 55), 16)
	_label("CHÉM · NÉT VẼ / NHỊP / TIA / AURA", Vector2(45, 105), 18)
	_label("BỤI CHÂN", Vector2(55, 435), 17)
	_label("DASH · TIA TỐC ĐỘ", Vector2(420, 435), 17)
	_label("THIẾT BỊ · LED / ĐIỆN", Vector2(845, 435), 17)
	_label("Local → root VFXStudio → Combat Style / World Style → mở resource và lưu → F6", Vector2(35, 670), 16)
	_sam = AnimatedSprite2D.new()
	_sam.sprite_frames = SAM
	_sam.animation = &"Attack"
	_sam.frame = 1
	_sam.position = Vector2(360, 282)
	_sam.texture_filter = TEXTURE_FILTER_NEAREST
	var sprite_ink := ShaderMaterial.new()
	sprite_ink.shader = load("res://scenes/actors/sam/sam_sprite.gdshader")
	sprite_ink.set_shader_parameter("clean_blade_trail",true)
	_sam.material = sprite_ink
	add_child(_sam)
	# A real flying PIC target makes contact rays easy to judge against a silhouette.
	var target = load("res://scenes/monster/patrol_eye.tscn").instantiate()
	target.position = Vector2(480, 282)
	target.contact_damage = 0
	add_child(target)
	target.set_physics_process(false)
	_stroke = MeshInstance2D.new()
	_stroke.set_script(STROKE)
	add_child(_stroke)
	_impact = MeshInstance2D.new()
	_impact.set_script(IMPACT)
	_impact.pooled = true
	_impact.init_resources()
	_impact.visible = false
	_impact.set_process(false)
	add_child(_impact)
	var motes := FACTORY.spawn(self, FACTORY.ambient_motes(Vector2(1120, 480)), Vector2(640, 350))
	motes.amount = maxi(1, world_style.near_motes)
	motes.emitting = world_style.near_motes > 0
	motes.process_material = motes.process_material.duplicate()
	motes.process_material.scale_min = minf(world_style.mote_scale.x,world_style.mote_scale.y)
	motes.process_material.scale_max = maxf(world_style.mote_scale.x,world_style.mote_scale.y)
	motes.process_material.initial_velocity_min = minf(world_style.mote_drift.x,world_style.mote_drift.y)
	motes.process_material.initial_velocity_max = maxf(world_style.mote_drift.x,world_style.mote_drift.y)
	motes.modulate.a = world_style.ambient_opacity * 0.4
	_dash = FACTORY.spawn(self, FACTORY.dash_trail(), Vector2(450, 565))
	_dash.modulate.a = world_style.dash_gain
	for entry in [["res://scenes/vfx/environment/cyber_led.tscn", Vector2(900, 565)], ["res://scenes/vfx/environment/cyber_arc.tscn", Vector2(1010, 500)]]:
		var fixture = load(entry[0]).instantiate()
		fixture.position = entry[1]
		add_child(fixture)
	queue_redraw()

func _label(text: String, at: Vector2, size: int) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", size)
	add_child(label)

func replay() -> void:
	_age = 0.0
	_clock = 0.0
	var style_name: String = ["CLEAN_FIRST", "SECOND", "THIRD", "CHARGED", "AIR", "COUNTER"][attack]
	var sweep: float = combat_style.normal_sweep
	if attack == 2: sweep = combat_style.heavy_sweep
	elif attack == 3: sweep = combat_style.charged_sweep
	elif attack == 5: sweep = combat_style.counter_sweep
	_stroke.begin(Vector2(365, 280), Vector2.RIGHT, attack == 1, style_name, sweep, 0.0, attack == 2)
	_impact.visible = false
	_impact_pending = show_hit
	var dust := FACTORY.dust_burst()
	dust.modulate.a *= world_style.dust_gain
	FACTORY.spawn(self, dust, Vector2(200, 585))
	FACTORY.spawn(self, FACTORY.interact_sparkle(), Vector2(1080, 550))
	CUE.spawn(self, Vector2(1080, 550), "checkpoint")
	CUE.spawn(self, Vector2(940, 540), "skill")
	CUE.spawn(self, Vector2(1190, 560), "death")

func _process(dt: float) -> void:
	var step := dt * playback_speed
	_clock += dt
	_age += step
	if autoplay and _clock >= 1.8: replay()
	_stroke.advance(step, Vector2(365, 280))
	if _impact_pending and _age >= 0.06:
		_impact_pending = false
		var rays := 3 if attack in [2,3,5] else (2 if attack == 1 else 1)
		_impact.setup(Vector2.RIGHT,88.0,rays,attack == 3,attack,combat_style)
		_impact.position = Vector2(480,280)
		_impact.set_process(false)
	if _impact.visible: _impact._process(step)
	_sam.frame = 0 if _age < 0.04 else (1 if _age < 0.10 else (2 if _age < 0.19 else 3))
	var phase := fmod(_clock, 1.8) / 1.8
	_dash.position = Vector2(450 + phase * 320.0, 565)
	_dash.emitting = phase < 0.65

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]:
			attack = int(event.keycode - KEY_1)
			replay()
		elif event.keycode == KEY_SPACE:
			replay()
		elif event.keycode == KEY_H:
			show_hit = not show_hit
			replay()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("09131f"))
	for rect in [Rect2(30, 90, 1220, 310), Rect2(30, 420, 340, 220), Rect2(390, 420, 410, 220), Rect2(820, 420, 430, 220)]:
		draw_rect(rect, Color("112333"))
		draw_line(rect.position + Vector2(15, rect.size.y - 40), rect.end - Vector2(15, 40), Color("477c85"), 1.0)

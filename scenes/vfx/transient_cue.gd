extends Node2D
## Small finite accent shared by equipment and cyborg shutdown; no gameplay state.
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
var kind := "death"
var age := 0.0
var lifetime := 0.65
var direction := Vector2.RIGHT
var gain := 1.0
var _snapshot: Sprite2D

static func spawn(parent: Node, at: Vector2, cue: String, aim := Vector2.RIGHT) -> Node2D:
	var fx := Node2D.new()
	fx.set_script(load("res://scenes/vfx/transient_cue.gd"))
	fx.kind = cue
	fx.direction = aim
	fx.name = "VFX_" + cue
	parent.add_child(fx)
	fx.global_position = at
	return fx

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("world_vfx_transients")
	z_index = 45
	if kind == "death":
		add_to_group("cyborg_shutdowns")
		gain = style.death_gain
	else:
		lifetime = 0.8
		gain = style.checkpoint_gain if kind == "checkpoint" else style.skill_gain

func take_snapshot(sprite: AnimatedSprite2D) -> void:
	_snapshot = Sprite2D.new()
	_snapshot.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	_snapshot.flip_h = sprite.flip_h
	_snapshot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_snapshot)
	_snapshot.global_transform = sprite.global_transform

func _process(dt: float) -> void:
	age += dt
	if age >= lifetime:
		queue_free()
		return
	if _snapshot != null:
		_snapshot.position += Vector2(direction.x * 24.0, 36.0 * age) * dt
		_snapshot.rotation += direction.x * dt * 1.3
		_snapshot.modulate = Color(0.45, 0.7, 0.78, (1.0 - smoothstep(0.0, 0.28, age)) * 0.7)
	queue_redraw()

func _glint(at: Vector2, axis: Vector2, size: float, tint: Color) -> void:
	draw_line(at-axis*size, at+axis*size, Color(tint,tint.a*0.10), 3.2, true)
	draw_line(at-axis*size, at+axis*size, tint, 0.7, true)

func _draw() -> void:
	if gain <= 0.0:
		return
	var t := clampf(age / lifetime, 0.0, 1.0)
	var fade := (1.0 - smoothstep(0.12, 1.0, t)) * gain
	if kind == "death":
		var core := exp(-age * 24.0) * gain
		var cy := Color(0.56, 0.96, 1.0, 1.0)
		VFX_ART.draw_soft_light(self, Vector2.ZERO, Vector2(96.0, 96.0), cy, core * 0.65)
		VFX_ART.draw_parry_star(self, Vector2.ZERO, lerpf(32.0, 74.0, t), age * 3.5, cy, core * 0.95)
		VFX_ART.draw_optical_flare(self, Vector2.ZERO, Vector2(90.0, 22.0), -0.18, cy, core * 0.85)
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, lerpf(10.0, 46.0, t), age * 2.2, cy, fade * 0.52)
		for i in style.metal_fragments:
			var velocity := Vector2(cos(i * 2.4) * 54.0 + direction.x * 22.0, -45.0 - float(i % 3) * 16.0)
			var at := velocity * age + Vector2(0, 100.0 * age * age)
			var axis := Vector2.RIGHT.rotated(age * (2.0 + float(i)) + float(i))
			var normal := axis.orthogonal()
			var sz := 2.8 * (1.0 - t * 0.55)
			draw_colored_polygon(PackedVector2Array([at - axis * sz, at + axis * sz, at + normal * 1.2]), Color(0.62, 0.84, 0.92, fade))
			if i < 3 and age < 0.24:
				var tip := at + Vector2(12.0, -8.0).rotated(float(i) * 2.1)
				VFX_ART.draw_lightning_arc(self, at, tip, 12.0, cy, fade * 0.78, int(age * 36.0) + i * 7, true)
	elif kind == "checkpoint":
		var gold := Color(1.0, 0.86, 0.44, 1.0)
		var cyan := Color(0.36, 0.98, 0.92, 1.0)
		var rise_h := lerpf(18.0, 92.0, smoothstep(0.0, 0.72, t))
		VFX_ART.draw_soft_light(self, Vector2(0.0, -rise_h * 0.35), Vector2(118.0, 130.0), gold, fade * 0.38)
		VFX_ART.draw_energy_beam(self, Vector2(0.0, 6.0), Vector2(0.0, -rise_h), 32.0 * (1.0 - t * 0.45), cyan, fade * 0.58)
		VFX_ART.draw_emp_ring(self, Vector2(0.0, 2.0), lerpf(16.0, 56.0, t), t * 2.6, gold, fade * 0.65)
		VFX_ART.draw_optical_flare(self, Vector2(0.0, -4.0), Vector2(92.0, 20.0), 0.0, gold, fade * 0.78)
		for i in 7:
			var seed_v := fmod(float(i) * 0.618034, 1.0)
			var rise := clampf((t - float(i % 3) * 0.06) / 0.85, 0.0, 1.0)
			var at := Vector2((seed_v - 0.5) * 48.0 + sin(t * 4.5 + float(i)) * 4.0, -rise * (34.0 + seed_v * 44.0))
			var mote_a := fade * sin(rise * PI) * 0.85
			VFX_ART.draw_parry_star(self, at, 14.0 + seed_v * 10.0, age * 4.0 + float(i), gold, mote_a)
	else:
		# Skill activation: converging energy ribbons + contracting EMP ring + core sunburst
		var cy := Color(0.38, 0.95, 1.0, 1.0)
		var core_col := Color(0.84, 1.0, 1.0, 1.0)
		VFX_ART.draw_soft_light(self, Vector2.ZERO, Vector2(128.0, 128.0), cy, fade * 0.46)
		VFX_ART.draw_emp_ring(self, Vector2.ZERO, lerpf(54.0, 10.0, smoothstep(0.0, 0.85, t)), -t * 4.2, cy, fade * 0.62)
		for i in 3:
			var angle := float(i) * 2.094 + 0.4 + t * 1.4
			var outer_r := lerpf(56.0 + float(i) * 8.0, 6.0, smoothstep(0.0, 0.85, t))
			var p_out := Vector2(cos(angle), sin(angle) * 0.78) * outer_r
			VFX_ART.draw_energy_beam(self, p_out, Vector2.ZERO, 14.0 * (1.0 - t * 0.35), cy, fade * 0.72)
		VFX_ART.draw_parry_star(self, Vector2.ZERO, lerpf(22.0, 64.0, sin(t * PI)), age * 5.0, core_col, fade * 0.88)
		VFX_ART.draw_optical_flare(self, Vector2.ZERO, Vector2(92.0, 22.0), -0.14, core_col, fade * 0.74)

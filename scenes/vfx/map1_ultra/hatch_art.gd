@tool
extends RefCounted
## Raster faces and finite fragments for the breakable fixtures in Map 1.

const ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const ATLAS := "res://assets/vfx/world/map1_hatch_atlas.png"
const GLASS_CAP := Rect2(0, 0, 260, 44)
const EARLY_CRACK := Rect2(264, 0, 260, 44)
const LATE_CRACK := Rect2(528, 0, 260, 44)
const BEARING := Rect2(796, 0, 92, 44)
const ARMOR := Rect2(0, 64, 100, 300)
const ARMOR_CRACK := Rect2(104, 64, 100, 300)
const LEFT_RAIL := Rect2(208, 64, 40, 256)
const RIGHT_RAIL := Rect2(252, 64, 40, 256)
const PISTON := Rect2(296, 64, 256, 44)
const WELL_BACK := Rect2(296, 112, 260, 420)
const LID := Rect2(560, 64, 192, 56)
const COLLAR := Rect2(756, 64, 148, 44)
const CANOPY := Rect2(560, 130, 344, 172)

static func draw_part(canvas: CanvasItem, part: Rect2, bounds: Rect2, tint := Color.WHITE) -> void:
	if not bounds.has_area() or tint.a <= 0.0:
		return
	var atlas := ART.tex(ATLAS, false)
	if atlas != null:
		canvas.draw_texture_rect_region(atlas, bounds, part, tint)

static func draw_glass_cap(canvas: CanvasItem, bounds: Rect2, fracture: float) -> void:
	draw_part(canvas, GLASS_CAP, bounds)
	var first := smoothstep(0.06, 0.52, fracture)
	var second := smoothstep(0.43, 0.98, fracture)
	draw_part(canvas, EARLY_CRACK, bounds, Color(0.90, 0.97, 1.0, first))
	draw_part(canvas, LATE_CRACK, bounds, Color(1.0, 0.93, 0.81, second))
	if fracture > 0.7:
		var edge_light := smoothstep(0.7, 0.99, fracture) * 0.29
		ART.draw_optical_flare(canvas, bounds.position + bounds.size * Vector2(0.52, 0.44),
			Vector2(bounds.size.x * 0.64, 11.0), -0.04, Color(1.0, 0.77, 0.50), edge_light)

static func draw_armor(canvas: CanvasItem, bounds: Rect2, fracture: float, impact: float) -> void:
	var light := 1.0 + impact * 0.52
	draw_part(canvas, ARMOR, bounds, Color(light, light, light, 1.0))
	draw_part(canvas, ARMOR_CRACK, bounds, Color(0.88, 0.96, 1.0, smoothstep(0.0, 0.82, fracture)))

static func burst(parent: Node, origin: Vector2, span: Vector2, heading: Vector2, is_glass: bool) -> void:
	var debris := Fragments.new()
	debris.name = "HatchFragments"
	debris.span = span
	debris.heading = heading.normalized()
	debris.glass = is_glass
	parent.add_child(debris)
	debris.global_position = origin
	debris.reset_physics_interpolation()

class Fragments extends Node2D:
	const LIFE := 0.68
	var span := Vector2.ZERO
	var heading := Vector2.DOWN
	var glass := true
	var age := 0.0
	var pieces: Array[Dictionary] = []

	func _ready() -> void:
		top_level = true
		z_as_relative = false
		z_index = 13
		var local_random := RandomNumberGenerator.new()
		local_random.randomize()
		for i in range(12 if glass else 9):
			var along := (float(i) + 0.5) / (12.0 if glass else 9.0) - 0.5
			var start := span * Vector2(along, local_random.randf_range(-0.26, 0.15)) if glass 				else span * Vector2(local_random.randf_range(-0.31, 0.31), along)
			var wide := i < 4
			var speed := local_random.randf_range(28.0, 104.0)
			var velocity := heading * speed
			velocity.x += local_random.randf_range(-61.0, 61.0)
			velocity.y += local_random.randf_range(-116.0, -27.0)
			var width := local_random.randf_range(21.0, 32.0) if wide else local_random.randf_range(6.0, 15.0)
			pieces.append({
				"origin": start,
				"velocity": velocity,
				"spin": local_random.randf_range(-8.0, 8.0),
				"angle": local_random.randf_range(-0.2, 0.2) if glass else PI * 0.5,
				"size": Vector2(width, width * local_random.randf_range(0.48, 0.72)),
				"tile": Rect2(60 * (i % 6 + (0 if glass else 6)), 548, 56, 40),
			})

	func _process(delta: float) -> void:
		age += delta
		if age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var atlas := ART.tex(ATLAS, false)
		if atlas == null:
			return
		var fade := 1.0 - smoothstep(0.28, LIFE - 0.015, age)
		for piece in pieces:
			var start: Vector2 = piece["origin"]
			var velocity: Vector2 = piece["velocity"]
			var center := start + velocity * age + Vector2(0.0, 300.0 * age * age)
			var size: Vector2 = piece["size"]
			var angle := float(piece["angle"]) + float(piece["spin"]) * age
			var turn := 0.60 + 0.40 * absf(cos(angle * 1.7))
			size.x *= turn
			draw_set_transform(center, angle)
			draw_texture_rect_region(atlas, Rect2(-size * 0.5, size), piece["tile"], Color(1.0, 1.0, 1.0, fade))
		draw_set_transform(Vector2.ZERO)
		var flash := 1.0 - smoothstep(0.015, 0.145, age)
		if flash > 0.0:
			var tint := Color(0.68, 0.91, 1.0) if glass else Color(1.0, 0.73, 0.45)
			var axis := 0.0 if glass else PI * 0.5
			var width := span.x * 0.76 if glass else minf(92.0, span.y * 0.76)
			ART.draw_optical_flare(self, Vector2.ZERO, Vector2(width, 14.0), axis, tint, 0.83 * flash)

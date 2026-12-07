@tool
extends Node2D
## Drag the LED/arc scene into a map. Every visual parameter is a Local Inspector field.
const FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")
@export_enum("LED", "Electric Arc") var mode := 0
@export var length := 80.0
@export var endpoint := Vector2(90, -22)
@export var tint := Color(0.3, 0.87, 1.0)
@export_range(0.0, 2.0, 0.05) var intensity := 0.3
@export_range(0.5, 5.0, 0.1) var thickness := 1.1
@export_range(2.0, 40.0, 1.0) var halo_width := 12.0
@export_range(0.4, 6.0, 0.1) var flash_period := 2.4
@export var surface_light := true
static var _shared_add_mat: CanvasItemMaterial = null
var _age := 0.0
var _redraw_clock := 0.0
var _light: PointLight2D
var _was_zero := false
var _arc_was_visible := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if _shared_add_mat == null:
		_shared_add_mat = CanvasItemMaterial.new()
		_shared_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_shared_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _shared_add_mat
	_light = PointLight2D.new()
	_light.name = "SurfaceLight"
	_light.texture = FACTORY.soft_texture()
	_light.shadow_enabled = false
	add_child(_light)
	_refresh_light()
	queue_redraw()

func _process(dt: float) -> void:
	_age += dt
	if not Engine.is_editor_hint() and not is_visible_in_tree():
		if _light != null and _light.enabled:
			_light.enabled = false
		return
	if not Engine.is_editor_hint() and intensity <= 0.0:
		if not _was_zero:
			_was_zero = true
			_refresh_light()
			queue_redraw()
		return
	_was_zero = false
	_redraw_clock += dt
	var interval := 0.066 if mode == 0 else 0.04
	if _redraw_clock < interval: return
	_redraw_clock = 0.0
	if Engine.is_editor_hint():
		_refresh_light()
		queue_redraw()
		return
	if mode == 0:
		queue_redraw()
	else:
		var arc_now := _arc_visible()
		if arc_now or _arc_was_visible:
			_arc_was_visible = arc_now
			_refresh_light()
			queue_redraw()

func _arc_visible() -> bool:
	var phase := fmod(_age, maxf(0.4, flash_period))
	return phase < 0.11 or (phase > 0.18 and phase < 0.22)

func _refresh_light() -> void:
	if _light == null: return
	_light.enabled = (Engine.is_editor_hint() or is_visible_in_tree()) and intensity > 0.0 and surface_light and (mode == 0 or _arc_visible())
	_light.color = tint
	_light.energy = intensity * (0.22 if mode == 0 else 0.10)
	_light.position = Vector2(length * 0.5, 0.0) if mode == 0 else endpoint * 0.5
	_light.scale = Vector2(maxf(0.8, length / 48.0), 0.8) if mode == 0 else Vector2.ONE * 1.2

func _draw() -> void:
	if intensity <= 0.0: return
	if mode == 0:
		var pulse := 0.92 + 0.08 * sin(_age * 1.4)
		for i in range(12, 0, -1):
			var spread := float(i) / 12.0
			var falloff := exp(-pow(spread * 2.7, 2.0))
			draw_line(Vector2.ZERO, Vector2(length, 0), Color(tint, intensity * 0.035 * falloff * pulse), thickness + halo_width * spread, true)
		draw_line(Vector2.ZERO, Vector2(length, 0), Color(tint, intensity * 0.7 * pulse), thickness, true)
		draw_line(Vector2.ZERO, Vector2(length, 0), Color(0.85, 1.0, 1.0, intensity * 0.6), 0.7, true)
	else:
		if not _arc_visible(): return
		var points := PackedVector2Array()
		var axis := endpoint.normalized().orthogonal()
		var seed := floorf(_age * 32.0)
		for i in 13:
			var t := float(i) / 12.0
			var zig := sin(float(i) * 8.1 + seed * 2.7) + sin(float(i) * 14.4 - seed) * 0.35
			var wiggle := zig * sin(t * PI) * minf(3.5, endpoint.length() * 0.045)
			points.append(endpoint * t + axis * wiggle)
		draw_polyline(points, Color(tint, intensity * 0.025), thickness + 6.0, true)
		draw_polyline(points, Color(tint, intensity * 0.09), thickness + 2.0, true)
		draw_polyline(points, Color(0.85, 1.0, 1.0, intensity * 0.90), thickness * 0.55, true)
		var branch := PackedVector2Array([points[5],points[5]+axis*4.0-endpoint.normalized()*2.0,points[5]+axis*7.0-endpoint.normalized()*5.0])
		draw_polyline(branch, Color(tint, intensity * 0.45), 0.5, true)

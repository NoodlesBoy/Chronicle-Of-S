@tool
extends Area2D

signal triggered(player_body: Node2D)

const CAMERA_TEX: Texture2D = preload("res://assets/items/htc_camera_relic.png")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

var _time := 0.0
var _collected := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 4
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)
	queue_redraw()


func _process(dt: float) -> void:
	if _collected:
		return
	_time += dt
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	set_deferred("monitoring", false)
	hide()
	triggered.emit(body)


func _draw() -> void:
	if _collected:
		return
	var bob_y := sin(_time * 3.2) * 5.0 if not Engine.is_editor_hint() else 0.0
	var pulse := 0.84 + 0.16 * sin(_time * 4.4)
	var center := Vector2(0.0, bob_y)

	# Soft textured golden relic aura + painted shock ring (replaces flat draw_circle/draw_arc)
	VFX_ART.draw_soft_light(self, center, Vector2(128.0, 128.0) * pulse, Color(1.0, 0.82, 0.22), 0.38)
	VFX_ART.draw_optical_flare(self, center, Vector2(104.0, 44.0) * pulse, 0.0, Color(1.0, 0.92, 0.48), 0.56)
	VFX_ART.draw_emp_ring(self, center, 28.0 * pulse, _time * 1.1, Color(1.0, 0.88, 0.32), 0.62)

	for i in range(6):
		var ang := _time * 1.4 + float(i) * (TAU / 6.0)
		var pt := center + Vector2(cos(ang), sin(ang) * 0.72) * (24.0 + 4.0 * sin(_time * 2.5 + float(i)))
		VFX_ART.draw_optical_flare(self, pt, Vector2(12.0, 8.0), ang, Color(1.0, 0.94, 0.52), 0.78)

	if CAMERA_TEX != null:
		var draw_size := Vector2(44.0, 44.0)
		draw_texture_rect(CAMERA_TEX, Rect2(center - draw_size * 0.5, draw_size), false)

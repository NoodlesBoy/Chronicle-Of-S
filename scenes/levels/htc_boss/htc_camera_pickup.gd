@tool
extends Area2D

signal triggered(player_body: Node2D)

const CAMERA_TEX: Texture2D = preload("res://assets/items/htc_camera_relic.png")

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

	# Golden aura matching other collectible relics in Hanoi R&D Center
	draw_circle(center, 46.0 * pulse, Color(1.0, 0.78, 0.16, 0.11))
	draw_circle(center, 31.0 * pulse, Color(1.0, 0.86, 0.28, 0.20))
	draw_circle(center, 19.0, Color(1.0, 0.94, 0.62, 0.26))
	draw_arc(center, 29.0 * pulse, 0.0, TAU, 36, Color(1.0, 0.86, 0.26, 0.78), 2.0, true)

	for i in range(6):
		var ang := _time * 1.4 + float(i) * (TAU / 6.0)
		var pt := center + Vector2(cos(ang), sin(ang) * 0.72) * (24.0 + 4.0 * sin(_time * 2.5 + float(i)))
		draw_circle(pt, 2.2, Color(1.0, 0.92, 0.45, 0.85))

	if CAMERA_TEX != null:
		var draw_size := Vector2(44.0, 44.0)
		draw_texture_rect(CAMERA_TEX, Rect2(center - draw_size * 0.5, draw_size), false)

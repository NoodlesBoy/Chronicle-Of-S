extends Node2D

const BACKDROP := preload("res://scenes/levels/htc_boss/scrap_foundry.png")
const GRADE := preload("res://scenes/levels/htc_boss/foundry_grade.gdshader")
var _clock := 0.0

func _ready() -> void:
	var plate := Sprite2D.new()
	plate.texture = BACKDROP
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plate.centered = false
	var grade := ShaderMaterial.new()
	grade.shader = GRADE
	plate.material = grade
	plate.scale = Vector2(1280.0 / BACKDROP.get_width(), 590.0 / 747.0)
	add_child(plate)
	# Keep the foreground actors and gold warnings readable against furnace light.
	var shade := Polygon2D.new()
	shade.polygon = PackedVector2Array([Vector2.ZERO, Vector2(1280, 0), Vector2(1280, 720), Vector2(0, 720)])
	shade.color = Color(0.018, 0.03, 0.055, 0.12)
	add_child(shade)

func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()

func _draw() -> void:
	for i in range(32):
		var x := fposmod(i * 113.7 + _clock * (3.0 + i % 4), 1280.0)
		var y := 575.0 - fposmod(i * 47.3 + _clock * (5.0 + i % 7), 430.0)
		draw_circle(Vector2(x, y), 0.8 + (i % 3) * 0.25, Color("#739bbd", 0.11 + 0.09 * sin(_clock + i)), true, -1, true)


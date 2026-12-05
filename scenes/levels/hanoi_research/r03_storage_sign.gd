@tool
extends Node2D

## Bolted pixel-art "KHO LƯU TRỮ" signboard outside the East doorway of R03
## matching the exact design of R01's "KHO CÔNG CỤ" signboard.

const SIGN_TEX: Texture2D = preload("res://assets/props/r03_storage_vault_sign.png")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const SIGN_POS := Vector2(4344.0, -76.0)

var _time := 0.0
var _redraw_accum := 0.0


func _ready() -> void:
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += dt
	_redraw_accum += dt
	if _redraw_accum >= 0.066:
		_redraw_accum = 0.0
		queue_redraw()


func _draw() -> void:
	var pulse := 0.78 + 0.22 * sin(_time * 3.0)

	# Yellow-black hazard strip on the East doorway lintel (x = 4560..4620, y = 16..30)
	_draw_hazard_strip(4560.0, 16.0, 60.0)

	if SIGN_TEX != null:
		var ssz := SIGN_TEX.get_size()
		draw_texture_rect(SIGN_TEX, Rect2(SIGN_POS, ssz), false)
		var led_x := SIGN_POS.x + ssz.x * 0.06
		var led_w := ssz.x * 0.56
		var led_mid_y := SIGN_POS.y + ssz.y * 0.50
		VFX_ART.draw_soft_light(self, Vector2(led_x + led_w * 0.5, led_mid_y), Vector2(led_w * 1.45, ssz.y * 1.55), Color(1.0, 0.84, 0.34, 1.0), 0.16 * pulse)
		VFX_ART.draw_optical_flare(self, Vector2(led_x + led_w * 0.5, led_mid_y - 12.0), Vector2(led_w * 0.92, 16.0), 0.0, Color(1.0, 0.88, 0.38, 1.0), 0.36 * pulse)
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(led_x, led_mid_y - 2.0), Loc.t("KHO LƯU TRỮ"), HORIZONTAL_ALIGNMENT_CENTER, led_w, 15, Color(1.0, 0.86, 0.32, 0.96 * pulse))
			draw_string(font, Vector2(led_x, led_mid_y + 16.0), Loc.t("LỐI VÀO →"), HORIZONTAL_ALIGNMENT_CENTER, led_w, 11, Color(0.45, 0.92, 1.0, 0.92))


func _draw_hazard_strip(x_left: float, y_top: float, w: float) -> void:
	draw_rect(Rect2(x_left, y_top, w, 14.0), Color(0.86, 0.66, 0.16, 0.92), true)
	for si in range(0, int(w), 16):
		draw_colored_polygon(PackedVector2Array([
			Vector2(x_left + float(si), y_top),
			Vector2(x_left + float(si) + 8.0, y_top),
			Vector2(x_left + float(si) + 3.0, y_top + 14.0),
			Vector2(x_left + float(si) - 5.0, y_top + 14.0),
		]), Color(0.10, 0.14, 0.18, 0.95))

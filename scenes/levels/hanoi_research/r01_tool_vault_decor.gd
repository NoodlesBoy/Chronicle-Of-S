@tool
extends Node2D

## Pixel-art interior backdrop & East entrance signboard ("KHO CÔNG CỤ")
## for the R01 Tool Storage Vault (x = -2400 .. +60, y = 100 .. 1140).

const VAULT_BG_TEX: Texture2D = preload("res://assets/Background/R01/R01_Tool_Vault_Backdrop.png")
const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")
const SIGN_TEX: Texture2D = preload("res://assets/Background/R01/R01_Tool_Vault_Sign.png")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

const VAULT_LEFT := -2400.0
const VAULT_RIGHT := 60.0
const CEILING_Y := 100.0
const FLOOR_Y := 1140.0
const CROWBAR_X := -1090.0
const EXIT_CEIL_Y := 310.0
const EXIT_FLOOR_Y := 490.0
const SIGN_POS := Vector2(114.0, 846.0)

var _time := 0.0
var _redraw_accum := 0.0
var _bg_sprite: Sprite2D

func _ready() -> void:
	z_index = -6
	_setup_bg_sprite()
	queue_redraw()

func _setup_bg_sprite() -> void:
	if is_instance_valid(_bg_sprite):
		_bg_sprite.queue_free()
		_bg_sprite = null
	if VAULT_BG_TEX == null:
		return
	var tex_sz := VAULT_BG_TEX.get_size()
	if tex_sz.x <= 0.0 or tex_sz.y <= 0.0:
		return
	var vault_w := VAULT_RIGHT - VAULT_LEFT
	var vault_h := FLOOR_Y - CEILING_Y
	var sc := vault_h / tex_sz.y
	_bg_sprite = Sprite2D.new()
	_bg_sprite.name = "ToolVaultBackdropSprite"
	_bg_sprite.texture = VAULT_BG_TEX
	_bg_sprite.centered = false
	_bg_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_bg_sprite.region_enabled = true
	_bg_sprite.region_rect = Rect2(0.0, 0.0, vault_w / sc, tex_sz.y)
	_bg_sprite.position = Vector2(VAULT_LEFT, CEILING_Y)
	_bg_sprite.scale = Vector2(sc, sc)
	_bg_sprite.show_behind_parent = true
	add_child(_bg_sprite)

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += dt
	_redraw_accum += dt
	if _redraw_accum >= 0.066:
		_redraw_accum = 0.0
		var vp := get_viewport()
		if vp != null:
			var cam := vp.get_camera_2d()
			if cam != null:
				var cx := cam.get_screen_center_position().x
				if cx > 750.0 or cx < -3000.0:
					return
		queue_redraw()

func _draw() -> void:
	var pulse := 0.78 + 0.22 * sin(_time * 3.0)

	# 1. Yellow-black industrial hazard stripes above East ground entrance & High West exit
	_draw_hazard_strip(60.0, 948.0, 60.0)
	_draw_hazard_strip(-2460.0, EXIT_CEIL_Y - 7.0, 60.0)

	# 2. Bolted pixel-art "KHO CÔNG CỤ" signboard right outside the East entrance doorway
	if SIGN_TEX != null:
		var ssz := SIGN_TEX.get_size()
		draw_texture_rect(SIGN_TEX, Rect2(SIGN_POS, ssz), false)
		var led_x := SIGN_POS.x + ssz.x * 0.37
		var led_w := ssz.x * 0.56
		var led_mid_y := SIGN_POS.y + ssz.y * 0.50
		VFX_ART.draw_soft_light(self, Vector2(led_x + led_w * 0.5, led_mid_y), Vector2(led_w * 1.45, ssz.y * 1.55), Color(1.0, 0.84, 0.34, 1.0), 0.16 * pulse)
		VFX_ART.draw_optical_flare(self, Vector2(led_x + led_w * 0.5, led_mid_y - 12.0), Vector2(led_w * 0.92, 16.0), 0.0, Color(1.0, 0.88, 0.38, 1.0), 0.36 * pulse)
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(led_x, led_mid_y - 2.0), Loc.t("KHO CÔNG CỤ"), HORIZONTAL_ALIGNMENT_CENTER, led_w, 15, Color(1.0, 0.86, 0.32, 0.96 * pulse))
			draw_string(font, Vector2(led_x, led_mid_y + 16.0), Loc.t("← LỐI VÀO"), HORIZONTAL_ALIGNMENT_CENTER, led_w, 11, Color(0.45, 0.92, 1.0, 0.92))

	# Lamp housing stays in the room after the item and its light have gone (with warm fixture flare).
	SURFACE_ART.plate(self, Rect2(CROWBAR_X - 28.0, CEILING_Y, 56.0, 8.0), Color(0.16, 0.22, 0.30, 0.96))
	draw_rect(Rect2(CROWBAR_X - 18.0, CEILING_Y + 5.0, 36.0, 4.0), Color(1.0, 0.70, 0.42, 0.52), true)
	VFX_ART.draw_soft_light(self, Vector2(CROWBAR_X, CEILING_Y + 26.0), Vector2(140.0, 96.0), Color(1.0, 0.72, 0.40, 1.0), 0.16 * pulse)
	VFX_ART.draw_optical_flare(self, Vector2(CROWBAR_X, CEILING_Y + 8.0), Vector2(88.0, 18.0), 0.0, Color(1.0, 0.78, 0.46, 1.0), 0.52 * pulse)


func _draw_hazard_strip(x_left: float, y_top: float, w: float) -> void:
	SURFACE_ART.plate(self, Rect2(x_left, y_top, w, 14.0), Color(0.73, 0.55, 0.23, 0.92))
	for si in range(0, int(w), 16):
		draw_colored_polygon(PackedVector2Array([
			Vector2(x_left + float(si), y_top),
			Vector2(x_left + float(si) + 8.0, y_top),
			Vector2(x_left + float(si) + 3.0, y_top + 14.0),
			Vector2(x_left + float(si) - 5.0, y_top + 14.0),
		]), Color(0.10, 0.14, 0.18, 0.95))

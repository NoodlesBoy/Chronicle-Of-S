@tool
extends Control

## Standalone button visual. Input routing stays in touch_controls.gd.
enum IconStyle { NONE, SWORD, JUMP, DASH }

@export_group("Nút")
@export var action_name: StringName
@export var display_text: String = ""
@export_range(12.0, 100.0, 1.0) var radius: float = 29.0

@export_group("Thiết kế")
@export var icon_style: IconStyle = IconStyle.NONE
@export_range(0.1, 1.0, 0.05) var icon_scale: float = 0.6
@export var icon_offset: Vector2 = Vector2(0.0, -3.0)
@export var icon_texture: Texture2D:
	set(value):
		icon_texture = value
		if is_inside_tree():
			queue_redraw()
@export var icon_texture_tint: Color = Color.WHITE
@export var label_offset: Vector2 = Vector2(0.0, 15.0)
@export_range(7, 32, 1) var label_font_size: int = 12
@export var normal_color: Color = Color(0.38, 0.86, 0.95, 0.95)
@export var glass_color: Color = Color(0.025, 0.065, 0.13, 0.78)
@export var glow_color: Color = Color(0.12, 0.6, 1.0, 1.0)
@export_range(0.0, 1.0, 0.01) var glow_opacity: float = 0.16
@export_range(0.5, 12.0, 0.5) var border_width: float = 2.0
@export var inner_ring_color: Color = Color(0.38, 0.86, 0.95, 0.25)
@export var locked_color: Color = Color(0.5, 0.55, 0.62, 0.65)

var locked: bool = false
var is_pressed: bool = false


func set_locked(value: bool) -> void:
	if locked == value:
		return
	locked = value
	queue_redraw()


func set_pressed_visual(value: bool) -> void:
	if is_pressed == value:
		return
	is_pressed = value
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var tint := locked_color if locked else normal_color
	if icon_texture != null:
		# A custom texture is the complete button art, so fit it to the whole
		# Control rect and skip all procedural rings, fill and preset icon.
		var texture_tint := icon_texture_tint * (Color(1.25, 1.25, 1.25, 1.0) if is_pressed else Color.WHITE)
		if locked:
			texture_tint *= locked_color
		draw_texture_rect(icon_texture, Rect2(Vector2.ZERO, size), false, texture_tint)
	else:
		var fill := Color(0.08, 0.23, 0.38, 0.96) if is_pressed else glass_color
		draw_circle(center, radius + 9.0, Color(glow_color, glow_opacity * 0.28))
		draw_circle(center, radius + 4.0, Color(glow_color, glow_opacity * 0.55))
		draw_circle(center, radius, fill)
		draw_circle(center, radius - 5.0, Color(tint.r * 0.12, tint.g * 0.15, tint.b * 0.22, 0.32))
		draw_arc(center, radius, 0.0, TAU, 56, Color(tint, 0.8), border_width, true)
		draw_arc(center, radius - 4.0, -2.5, 0.5, 40, Color(tint, 0.95), maxf(1.0, border_width * 0.7), true)
		draw_arc(center, radius - 4.0, 0.65, 3.7, 40, Color(tint, 0.38), 1.0, true)
		draw_arc(center, radius * 0.68, 0.0, TAU, 40, inner_ring_color, 1.0, true)
		_draw_icon(center + icon_offset, tint)
	if not display_text.is_empty():
		var font := ThemeDB.fallback_font
		var title := Loc.t("KHÓA") if locked else Loc.t(display_text)
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_font_size).x
		draw_string(font, Vector2(center.x - width * 0.5, center.y + label_offset.y), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_font_size, tint)


func _draw_icon(center: Vector2, color: Color) -> void:
	if icon_style == IconStyle.NONE:
		return
	var unit := radius * icon_scale
	match icon_style:
		IconStyle.SWORD:
			_draw_sword_icon(center, unit, color)
		IconStyle.JUMP:
			_draw_jump_icon(center, unit, color)
		IconStyle.DASH:
			_draw_dash_icon(center, unit, color)


func _draw_sword_icon(center: Vector2, unit: float, color: Color) -> void:
	var along := Vector2(0.7, -0.7)
	var across := Vector2(0.7, 0.7)
	var hilt := center - along * unit * 0.38
	var tip := center + along * unit * 0.46
	draw_colored_polygon(PackedVector2Array([
		hilt + across * unit * 0.12,
		tip + across * unit * 0.035,
		tip - across * unit * 0.035,
		hilt - across * unit * 0.12,
	]), color)
	draw_line(hilt - across * unit * 0.26, hilt + across * unit * 0.26, Color("fff1bd"), maxf(1.5, radius * 0.09), true)
	draw_line(hilt - along * unit * 0.12, hilt - along * unit * 0.3, Color("ffdb88"), maxf(1.5, radius * 0.1), true)


func _draw_jump_icon(center: Vector2, unit: float, color: Color) -> void:
	draw_circle(center + Vector2(0.0, -unit * 0.3), unit * 0.11, color)
	draw_line(center + Vector2(0.0, -unit * 0.18), center + Vector2(0.0, unit * 0.12), color, maxf(2.0, unit * 0.12), true)
	draw_line(center + Vector2(0.0, -unit * 0.08), center + Vector2(-unit * 0.25, -unit * 0.28), color, maxf(1.5, unit * 0.1), true)
	draw_line(center + Vector2(0.0, -unit * 0.08), center + Vector2(unit * 0.26, -unit * 0.3), color, maxf(1.5, unit * 0.1), true)
	draw_line(center + Vector2(0.0, unit * 0.1), center + Vector2(-unit * 0.22, unit * 0.34), color, maxf(1.5, unit * 0.11), true)
	draw_line(center + Vector2(0.0, unit * 0.1), center + Vector2(unit * 0.28, unit * 0.28), color, maxf(1.5, unit * 0.11), true)


func _draw_dash_icon(center: Vector2, unit: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(unit * 0.46, -unit * 0.25),
		center + Vector2(unit * 0.08, -unit * 0.25),
		center + Vector2(unit * 0.21, -unit * 0.06),
		center + Vector2(-unit * 0.3, unit * 0.25),
		center + Vector2(-unit * 0.02, unit * 0.16),
		center + Vector2(unit * 0.06, unit * 0.38),
	]), color)
	for index in range(2):
		var y := (float(index) - 0.5) * unit * 0.28
		draw_line(center + Vector2(-unit * 0.46, y + unit * 0.12), center + Vector2(-unit * 0.16, y - unit * 0.12), Color(color, 0.72), maxf(1.0, unit * 0.07), true)

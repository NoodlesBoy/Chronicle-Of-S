@tool
extends Control

## Standalone, inspector-editable visual for a virtual analog stick.
@export_group("Kích thước")
@export_range(8.0, 120.0, 1.0) var ring_radius: float = 52.0
@export_range(4.0, 60.0, 1.0) var knob_radius: float = 21.0
@export_range(0.0, 80.0, 1.0) var knob_travel: float = 30.0

@export_group("Thiết kế")
@export var frame_texture: Texture2D:
	set(value):
		frame_texture = value
		if is_inside_tree():
			queue_redraw()
@export var knob_texture: Texture2D:
	set(value):
		knob_texture = value
		if is_inside_tree():
			queue_redraw()
@export var knob_texture_offset: Vector2 = Vector2.ZERO
@export var tint: Color = Color(0.38, 0.86, 0.95, 0.95)
@export var glass_color: Color = Color(0.025, 0.065, 0.13, 0.68)
@export var glow_color: Color = Color(0.12, 0.6, 1.0, 1.0)
@export_range(0.0, 1.0, 0.01) var glow_opacity: float = 0.11
@export_range(0.5, 12.0, 0.5) var ring_width: float = 2.0
@export var inner_ring_color: Color = Color(0.38, 0.86, 0.95, 0.25)
@export var knob_fill_color: Color = Color(0.18, 0.39, 0.52, 0.9)
@export var knob_outline_color: Color = Color(0.38, 0.86, 0.95, 0.95)
@export_range(0.0, 80.0, 1.0) var crosshair_size: float = 34.0
@export var show_direction_marks: bool = false
@export var caption: String = ""

var value: Vector2 = Vector2.ZERO


func set_value(next_value: Vector2) -> void:
	var clamped_value := next_value.limit_length(1.0)
	if value.is_equal_approx(clamped_value):
		return
	value = clamped_value
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	if frame_texture != null:
		var frame_rect := Rect2(center - Vector2.ONE * ring_radius, Vector2.ONE * ring_radius * 2.0)
		draw_texture_rect(frame_texture, frame_rect, false)
	else:
		draw_circle(center, ring_radius + 8.0, Color(glow_color, glow_opacity * 0.3))
		draw_circle(center, ring_radius + 3.0, Color(glow_color, glow_opacity * 0.55))
		draw_circle(center, ring_radius, glass_color)
		draw_arc(center, ring_radius, 0.0, TAU, 64, tint, ring_width, true)
		draw_arc(center, ring_radius - 5.0, -2.5, 0.55, 36, Color(tint, 0.9), maxf(1.0, ring_width * 0.7), true)
		draw_arc(center, ring_radius - 5.0, 0.7, 3.8, 36, Color(tint, 0.45), 1.0, true)
		if ring_radius > 34.0:
			draw_arc(center, ring_radius * 0.62, 0.0, TAU, 48, inner_ring_color, 1.0, true)
		if crosshair_size > 0.0:
			var half_size := crosshair_size * 0.5
			draw_line(center + Vector2(-half_size, 0.0), center + Vector2(half_size, 0.0), Color(tint, 0.25), 1.0)
			draw_line(center + Vector2(0.0, -half_size), center + Vector2(0.0, half_size), Color(tint, 0.25), 1.0)
		if show_direction_marks:
			for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				var mark_center: Vector2 = center + direction * (ring_radius - 9.0)
				var side: Vector2 = Vector2(-direction.y, direction.x) * 3.5
				draw_colored_polygon(PackedVector2Array([mark_center + direction * 4.0, mark_center + side, mark_center - direction * 3.0, mark_center - side]), tint)
	var knob_center := center + value * knob_travel
	if knob_texture != null:
		var knob_size := Vector2.ONE * knob_radius * 2.0
		var texture_center := knob_center + knob_texture_offset
		draw_texture_rect(knob_texture, Rect2(texture_center - knob_size * 0.5, knob_size), false)
	else:
		draw_circle(knob_center, knob_radius + 3.0, Color(glow_color, glow_opacity * 0.5))
		draw_circle(knob_center, knob_radius, knob_fill_color)
		draw_arc(knob_center, knob_radius, 0.0, TAU, 40, knob_outline_color, maxf(1.5, ring_width), true)
		draw_arc(knob_center, knob_radius * 0.66, -2.4, 0.3, 24, Color(1.0, 1.0, 1.0, 0.55), 1.5, true)
	if not caption.is_empty():
		draw_string(ThemeDB.fallback_font, center + Vector2(-12.0, -ring_radius - 5.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, tint)

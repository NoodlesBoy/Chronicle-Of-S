@tool
extends Node2D
class_name ElevatorReceptionBase

## Shared Mag-Lev elevator reception terminal renderer for Hanoi R03 & R04.
const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

var _time: float = 0.0
var _redraw_accum: float = 0.0

func _ready() -> void:
	z_index = -2
	queue_redraw()

func _process(dt: float) -> void:
	_time += dt
	_redraw_accum += dt
	if _redraw_accum >= 0.08:
		_redraw_accum = 0.0
		queue_redraw()

func _draw_elevator_shaft(
	shaft_top: float, shaft_bot: float, rail_c: Color, beam_c: Color, stripe_c: Color,
	plate_c: Color, pad_x: float, pad_w: float, ribbon_count: int, arch_y_off: float,
	flare_c: Color, sign_label: String = ""
) -> void:
	var half_w := 36.0
	var h := shaft_bot - shaft_top
	var pulse := 0.65 + 0.35 * sin(_time * 4.5)
	draw_rect(Rect2(-half_w, shaft_top, 72.0, h), Color(0.04, 0.09, 0.15, 0.74), true)
	draw_rect(Rect2(-8.0, shaft_top, 16.0, h), Color(0.11, 0.34, 0.45, 0.34), true)
	SURFACE_ART.plate(self, Rect2(-half_w - 4.0, shaft_top, 8.0, h), plate_c)
	SURFACE_ART.plate(self, Rect2(half_w - 4.0, shaft_top, 8.0, h), plate_c)
	draw_line(Vector2(-half_w, shaft_top), Vector2(-half_w, shaft_bot), rail_c, 2.2)
	draw_line(Vector2(half_w, shaft_top), Vector2(half_w, shaft_bot), rail_c, 2.2)
	VFX_ART.draw_soft_light(self, Vector2(0.0, (shaft_top + shaft_bot) * 0.5), Vector2(104.4, h * 1.08), beam_c, 0.23 * pulse)
	var scroll_ofs := fmod(_time * 82.0, 42.0)
	for i in range(ribbon_count):
		var y := shaft_bot - float(i) * 42.0 - scroll_ofs
		if y > shaft_top + 14.0 and y < shaft_bot - 6.0:
			var y_top := maxf(shaft_top + 8.0, y - 29.0)
			VFX_ART.draw_energy_beam(self, Vector2(0.0, y), Vector2(0.0, y_top), 24.0, beam_c, 0.45 * pulse)
			VFX_ART.draw_optical_flare(self, Vector2(0.0, y_top), Vector2(36.0, 12.0), 0.0, flare_c, 0.52 * pulse)
	var support_c := Color(0.14, 0.21, 0.27, 0.97)
	SURFACE_ART.plate(self, Rect2(-pad_x, 0.0, pad_w, 22.0), support_c)
	SURFACE_ART.plate(self, Rect2(pad_x - pad_w, 0.0, pad_w, 22.0), support_c)
	for s in range(3):
		var sl := -pad_x + 5.0 + float(s) * 11.5
		var sr := pad_x - pad_w + 5.0 + float(s) * 11.5
		draw_line(Vector2(sl, 18.0), Vector2(sl + 7.5, 4.0), stripe_c, 2.0)
		draw_line(Vector2(sr, 18.0), Vector2(sr + 7.5, 4.0), stripe_c, 2.0)
	SURFACE_ART.plate(self, Rect2(-half_w - 6.0, shaft_top + arch_y_off, 84.0, 10.0), plate_c)
	var fy := shaft_top + arch_y_off + 5.0
	VFX_ART.draw_optical_flare(self, Vector2(-half_w, fy), Vector2(45.0, 16.0), 0.0, beam_c, 0.80 * pulse)
	VFX_ART.draw_optical_flare(self, Vector2(half_w, fy), Vector2(45.0, 16.0), 0.0, beam_c, 0.80 * pulse)
	if sign_label.is_empty():
		VFX_ART.draw_energy_beam(self, Vector2(-half_w, fy), Vector2(half_w, fy), 8.0, rail_c, 0.42 * pulse)
	else:
		VFX_ART.draw_soft_light(self, Vector2(0.0, shaft_top - 18.0), Vector2(160.0, 44.0), beam_c, 0.20 * pulse)
		if ThemeDB.fallback_font != null:
			draw_string(ThemeDB.fallback_font, Vector2(-70.0, shaft_top - 14.0), Loc.t(sign_label), HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, Color(0.4, 0.98, 0.88, 0.85 * pulse))

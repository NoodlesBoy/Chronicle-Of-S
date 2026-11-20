@tool
extends Resource
const Clip := preload("res://scenes/vfx/environment/flow_vfx_clip.gd")
## Shared art direction. Duplicate the resource before customizing another room.
@export_group("Haze and Mist")
@export var haze_tint := Color(0.27, 0.46, 0.53)
@export_range(0.0, 0.25, 0.005) var haze_opacity := 0.065
@export_range(0.0, 0.7, 0.005) var floor_opacity := 0.12
@export_range(0.0, 2.0, 0.05) var drift_speed := 0.45
@export_group("Shafts and Dust")
@export var light_tint := Color(0.52, 0.84, 0.89)
@export_range(0.0, 0.3, 0.005) var shaft_gain := 0.075
@export_range(1, 32, 1) var dust_count := 20
@export_range(0.02, 0.15, 0.005) var dust_size := 0.075
@export_range(0.0, 1.0, 0.05) var dust_gain := 0.5
@export_group("LED and Steam")
@export_range(0.0, 1.0, 0.05) var led_gain := 0.4
@export_range(0.0, 0.4, 0.01) var spill_gain := 0.15
@export_range(0.0, 1.0, 0.05) var steam_gain := 0.35
@export_range(2.5, 10.0, 0.1) var steam_period := 3.8
@export_group("Water")
@export var drips_enabled := true
@export_range(0.8, 6.0, 0.1) var drip_period := 1.7
@export_range(0.0, 1.0, 0.05) var water_gain := 0.5
@export_range(0.0, 1.0, 0.05) var ripple_gain := 0.5
@export_group("Size at Gameplay Zoom")
@export_range(0.5, 4.0, 0.1) var floor_height_scale := 1.0
@export_range(0.5, 3.0, 0.05) var shaft_width := 1.0
@export_range(0.5, 3.0, 0.05) var steam_size := 1.0
@export_range(0.5, 2.0, 0.05) var steam_rise := 1.0
@export_range(0.5, 2.0, 0.05) var spill_size := 1.0
@export_range(30.0, 180.0, 1.0) var puddle_width := 100.0
@export_range(0.5, 2.5, 0.05) var water_detail_size := 1.0

@export_group("Approved Video Clips - clear to restore native")
@export var approved_shafts_clip: Clip
@export var approved_led_clip: Clip
@export var approved_mist_clip: Clip
@export_range(0.25,2.0,0.05) var clip_speed := 1.0

func signature() -> int:
	return hash([haze_tint, haze_opacity, floor_opacity, drift_speed, light_tint,
		shaft_gain, dust_count, dust_size, dust_gain, led_gain, spill_gain,
		steam_gain, steam_period, drips_enabled, drip_period, water_gain, ripple_gain,
		floor_height_scale, shaft_width, steam_size, steam_rise, spill_size, puddle_width, water_detail_size,clip_speed,approved_shafts_clip,approved_led_clip,approved_mist_clip])

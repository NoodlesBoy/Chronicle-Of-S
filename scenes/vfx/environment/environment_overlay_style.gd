@tool
extends Resource
const Clip := preload("res://scenes/vfx/environment/flow_vfx_clip.gd")
@export var enabled := true
@export_group("Existing LED accents")
@export var tint := Color(0.55,0.87,0.94)
@export_range(0.0,1.0,0.05) var light_gain := 0.45
@export_range(50.0,220.0,5.0) var light_length := 140.0
@export_range(4.0,16.0,0.1) var flicker_period := 8.0
@export_group("Small electrical discharge")
@export_range(0.0,1.0,0.05) var arc_gain := 0.7
@export_range(2.0,10.0,0.1) var arc_period := 4.5
@export_group("Falling dust and air drift")
@export_range(0.0,1.0,0.05) var dust_gain := 0.65
@export_range(1,24,1) var dust_count := 18
@export_range(0.08,0.5,0.01) var dust_size := 0.19
@export_range(3.0,12.0,0.1) var dust_period := 4.8
@export_range(0.0,1.0,0.05) var draft_gain := 0.45
@export_range(1,24,1) var draft_count := 16
@export_range(0.5,2.0,0.1) var draft_speed := 1.0
@export_group("Soft atmosphere")
@export_range(0.0,0.2,0.01) var haze_opacity := 0.04
@export_range(0.0,0.4,0.01) var floor_opacity := 0.1
@export_group("Size and Motion")
@export_range(0.5,3.5,0.1) var effect_scale := 1.0
@export_range(0.1,0.5,0.01) var draft_size := 0.18
@export_range(0.0,0.6,0.05) var gust_strength := 0.0
@export_range(1.0,3.0,0.1) var floor_height_scale := 1.0
@export_range(0.5,2.0,0.1) var mist_speed := 0.5
@export_range(1.0,3.0,0.1) var dust_burst := 1.2
@export_range(0.0,0.4,0.01) var glow_gain := 0.06

@export_group("Approved Video Clips - clear to restore native")
@export var approved_arc_clip: Clip
@export var approved_led_clip: Clip
@export var approved_dust_clip: Clip
@export var approved_mist_clip: Clip
@export_range(0.25,2.0,0.05) var clip_speed := 1.0
@export_range(0.5,2.0,0.05) var video_dust_scale := 1.0

func signature() -> int:
	return hash([enabled,tint,light_gain,light_length,flicker_period,arc_gain,arc_period,
		dust_gain,dust_count,dust_size,dust_period,draft_gain,draft_count,draft_speed,haze_opacity,floor_opacity,
		effect_scale,draft_size,gust_strength,floor_height_scale,mist_speed,dust_burst,glow_gain,clip_speed,video_dust_scale,approved_arc_clip,approved_led_clip,approved_dust_clip,approved_mist_clip])

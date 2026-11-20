@tool
extends Resource
const Clip := preload("res://scenes/vfx/environment/flow_vfx_clip.gd")
@export var enabled := true
@export_group("LED on existing metal edges")
@export_range(0.0,0.6,0.01) var led_gain := 0.36
@export_range(250.0,800.0,10.0) var led_spacing := 440.0
@export_range(35.0,110.0,1.0) var led_length := 86.0
@export var led_clip: Clip
@export_group("Local contact sparks")
@export_range(0.0,0.8,0.01) var spark_gain := 0.52
@export_range(4.0,12.0,0.1) var spark_period := 6.8
@export_range(0.12,0.5,0.01) var spark_lifetime := 0.38
@export_range(0,2,1) var spark_cap := 2
@export var spark_clip: Clip
@export_group("User video - small lightning along the path")
@export var bolt_clip: Clip
@export_range(0.0,0.8,0.01) var bolt_gain := 0.5
@export_range(3.5,18.0,0.1) var bolt_period := 4.8
@export_range(0.7,2.0,0.05) var bolt_lifetime := 1.25
@export_range(55.0,145.0,1.0) var bolt_length := 116.0
@export_range(200.0,600.0,10.0) var bolt_spacing := 320.0
@export_range(0,3,1) var bolt_cap := 3
@export_range(100.0,240.0,5.0) var bolt_min_distance := 125.0
@export var bolt_angles := PackedFloat32Array([0.0,-28.0,28.0,-58.0,58.0,-82.0,82.0])
@export var bolt_mirror := true

func signature() -> int:
	return hash([enabled,led_gain,led_spacing,led_length,led_clip,spark_gain,
		spark_period,spark_lifetime,spark_cap,spark_clip,bolt_gain,bolt_period,
		bolt_length,bolt_cap,bolt_clip,bolt_lifetime,bolt_spacing,
		bolt_min_distance,bolt_angles,bolt_mirror])

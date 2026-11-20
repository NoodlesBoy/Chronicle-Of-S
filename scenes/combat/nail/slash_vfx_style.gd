@tool
extends Resource
## Shared visual controls. Open hollow_knight_style.tres in the Godot Inspector.

@export_group("Clean First Strike")
@export var clean_first_enabled := true
@export var clean_size := Vector2(145.0, 120.0)
@export_range(0.18, 0.55, 0.01) var clean_belly := 0.32
@export var clean_offset := Vector2(8.0, -12.0)
@export_range(0.0, 0.6, 0.01) var clean_glow := 0.18
@export_range(1.0, 10.0, 0.5) var clean_glow_width := 4.0
@export_range(0.12, 0.45, 0.01) var clean_draw_end := 0.24
@export_range(0.3, 0.65, 0.01) var clean_erase_start := 0.40
@export_range(0.7, 1.0, 0.01) var clean_erase_end := 0.94

@export_group("Clean Combo")
@export var clean_combo_enabled := true
@export var second_size := Vector2(150.0, 122.0)
@export var third_size := Vector2(174.0, 140.0)
@export var charged_size := Vector2(208.0, 144.0)
@export var counter_size := Vector2(192.0, 146.0)
@export var air_size := Vector2(130.0, 112.0)
@export_range(0.18, 0.55, 0.01) var heavy_belly := 0.34
@export_range(0.0, 0.6, 0.01) var heavy_glow := 0.25

@export_group("Crescent")
@export_range(0.0, 1.5, 0.05) var pose_gain := 0.85
@export_range(0.0, 1.0, 0.05) var brush_body := 0.55
@export_range(0.08, 0.4, 0.01) var normal_sweep := 0.16
@export_range(0.12, 0.5, 0.01) var heavy_sweep := 0.24
@export_range(0.12, 0.5, 0.01) var charged_sweep := 0.26
@export_range(0.12, 0.5, 0.01) var counter_sweep := 0.20
@export var crescent_size := Vector2(322.0, 158.0)
@export var crescent_tint := Color(0.78, 0.86, 1.0)
@export_range(0.15, 0.6, 0.01) var draw_end := 0.36
@export_range(0.2, 0.7, 0.01) var erase_start := 0.38
@export_range(0.71, 1.0, 0.01) var erase_end := 0.86
@export_range(0.02, 0.2, 0.005) var afterglow := 0.085

@export_group("Contact Rays")
@export var ray_lengths := Vector3(510.0, 360.0, 280.0)
@export_range(0.4, 2.0, 0.05) var ray_thickness := 1.0
@export_range(0.12, 0.4, 0.01) var ray_lifetime := 0.24
@export_range(0.0, 2.0, 0.05) var ray_glow := 0.85

@export_group("Normal Hit - Short Streaks")
@export var normal_ray_lengths := Vector2(360.0, 260.0)
@export_range(0.2, 1.5, 0.05) var normal_thickness := 0.90
@export_range(0.0, 1.5, 0.05) var normal_glow := 0.75
@export_range(0.10, 0.40, 0.01) var normal_lifetime := 0.24

@export_group("Heavy Hit - Soft Aura")
@export_range(20.0, 220.0, 1.0) var aura_radius := 145.0
@export_range(0.0, 1.5, 0.05) var aura_gain := 0.80
@export var aura_tint := Color(0.52, 0.83, 1.0)

@export_group("Hit Feedback")
@export var hitstop_enabled := true
@export_range(0.0, 0.10, 0.005) var normal_hitstop := 0.035
@export_range(0.0, 0.12, 0.005) var heavy_hitstop := 0.055
@export_range(0.0, 1.0, 0.05) var flash_gain := 0.90
@export_range(0.02, 0.15, 0.005) var flash_duration := 0.065
@export_range(0.0, 10.0, 0.25) var normal_shake := 1.75
@export_range(0.0, 14.0, 0.25) var heavy_shake := 3.5

@export_group("Fine Electrical Sparks")
@export_range(0, 8, 1) var spark_count := 5
@export_range(10.0, 90.0, 1.0) var spark_reach := 45.0
@export_range(0.0, 1.0, 0.05) var electric_gain := 0.26
@export_range(30.0, 140.0, 1.0) var electric_max_size := 78.0

@tool
extends Resource

@export_group("Ambient Depth")
@export_range(0, 40, 1) var near_motes := 12
@export_range(0, 40, 1) var far_motes := 16
@export_range(0.0, 1.0, 0.05) var ambient_opacity := 0.65
@export var ambient_area := Vector2(1050, 620)
@export var mote_scale := Vector2(0.13, 0.25)
@export var mote_drift := Vector2(3.0, 8.0)

@export_group("Feet and Dash")
@export_range(0.0, 2.0, 0.05) var dust_gain := 0.9
@export var dust_tint := Color(0.56, 0.64, 0.69, 0.28)
@export_range(0.5, 1.6, 0.05) var dust_size := 1.0
@export_range(0.0, 1.0, 0.05) var dash_gain := 0.62
@export var dash_ghosts := true
@export_range(3, 10, 1) var ghost_count := 7
@export_range(0.0, 0.5, 0.01) var ghost_opacity := 0.18
@export_range(0.08, 0.5, 0.01) var ghost_lifetime := 0.28
@export_range(0.02, 0.10, 0.005) var ghost_interval := 0.035

@export_group("Jump and Run Dust")
@export_range(0.0, 1.0, 0.05) var jump_gain := 0.6
@export_range(0.0, 1.0, 0.05) var air_jump_gain := 0.65
@export_range(0.5, 1.8, 0.05) var jump_size := 1.0
@export_range(0.65, 1.4, 0.05) var jump_stroke_width := 1.0
@export var run_dust_enabled := true
@export_range(0.0, 1.0, 0.05) var run_dust_gain := 0.55
@export_range(40.0, 140.0, 2.0) var run_dust_distance := 72.0

@export_group("Ground Response")
@export var response_enabled := true
@export_range(0.0, 1.5, 0.05) var wake_gain := 0.65
@export_range(40.0, 150.0, 1.0) var wake_radius := 96.0
@export_range(0.0, 1.5, 0.05) var landing_gain := 0.8

@export_group("Map Response")
@export var map_response_enabled := true
@export_range(0.0, 1.0, 0.05) var platform_gain := 0.45
@export_range(0.0, 1.0, 0.05) var data_gain := 0.55
@export_range(0.0, 1.0, 0.05) var laser_warning_gain := 0.65

@export_group("Map Atmosphere")
@export var atmosphere_enabled := true
@export_range(0.0, 1.0, 0.05) var cyber_detail_gain := 0.82
@export_range(0.0, 0.5, 0.01) var cryo_cold_gain := 0.18
@export_range(0.0, 0.4, 0.01) var condensation_gain := 0.12
@export_range(0.0, 0.7, 0.01) var podium_pulse_gain := 0.35
@export_range(0.0, 0.5, 0.01) var analysis_scan_gain := 0.28
@export_range(0.0, 0.5, 0.01) var server_activity_gain := 0.24
@export_range(0.0, 0.5, 0.01) var background_arc_gain := 0.24
@export_range(8.0, 24.0, 0.5) var background_arc_period := 14.0
@export_range(0.3, 1.5, 0.05) var atmosphere_speed := 1.0

@export_group("Cyborg Shutdown")
@export var death_enabled := true
@export_range(0.0, 2.0, 0.05) var death_gain := 0.85
@export_range(2, 8, 1) var metal_fragments := 5

@export_group("Equipment")
@export_range(0.0, 2.0, 0.05) var smoke_gain := 0.85
@export var smoke_tint := Color(0.64, 0.76, 0.82, 0.23)
@export_range(0.0, 2.0, 0.05) var checkpoint_gain := 0.8
@export_range(0.0, 2.0, 0.05) var skill_gain := 0.7
@export var equipment_leds := true
@export_range(0.0, 1.0, 0.05) var led_gain := 0.3

@export_group("Door Unlock")
@export_range(0.0, 1.0, 0.05) var door_gain := 0.5

@export_group("Small Enemy Feedback")
@export_range(0.0, 1.0, 0.05) var enemy_hit_gain := 0.65
@export_range(0.0, 1.0, 0.05) var enemy_defeat_gain := 0.6
@export_range(0.0, 1.0, 0.05) var enemy_attack_gain := 0.55
@export_range(0.6, 1.4, 0.05) var enemy_vfx_size := 1.0

@export_group("Boss Contact Detail")
@export_range(0.65, 1.4, 0.05) var boss_contact_size := 1.0
@export_range(0.0, 1.0, 0.05) var boss_armor_gain := 0.65
@export_range(0.18, 0.38, 0.01) var boss_contact_duration := 0.30

@export_group("Boss Feedback")
@export_range(0.0, 1.0, 0.05) var boss_attack_gain := 0.5
@export_range(0.0, 1.0, 0.05) var boss_hit_gain := 0.3
@export_range(0.0, 1.0, 0.05) var boss_phase_gain := 0.45
@export_range(0.0, 1.0, 0.05) var boss_defeat_gain := 0.5
@export_range(35.0, 110.0, 1.0) var boss_radius := 64.0

@export_group("Quiz Feedback")
@export_range(0.0, 1.0, 0.05) var quiz_gain := 0.6
@export_range(0.15, 0.65, 0.01) var quiz_feedback_duration := 0.45

@export_group("Pickup Receipt")
@export_range(0.0, 1.0, 0.05) var pickup_gain := 0.65
@export_range(0.5, 1.5, 0.05) var pickup_size := 1.0
@export_range(0.4, 1.2, 0.05) var pickup_duration := 0.8
@export_range(12.0, 56.0, 1.0) var pickup_arc_height := 32.0

@export_group("Laser Beam")
@export_range(0.35, 1.2, 0.05) var laser_beam_gain := 0.85
@export_range(0.65, 1.25, 0.05) var laser_beam_width := 1.0

@export_group("Laser Contact")
@export_range(0.0, 1.0, 0.05) var laser_contact_gain := 0.65

@export_group("Foreground Depth")
@export var foreground_enabled := true
@export_range(0, 12, 1) var foreground_count := 6
@export_range(0.0, 0.3, 0.01) var foreground_opacity := 0.16
@export_range(0.5, 1.8, 0.05) var foreground_size := 1.0
@export_range(0.0, 2.0, 0.1) var foreground_speed := 1.0
@export_range(0.0, 0.4, 0.01) var foreground_parallax := 0.18

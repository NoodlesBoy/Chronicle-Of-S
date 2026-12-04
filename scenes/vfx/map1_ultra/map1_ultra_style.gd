@tool
extends Resource
## Master tuning profile for Map 1 Textured & Shader VFX Suite (Zero Vector-Scribbles).

@export var enabled := true

@export_group("R01 Awakening & Lab Props")
@export_range(0.0, 2.0, 0.05) var cryo_chamber_vapor_gain := 0.95
@export_range(0.0, 2.0, 0.05) var s1_awakening_gain := 1.0
@export_range(0.0, 2.0, 0.05) var cracked_door_blast_gain := 1.0
@export_range(0.0, 2.0, 0.05) var reactor_shimmer_gain := 0.9

@export_group("2.5D Atmosphere & Lighting")
@export_range(0.0, 2.0, 0.05) var canopy_godrays_gain := 0.9
@export_range(0.0, 2.0, 0.05) var floor_reflection_gain := 0.8
@export_range(0.0, 2.0, 0.05) var rim_spill_gain := 0.85
@export_range(0.0, 2.0, 0.05) var pit_haze_gain := 0.85

@export_group("Combat, Tech & Bosses")
@export_range(0.0, 2.0, 0.05) var slash_wall_sparks_gain := 0.95
@export_range(0.0, 2.0, 0.05) var parry_flare_gain := 1.0
@export_range(0.0, 2.0, 0.05) var ground_slash_wake_gain := 0.9
@export_range(0.0, 2.0, 0.05) var hologram_terminal_gain := 0.9
@export_range(0.0, 2.0, 0.05) var checkpoint_gate_gain := 0.95
@export_range(0.0, 2.0, 0.05) var monster_vfx_gain := 1.0
@export_range(0.0, 2.0, 0.05) var boss_cinema_gain := 0.95
@export_range(0.0, 2.0, 0.05) var city_portal_leak_gain := 0.95

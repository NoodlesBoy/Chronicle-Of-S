extends Node

@onready var level: Node2D = $MovementLab
@onready var sam: CharacterBody2D = $MovementLab/Actors/Sam
@onready var player: CharacterBody2D = $MovementLab/Actors/Sam
@onready var camera: Camera2D = $MovementLab/CameraRig/FollowCamera
@onready var hud: CanvasLayer = $MovementLab/UI/HUD
var debug_view := false
var progression: Node:
	get: return get_node("/root/GameManager")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_touch"):
		progression.set_touch_controls_enabled(not progression.touch_controls_enabled)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("restart_test"):
		level.reset_test_run()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("debug"):
		debug_view = not debug_view
		player.set_debug_enabled(debug_view)
		hud.set_debug_enabled(debug_view)
		get_viewport().set_input_as_handled()

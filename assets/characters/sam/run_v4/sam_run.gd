extends Node2D
## Sam - run cycle (Skeleton2D + Bone2D cutout, keyframed in AnimationPlayer "run_refined"; "run_backup" = previous version).
## Up/Down: change run speed. Space: pause/resume.

## Animation played on start (sam_run_v3.tscn uses "run_v3").
@export var anim_name: StringName = &"run_refined"

@export var run_speed := 1.0:
	set(v):
		run_speed = clampf(v, 0.1, 3.0)
		if is_node_ready():
			$AnimationPlayer.speed_scale = run_speed

func _ready() -> void:
	$AnimationPlayer.speed_scale = run_speed
	$AnimationPlayer.play(anim_name)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		run_speed += 0.1
	elif event.is_action_pressed("ui_down"):
		run_speed -= 0.1
	elif event.is_action_pressed("ui_accept"):
		var ap: AnimationPlayer = $AnimationPlayer
		if ap.is_playing(): ap.pause()
		else: ap.play()

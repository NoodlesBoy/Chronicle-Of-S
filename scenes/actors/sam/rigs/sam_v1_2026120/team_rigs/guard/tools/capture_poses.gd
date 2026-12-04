extends Node2D
## Chụp các khung guard_idle / guard_impact ra tools/preview/*.png để kiểm tra.
## Chạy:  Godot.exe --path . res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/guard/tools/capture_poses.tscn

const SAMPLES := {
	"guard_idle": [0.0, 0.3, 0.63, 0.9, 1.2],
	"guard_impact": [0.0, 0.02, 0.045, 0.07, 0.1, 0.14, 0.19, 0.26],
}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/guard/tools/preview"))
	var sam: SamGuard = load("res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/guard/scenes/sam_guard.tscn").instantiate()
	sam.position = Vector2(360, 660)
	sam.hitstop_ms = 0
	add_child(sam)
	await get_tree().process_frame
	var ap: AnimationPlayer = sam.get_node("AnimationPlayer")
	for anim_name in SAMPLES:
		for t in SAMPLES[anim_name]:
			ap.play(anim_name, 0.0)
			ap.seek(t, true)
			ap.pause()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/guard/tools/preview/%s_%03d.png" % [anim_name, int(round(t * 1000))])
	get_tree().quit()

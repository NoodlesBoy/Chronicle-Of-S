extends Node2D
## Xem thử animation nhảy.
## Space: tạm dừng / chạy tiếp   R: phát lại từ đầu
## 1: run_to_jump (trọn cú nhảy)  2: jump_start  3: jump_air  4: jump_land  0: old_run_to_jump (bản cũ)
## Mũi tên trái/phải (khi đang dừng): lùi / tiến 1 frame

const CLIPS := {KEY_1: "run_to_jump", KEY_2: "jump_start", KEY_3: "jump_air", KEY_4: "jump_land", KEY_0: "old_run_to_jump"}
const REPLAY_DELAY := 0.6

@onready var anim_player: AnimationPlayer = $AnimationPlayer
var current := "run_to_jump"


func _ready() -> void:
	anim_player.animation_finished.connect(_on_finished)
	_play(current)


func _play(clip: String) -> void:
	if not anim_player.has_animation(clip):
		return
	current = clip
	anim_player.play(clip)
	anim_player.seek(0.0, true)


func _on_finished(_n: StringName) -> void:
	await get_tree().create_timer(REPLAY_DELAY).timeout
	if not anim_player.is_playing():
		_play(current)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		if anim_player.is_playing():
			anim_player.pause()
		else:
			anim_player.play()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k == KEY_R:
			_play(current)
		elif CLIPS.has(k):
			_play(CLIPS[k])
		elif (k == KEY_LEFT or k == KEY_RIGHT) and not anim_player.is_playing():
			var t := anim_player.current_animation_position + (1.0 if k == KEY_RIGHT else -1.0) / 24.0
			anim_player.seek(clampf(t, 0.0, anim_player.current_animation_length), true)

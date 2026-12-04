extends Node2D
## Xem thử cú nhảy mới trên rig Chạy v4 (sam_jump_v4.tscn, dựng bằng tools/make_jump_anim.py).
## Sam chạy run_v4, tự nhảy định kỳ: nhảy bắt đầu đúng khung chạy (meta jump_from_run_t) và chạy tiếp
## đúng khung run_after_jump_t sau khi tiếp đất -> không giật pose, không đổi kích thước.
## Phím:
##   J / ↑ : nhảy (đợi tới khung chạy đúng nhịp rồi bật, như game nên làm)
##   N     : nhảy ngay (hòa 0.08 s từ khung chạy hiện tại)
##   A     : bật / tắt tự nhảy
##   1     : xem lặp run_to_jump   2: jump_start   3: jump_air   4: jump_land   0: chạy lặp
##   Space : dừng / chạy tiếp      ← / → : lùi / tiến 1 frame (1/60 s) khi đang dừng
##   S     : chậm 0.25x / bình thường

const JUMP := &"run_to_jump"
const AUTO_INTERVAL := 2.2
const GROUND_SPEED := 1760.0

@onready var rig: Node2D = $SamJumpV4
@onready var ap: AnimationPlayer = $SamJumpV4/AnimationPlayer
@onready var hud: Label = $HUD/Info
@onready var stripes: Node2D = $Stripes

var run_anim := &"run_v4"
var jump_from := 0.0
var run_after := 0.1725
var auto := true
var auto_timer := 1.0
var waiting := false        # jump requested, waiting for the run frame
var _prev_run_t := 0.0
var loop_clip := &""
var _scroll := 0.0


func _ready() -> void:
	run_anim = StringName(rig.get_meta(&"run_anim", String(run_anim)))
	jump_from = rig.get_meta(&"jump_from_run_t", jump_from)
	run_after = rig.get_meta(&"run_after_jump_t", run_after)
	ap.animation_finished.connect(_on_finished)
	stripes.draw.connect(_draw_stripes)
	_run(0.0)


func _run(at: float, blend := -1.0) -> void:
	loop_clip = &""
	ap.play(run_anim, blend)
	ap.seek(at, true)


func _jump_now(blend := -1.0) -> void:
	waiting = false
	ap.play(JUMP, blend)
	ap.seek(0.0, true)


func _on_finished(anim: StringName) -> void:
	if loop_clip != &"":
		await get_tree().create_timer(0.5).timeout
		if loop_clip != &"" and not ap.is_playing():
			ap.play(loop_clip)
			ap.seek(0.0, true)
		return
	if anim == JUMP:
		_run(run_after)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_J, KEY_UP:
			if ap.current_animation == run_anim:
				waiting = true
		KEY_N:
			_jump_now(0.08)
		KEY_A:
			auto = not auto
		KEY_0:
			_run(0.0)
		KEY_1, KEY_2, KEY_3, KEY_4:
			var clips := {KEY_1: &"run_to_jump", KEY_2: &"jump_start", KEY_3: &"jump_air", KEY_4: &"jump_land"}
			loop_clip = clips[event.keycode]
			waiting = false
			ap.play(loop_clip)
			ap.seek(0.0, true)
		KEY_SPACE:
			if ap.is_playing():
				ap.pause()
			else:
				ap.play()
		KEY_LEFT, KEY_RIGHT:
			if not ap.is_playing():
				var step := (1.0 if event.keycode == KEY_RIGHT else -1.0) / 60.0
				ap.seek(clampf(ap.current_animation_position + step, 0.0, ap.current_animation_length), true)
		KEY_S:
			ap.speed_scale = 1.0 if ap.speed_scale < 1.0 else 0.25


func _process(dt: float) -> void:
	var playing := ap.is_playing()
	var anim := ap.current_animation
	if playing and anim == run_anim and loop_clip == &"":
		if auto:
			auto_timer -= dt * ap.speed_scale
			if auto_timer <= 0.0:
				auto_timer = AUTO_INTERVAL
				waiting = true
		var t := ap.current_animation_position
		# start the jump exactly on the run frame jump_from (crossing it this frame, loop wrap included)
		if waiting and ((_prev_run_t < jump_from and t >= jump_from) or (t < _prev_run_t and (jump_from >= _prev_run_t or jump_from <= t))):
			_jump_now()
		_prev_run_t = t
	if playing:
		_scroll += GROUND_SPEED * dt * ap.speed_scale
	stripes.queue_redraw()
	var shown := String(anim) if anim != &"" else String(ap.assigned_animation)
	hud.text = "%s  t=%.3f / %.3f   %s%s%s\n" % [shown, ap.current_animation_position, ap.current_animation_length,
		"tự nhảy" if auto else "tự nhảy: tắt", "  (đợi nhịp...)" if waiting else "", "  (dừng)" if not playing else ""] \
		+ "J/↑ nhảy đúng nhịp | N nhảy ngay | A tự nhảy | 1-4 xem từng clip, 0 chạy | Space dừng, ←/→ frame | S chậm"


func _draw_stripes() -> void:
	var off := fposmod(_scroll, 240.0)
	for k in range(-4, 14):
		var x := k * 240.0 - off - 1200.0
		stripes.draw_rect(Rect2(x, 14.0, 120.0, 10.0), Color(0.45, 0.5, 0.6, 0.9))

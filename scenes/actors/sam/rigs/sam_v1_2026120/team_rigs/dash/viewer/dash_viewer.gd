extends Node2D
# Xem thử animation Dash của Sam trên rig Run V4 (scenes/actors/sam/sam_dash_v4_rig.tscn), không cần cả game.
# Các mốc thời gian đọc từ metadata của rig (tools/build_sam_dash_v4.gd ghi vào).
# Phím:
#   Space  : dash (giữ tư thế chạy 0.25 s rồi chạy tiếp run_v4 từ lúc chân trước chạm đất, hòa 0.1 s)
#   1      : chạy lặp (run_v4)
#   2      : tự động lặp chạy → dash → chạy (mặc định)
#   3      : giữ pose dash
#   P      : tạm dừng / chạy tiếp;  ← / → : lùi / tiến 1 frame (1/60 s) khi đang dừng
#   S      : chậm 0.25x / bình thường
#   F      : lật hướng trái / phải
#   E      : bật / tắt hiệu ứng dash xem thử (tia lửa, dư ảnh, vệt tốc độ, tia ma sát; viewer/dash_fx.gd)
#   J      : bật / tắt đường dò hướng tia phản lực (vàng = chân gần, cam = chân xa)

var RUN_ANIM := &"run_v4"   # đọc từ rig meta run_anim (tools/make_dash_anim.py)
const DASH_ANIM := &"dash"
const DASH_BLEND := 0.06      # hòa từ khung chạy hiện tại sang Dash
var RUN_AFTER_DASH_T := 0.487 # đọc từ rig meta run_after_dash_t
var DASH_EXIT_BLEND := 0.1   # meta dash_exit_blend: hòa Dash -> Run khi chạy tiếp
var JET_FULL_FROM := 0.06     # meta dash_key_lunge
var JET_FULL_TO := 0.18       # meta dash_key_glide
const JET_FADE_END := 0.25
const AUTO_INTERVAL := 1.4
const JET_PATHS := {
	"thigh": ^"Skeleton2D/root/hips/thigh_F/JetThigh_F",
	"heel": ^"Skeleton2D/root/hips/thigh_F/shin_F/foot_F/JetHeel_F",
	"thigh_far": ^"Skeleton2D/root/hips/thigh_B/JetThigh_B",
	"heel_far": ^"Skeleton2D/root/hips/thigh_B/shin_B/foot_B/JetHeel_B",
}

@export var beam_length := 520.0
@onready var holder: Node2D = $Holder
@onready var rig: Node2D = $Holder/SamRig
@onready var ap: AnimationPlayer = $Holder/SamRig/AnimationPlayer
@onready var jet_layer: Node2D = $JetGuides
@onready var hud: Label = $HUD/Info
@onready var fx = $DashFX   # viewer/dash_fx.gd (untyped: calls its own methods)

var mode := 2
var facing := 1.0
var slow := false
var show_jets := false
var auto_timer := 0.6
var _beams := {}
var _dots := {}
var _shot_timer := -1.0

func _ready() -> void:
	RUN_ANIM = StringName(rig.get_meta(&"run_anim", String(RUN_ANIM)))
	RUN_AFTER_DASH_T = rig.get_meta(&"run_after_dash_t", RUN_AFTER_DASH_T)
	DASH_EXIT_BLEND = rig.get_meta(&"dash_exit_blend", DASH_EXIT_BLEND)
	JET_FULL_FROM = rig.get_meta(&"dash_key_lunge", JET_FULL_FROM)
	JET_FULL_TO = rig.get_meta(&"dash_key_glide", JET_FULL_TO)
	ap.animation_finished.connect(_on_anim_finished)
	fx.setup(rig, JET_PATHS)
	for k in JET_PATHS:
		var far: bool = k.ends_with("_far")
		var line := Line2D.new()
		line.width = 6.0 if far else 10.0
		line.default_color = Color(1.0, 0.6, 0.2, 0.6) if far else Color(1.0, 0.9, 0.2, 0.9)
		line.points = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
		jet_layer.add_child(line)
		_beams[k] = line
		var dot := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 12:
			pts.append(Vector2.from_angle(TAU * i / 12.0) * (6.0 if far else 8.0))
		dot.polygon = pts
		dot.color = line.default_color
		jet_layer.add_child(dot)
		_dots[k] = dot
	_play_run(0.0)
	if "--screenshot" in OS.get_cmdline_user_args():
		_shot_timer = 0.5   # dash khi còn 0.08 s → chụp đúng pose lao người

func _play_run(at: float, blend := -1.0) -> void:
	ap.play(RUN_ANIM, blend)
	ap.seek(at, true)

func _dash() -> void:
	if ap.assigned_animation == DASH_ANIM:
		ap.play(DASH_ANIM)
		ap.seek(0.0, true)
	else:
		ap.play(DASH_ANIM, DASH_BLEND)   # bắt đầu từ dáng chạy đang có

func _on_anim_finished(anim: StringName) -> void:
	if anim == DASH_ANIM and mode != 3:
		_play_run(RUN_AFTER_DASH_T, DASH_EXIT_BLEND)

func _jet_strength() -> float:
	if ap.current_animation != DASH_ANIM:
		return 0.0
	var t := ap.current_animation_position
	if t < JET_FULL_FROM:
		return t / JET_FULL_FROM
	if t <= JET_FULL_TO:
		return 1.0
	return clampf(inverse_lerp(JET_FADE_END, JET_FULL_TO, t), 0.0, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_SPACE:
			if mode == 3:
				mode = 2
			_dash()
		KEY_1:
			mode = 1; _play_run(0.0)
		KEY_2:
			mode = 2; auto_timer = 0.3; _play_run(0.0)
		KEY_3:
			mode = 3; ap.play(DASH_ANIM); ap.seek(JET_FULL_FROM, true); ap.pause()
		KEY_P:
			if ap.is_playing(): ap.pause()
			else: ap.play()
		KEY_LEFT, KEY_RIGHT:
			if not ap.is_playing() and ap.current_animation != &"":
				var step := (1.0 if event.keycode == KEY_RIGHT else -1.0) / 60.0
				ap.seek(clampf(ap.current_animation_position + step, 0.0, ap.current_animation_length), true)
		KEY_S:
			slow = not slow
			ap.speed_scale = 0.25 if slow else 1.0
		KEY_F:
			facing = -facing
		KEY_J:
			show_jets = not show_jets
		KEY_E:
			fx.enabled = not fx.enabled
			if not fx.enabled:
				fx.clear()

func _process(dt: float) -> void:
	holder.scale.x = absf(holder.scale.x) * facing
	if mode == 2 and ap.is_playing():
		auto_timer -= dt * ap.speed_scale
		if auto_timer <= 0.0:
			auto_timer = AUTO_INTERVAL
			_dash()
	var s := _jet_strength()
	if mode == 3:
		s = 1.0
	var dashing := ap.current_animation == DASH_ANIM or (mode == 3 and ap.assigned_animation == DASH_ANIM)
	fx.update_fx(dt, dashing, s, facing, ap.is_playing(), ap.current_animation_position)
	for k in JET_PATHS:
		var m := rig.get_node_or_null(JET_PATHS[k]) as Marker2D
		var vis := show_jets and m != null
		_beams[k].visible = vis
		_dots[k].visible = vis
		if not vis:
			continue
		var p := jet_layer.to_local(m.global_position)
		var d := Vector2.from_angle(m.global_rotation)
		_beams[k].points = PackedVector2Array([p, p + d * beam_length * s])
		_dots[k].position = p
	var anim := String(ap.current_animation) if ap.current_animation != &"" else String(ap.assigned_animation)
	hud.text = "%s  t=%.3f / %.2f   tia=%.2f   hướng=%s   tốc độ=%s%s\n" % [
		anim, ap.current_animation_position, ap.current_animation_length, s,
		"phải" if facing > 0 else "trái", "0.25x" if slow else "1x", "  (dừng)" if not ap.is_playing() else ""] \
		+ "Space dash | 1 chạy | 2 tự lặp | 3 giữ pose | P dừng, ←/→ từng frame | S chậm | F lật | E hiệu ứng | J đường dò tia"
	if _shot_timer > 0.0:
		_shot_timer -= dt
		if _shot_timer <= 0.08 and _shot_timer + dt > 0.08:
			_dash()
		if _shot_timer <= 0.0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://scenes/actors/sam/rigs/sam_v1_2026120/team_rigs/dash/viewer/screenshot.png")
			get_tree().quit()

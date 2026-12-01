@tool
class_name SamGuard
extends Node2D
## Sam – Đỡ đòn (Guard / Block).
##
## Cả nhân vật là MỘT ảnh trên lưới Polygon2D (Mesh Deformation) với 9 xương nhỏ.
## Hai animation `guard_idle` và `guard_impact` được DỰNG TỪ CÁC THÔNG SỐ bên dưới
## (Inspector) rồi lưu thành keyframe thật trong AnimationPlayer:
##   - đổi thông số  ->  bấm "Dựng lại animation" (hoặc chạy game, tự dựng lại)
##   - muốn sửa keyframe tay  ->  tắt `auto_rebuild_on_ready` để không bị ghi đè.
##
## Visual Recoil (giật lùi hình ảnh) chỉ di chuyển node `Visual/Recoil` -> không đụng
## collision. Knockback thật được phát qua signal `knockback_requested` để gameplay tự xử lý.

signal guard_impacted(hit_global_position: Vector2, strength: float)
signal knockback_requested(impulse: Vector2)

const CHARACTER_HEIGHT_TEX := 1176.0   # chiều cao nhân vật trong ảnh gốc (px)
const BONE_ROOT := "Visual/Recoil/Rig/Skeleton2D/Root"
const P_HIPS := BONE_ROOT + "/Hips"
const P_CHEST := P_HIPS + "/Chest"
const P_HEAD := P_CHEST + "/Head"
const P_AHOGE := P_HEAD + "/Ahoge"
const P_HAIRB := P_HEAD + "/HairBack"
const P_ARMS := P_CHEST + "/Arms"
const P_KNEEF := BONE_ROOT + "/KneeF"
const P_KNEEB := BONE_ROOT + "/KneeB"
const P_FLASH := P_ARMS + "/SwordFlash"
const P_RECOIL := "Visual/Recoil"

@export_tool_button("Dựng lại animation", "Reload") var rebuild_animations_button: Callable = build_animations

@export var auto_rebuild_on_ready := true
## Tỷ lệ hiển thị (ảnh gốc 1176 px cao). 0.5 = cùng cỡ thân với Idle / Run V5 / Dash / Jump
## (đã đối chiếu 01/12/2026: đôi bốt, đùi, thân khớp với Idle đã đồng bộ cao ~679 px).
@export_range(0.1, 2.0, 0.01) var display_scale := 0.5:
	set(v):
		display_scale = v
		_apply_visual_transform()
## Hướng nhìn. Recoil / VFX / knockback tự lật theo.
@export var facing_right := true:
	set(v):
		facing_right = v
		_apply_visual_transform()

## Phóng to đầu (bone Head, gồm cả tóc). Các animate khác dùng đầu to hơn ảnh vẽ gốc
## (Run V4 lấy đầu V3, Idle x1.15) -> 1.12 cho đầu Guard bằng đúng cỡ đầu Idle / Run.
@export_range(0.8, 1.4, 0.01) var head_scale := 1.12

@export_group("Guard Idle")
@export_range(0.3, 4.0, 0.05, "suffix:s") var idle_length := 1.5
@export_range(0.1, 3.0, 0.05) var idle_speed := 1.0
## Tỷ lệ thời gian hít vào trong 1 vòng (hít nhanh – thở ra chậm = căng, tập trung).
@export_range(0.2, 0.8, 0.01) var idle_inhale_ratio := 0.42
@export_range(0.0, 20.0, 0.5, "suffix:px") var breath_px := 5.0
@export_range(0.0, 3.0, 0.05, "suffix:°") var chest_tilt_deg := 0.6
@export_range(0.0, 20.0, 0.5, "suffix:px") var hip_bob_px := 6.0
@export_range(0.0, 2.0, 0.05, "suffix:°") var sword_sway_deg := 0.3
@export_range(0.0, 10.0, 0.1, "suffix:°") var hair_sway_deg := 2.5
@export_range(0.0, 0.6, 0.01, "suffix:s") var hair_lag := 0.18

@export_group("Guard Impact")
@export_range(0.1, 0.6, 0.01, "suffix:s") var impact_length := 0.26
@export_range(0.1, 3.0, 0.05) var impact_speed := 1.0
## Thời điểm lực đạt đỉnh (nhận lực nhanh, hồi phục chậm phần còn lại).
@export_range(0.01, 0.15, 0.005, "suffix:s") var impact_peak_time := 0.045
## Giật lùi theo % chiều cao hiển thị nhân vật (0.03 – 0.05).
@export_range(0.0, 0.1, 0.005) var recoil_height_ratio := 0.04
## Phần giật lùi làm TRƯỢT cả người (kể cả bàn chân). 0 = bàn chân bám đất, chỉ hông + thân
## trên bị đẩy lùi (dịch chuyển thật do knockback lo). 1 = như bản cũ (cả người trượt rồi trượt về).
@export_range(0.0, 1.0, 0.05) var recoil_slide_ratio := 0.0
## Phần giật lùi còn lại dồn vào hông / gối (bàn chân đứng yên).
@export_range(0.0, 1.0, 0.05) var recoil_hip_share := 0.55
@export_range(0.0, 1.0, 0.05) var recoil_knee_share := 0.3
@export_range(0.0, 12.0, 0.1, "suffix:°") var lean_back_deg := 4.0
@export_range(0.0, 30.0, 0.5, "suffix:px") var knee_bend_px := 10.0
@export_range(0.0, 8.0, 0.1, "suffix:°") var sword_shake_deg := 2.2
@export_range(0.0, 20.0, 0.5, "suffix:px") var sword_push_px := 6.0
@export_range(0.0, 20.0, 0.5, "suffix:°") var hair_kick_deg := 7.0
@export_range(0.0, 0.15, 0.005, "suffix:s") var impact_hair_lag := 0.03
## Easing pha nhận lực (<1 = bật nhanh rồi chậm lại).
@export_range(0.05, 1.0, 0.01) var impact_attack_ease := 0.35
## Easing pha hồi phục (âm = ease in-out).
@export_range(-4.0, -0.5, 0.1) var impact_recover_ease := -2.0
## Blend từ guard_impact về guard_idle.
@export_range(0.0, 0.4, 0.01, "suffix:s") var return_blend := 0.08

@export_group("Hit Feel")
@export_range(0, 120, 1, "suffix:ms") var hitstop_ms := 40
## true = dừng cả game (Engine.time_scale); false = chỉ dừng Sam.
@export var hitstop_global := true
@export_range(0.0, 1.0, 0.05) var camera_trauma := 0.35
## Trần độ rung khi đỡ liên tục – để không gây khó chịu.
@export_range(0.0, 1.0, 0.05) var camera_trauma_max := 0.55
@export var knockback_enabled := true
@export_range(0.0, 800.0, 5.0, "suffix:px/s") var knockback_impulse := 140.0

@export_group("VFX")
@export_range(0.02, 0.4, 0.01, "suffix:s") var flash_duration := 0.12
@export_range(0.0, 3.0, 0.05) var flash_strength := 1.0
@export_range(0, 40, 1) var spark_count := 12
@export_range(100.0, 3000.0, 10.0) var spark_speed := 1900.0
@export_range(0.05, 0.6, 0.01, "suffix:s") var spark_life := 0.2
@export_range(10.0, 300.0, 1.0) var shockwave_radius := 120.0
@export_range(0.05, 0.6, 0.01, "suffix:s") var shockwave_time := 0.2
## Vị trí va chạm mặc định trên lưỡi kiếm (0 = chắn kiếm, 1 = mũi kiếm).
@export_range(0.0, 1.0, 0.01) var default_impact_on_blade := 0.5

@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var vfx: Node2D = $Visual/VFX

var _hitstop_token := 0
var _saved_time_scale := 1.0
var _in_hitstop := false


func _ready() -> void:
	_apply_visual_transform()
	if auto_rebuild_on_ready or not anim.has_animation("guard_idle"):
		build_animations()
	if Engine.is_editor_hint():
		return
	anim.animation_finished.connect(_on_animation_finished)
	play_guard_idle(0.0)


# ---------------------------------------------------------------- API gameplay
func play_guard_idle(blend := 0.1) -> void:
	anim.play("guard_idle", blend, idle_speed)


## Gọi khi đỡ thành công. `hit_global_position` (tuỳ chọn) được chiếu lên lưỡi kiếm.
## Gọi lại liên tục được: mỗi lần gọi khởi động lại guard_impact từ đầu.
func guard_hit(hit_global_position: Variant = null, strength: float = 1.0) -> void:
	var p := get_blade_point(hit_global_position)
	# Khởi động lại phản ứng (re-trigger). Khi có hit stop: nhảy thẳng tới khung đỉnh lực
	# rồi đóng băng -> khung "chạm" đọc rõ.
	anim.play("guard_impact", 0.0, impact_speed)
	anim.seek(impact_peak_time if hitstop_ms > 0 else 0.0, true)
	if vfx and vfx.has_method("burst"):
		vfx.burst(vfx.to_local(p), strength, self)
	_start_hitstop()
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("add_trauma"):
		cam.add_trauma(camera_trauma * strength, camera_trauma_max)
	if knockback_enabled:
		knockback_requested.emit(Vector2(-_facing() * knockback_impulse * strength, 0.0))
	guard_impacted.emit(p, strength)


## Điểm trên lưỡi kiếm (toạ độ global) gần `hit_global_position` nhất.
func get_blade_point(hit_global_position: Variant = null) -> Vector2:
	var a: Vector2 = get_node(P_ARMS + "/BladeBase").global_position
	var b: Vector2 = get_node(P_ARMS + "/BladeTip").global_position
	if hit_global_position == null:
		return a.lerp(b, default_impact_on_blade)
	return Geometry2D.get_closest_point_to_segment(hit_global_position, a, b)


func _facing() -> float:
	return 1.0 if facing_right else -1.0


func _apply_visual_transform() -> void:
	if not is_inside_tree():
		return
	var v := get_node_or_null("Visual") as Node2D
	if v:
		v.scale = Vector2(display_scale * _facing(), display_scale)


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"guard_impact":
		play_guard_idle(return_blend)


# ---------------------------------------------------------------- hit stop
func _start_hitstop() -> void:
	if hitstop_ms <= 0:
		return
	_hitstop_token += 1
	var token := _hitstop_token
	if not _in_hitstop:
		_in_hitstop = true
		if hitstop_global:
			_saved_time_scale = Engine.time_scale
			Engine.time_scale = 0.0
		else:
			anim.speed_scale = 0.0
			vfx.set_process(false)
	# ignore_time_scale = true -> đếm theo thời gian thật
	await get_tree().create_timer(hitstop_ms / 1000.0, true, false, true).timeout
	if token != _hitstop_token:
		return   # có đòn mới chồng lên -> để lần sau kết thúc
	_in_hitstop = false
	if hitstop_global:
		Engine.time_scale = _saved_time_scale
	else:
		anim.speed_scale = 1.0
		vfx.set_process(true)


# ---------------------------------------------------------------- dựng animation
func build_animations() -> void:
	var ap := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap == null:
		return
	var lib := AnimationLibrary.new()
	lib.add_animation(&"RESET", _make_reset())
	lib.add_animation(&"guard_idle", _make_idle())
	lib.add_animation(&"guard_impact", _make_impact())
	if ap.has_animation_library(&""):
		ap.remove_animation_library(&"")
	ap.add_animation_library(&"", lib)
	if Engine.is_editor_hint():
		ap.autoplay = &"guard_idle"


func _rest(path: String) -> Vector2:
	return (get_node(path) as Bone2D).rest.origin


## keys: [[time, value, transition(optional)], ...]
func _track(a: Animation, path: String, keys: Array,
		interp := Animation.INTERPOLATION_LINEAR, discrete := false) -> void:
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath(path))
	a.track_set_interpolation_type(t, interp)
	a.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE if discrete else Animation.UPDATE_CONTINUOUS)
	for k in keys:
		a.track_insert_key(t, k[0], k[1], k[2] if k.size() > 2 else 1.0)


func _make_reset() -> Animation:
	var a := Animation.new()
	a.length = 0.001
	for p in [P_HIPS, P_CHEST, P_ARMS, P_KNEEF, P_KNEEB]:
		_track(a, p + ":position", [[0.0, _rest(p)]])
	for p in [P_CHEST, P_HEAD, P_ARMS, P_AHOGE, P_HAIRB]:
		_track(a, p + ":rotation", [[0.0, 0.0]])
	_track(a, P_RECOIL + ":position", [[0.0, Vector2.ZERO]])
	_track(a, P_HEAD + ":scale", [[0.0, Vector2.ONE * head_scale]])
	_track(a, P_FLASH + ":visible", [[0.0, false]], Animation.INTERPOLATION_NEAREST, true)
	_track(a, P_FLASH + ":modulate", [[0.0, Color(1, 1, 1, 0)]])
	return a


func _make_idle() -> Animation:
	# Mỗi kênh chỉ 2 key, nội suy cubic + loop wrap => dao động mượt, ít key.
	var L := idle_length
	var a := Animation.new()
	a.length = L
	a.loop_mode = Animation.LOOP_LINEAR
	var C := Animation.INTERPOLATION_CUBIC
	var ti := L * idle_inhale_ratio
	var tilt := deg_to_rad(chest_tilt_deg)
	var w := func(t: float) -> float: return fposmod(t, L)
	# Ngực + vai: hít vào nâng lên, hơi ưỡn ra sau.
	_track(a, P_CHEST + ":position", [[0.0, _rest(P_CHEST)], [ti, _rest(P_CHEST) + Vector2(0, -breath_px)]], C)
	_track(a, P_CHEST + ":rotation", [[0.0, 0.0], [ti, -tilt]], C)
	# Đầu bù lại độ ngả của ngực -> mặt luôn giữ hướng nhìn đối thủ.
	_track(a, P_HEAD + ":rotation", [[w.call(0.08 * L), 0.0], [w.call(ti + 0.08 * L), tilt * 0.9]], C)
	# Tay + kiếm: bù độ ngả, chỉ lắc rất nhẹ -> góc kiếm gần như không đổi.
	_track(a, P_ARMS + ":rotation", [[0.0, 0.0], [ti, tilt * 0.85 + deg_to_rad(sword_sway_deg)]], C)
	_track(a, P_ARMS + ":position", [[0.0, _rest(P_ARMS)]])
	# Hông nhún chậm hơn nhịp thở 1 chút; gối bè ra theo để bàn chân không trượt.
	var t_hd: float = w.call(ti + 0.12 * L)
	var t_hu: float = w.call(0.12 * L)
	_track(a, P_HIPS + ":position", [[t_hu, _rest(P_HIPS)], [t_hd, _rest(P_HIPS) + Vector2(-1.0, hip_bob_px)]], C)
	_track(a, P_KNEEF + ":position", [[t_hu, _rest(P_KNEEF)], [t_hd, _rest(P_KNEEF) + Vector2(-hip_bob_px * 0.35, hip_bob_px * 0.5)]], C)
	_track(a, P_KNEEB + ":position", [[t_hu, _rest(P_KNEEB)], [t_hd, _rest(P_KNEEB) + Vector2(hip_bob_px * 0.3, hip_bob_px * 0.5)]], C)
	# Tóc: trễ pha so với thân.
	var hs := deg_to_rad(hair_sway_deg)
	_track(a, P_AHOGE + ":rotation", [[w.call(hair_lag), -hs * 0.5], [w.call(ti + hair_lag + 0.1 * L), hs * 0.5]], C)
	_track(a, P_HAIRB + ":rotation", [[w.call(hair_lag * 1.6), hs * 0.4], [w.call(ti + hair_lag * 1.6 + 0.1 * L), -hs * 0.4]], C)
	# Các kênh của impact giữ ở trạng thái nghỉ (để chuyển qua lại không bị dính giá trị).
	_track(a, P_RECOIL + ":position", [[0.0, Vector2.ZERO]])
	_track(a, P_HEAD + ":scale", [[0.0, Vector2.ONE * head_scale]])
	_track(a, P_FLASH + ":visible", [[0.0, false]], Animation.INTERPOLATION_NEAREST, true)
	return a


func _make_impact() -> Animation:
	var L := impact_length
	var tp := impact_peak_time
	var ea := impact_attack_ease
	var er := impact_recover_ease
	var a := Animation.new()
	a.length = L
	a.loop_mode = Animation.LOOP_NONE
	var recoil := recoil_height_ratio * CHARACTER_HEIGHT_TEX
	var lean := deg_to_rad(lean_back_deg)
	var shake := deg_to_rad(sword_shake_deg)
	var kick := deg_to_rad(hair_kick_deg)
	var kb := knee_bend_px
	# 1) Giật lùi (chỉ hình ảnh). Mặc định bàn chân bám đất: phần trượt cả người = recoil_slide_ratio,
	#    phần còn lại dồn vào hông / gối -> không bị "trượt đi rồi trượt về" (moonwalk) khi hồi phục.
	var slide := recoil * recoil_slide_ratio
	var push := recoil - slide
	_track(a, P_RECOIL + ":position", [[0.0, Vector2.ZERO, ea], [tp, Vector2(-slide, 0), er], [L, Vector2.ZERO]])
	# 2) Hông hạ + lùi, hai gối chùng để hấp thụ lực.
	var tk := minf(tp * 1.4, L * 0.5)
	var hb := push * recoil_hip_share
	var knb := push * recoil_knee_share
	_track(a, P_HIPS + ":position", [[0.0, _rest(P_HIPS), ea], [tk, _rest(P_HIPS) + Vector2(-kb * 0.4 - hb, kb), er], [L, _rest(P_HIPS)]])
	_track(a, P_KNEEF + ":position", [[0.0, _rest(P_KNEEF), ea], [tk, _rest(P_KNEEF) + Vector2(-kb * 0.5 - knb, kb * 0.6), er], [L, _rest(P_KNEEF)]])
	_track(a, P_KNEEB + ":position", [[0.0, _rest(P_KNEEB), ea], [tk, _rest(P_KNEEB) + Vector2(kb * 0.45 - knb, kb * 0.6), er], [L, _rest(P_KNEEB)]])
	# 3) Thân trên ngả về sau; đầu theo sau chậm hơn.
	_track(a, P_CHEST + ":position", [[0.0, _rest(P_CHEST)]])
	_track(a, P_CHEST + ":rotation", [[0.0, 0.0, ea], [tp * 1.2, -lean, er], [L, 0.0]])
	_track(a, P_HEAD + ":rotation", [[0.0, 0.0, 0.6], [tp * 2.0, -lean * 0.35, er], [L, 0.0]])
	# 4) Tay + kiếm: bị đẩy theo hướng lực rồi rung tắt dần (3 nhịp).
	_track(a, P_ARMS + ":rotation", [[0.0, 0.0, ea], [tp * 0.8, shake], [tp * 2.0, -shake * 0.45],
		[tp * 3.2, shake * 0.15, er], [L, 0.0]])
	_track(a, P_ARMS + ":position", [[0.0, _rest(P_ARMS), ea], [tp * 0.8, _rest(P_ARMS) + Vector2(-sword_push_px, sword_push_px * 0.3), er],
		[L * 0.7, _rest(P_ARMS)]])
	# 5) Tóc: quán tính, trễ sau thân rồi vung ngược lại.
	var th := tp + impact_hair_lag
	_track(a, P_AHOGE + ":rotation", [[0.0, 0.0], [th, kick, er], [th + 0.085, -kick * 0.4, er], [L, 0.0]])
	_track(a, P_HAIRB + ":rotation", [[0.0, 0.0], [th + 0.01, kick * 0.8, er], [th + 0.1, -kick * 0.35, er], [L, 0.0]])
	_track(a, P_HEAD + ":scale", [[0.0, Vector2.ONE * head_scale]])
	# 6) Lưỡi kiếm loé sáng (Visibility + Modulate).
	var fd := minf(flash_duration, L)
	_track(a, P_FLASH + ":visible", [[0.0, true], [fd, false]], Animation.INTERPOLATION_NEAREST, true)
	_track(a, P_FLASH + ":modulate", [[0.0, Color(1, 1, 1, flash_strength), 1.6], [fd, Color(1, 1, 1, 0)]])
	return a

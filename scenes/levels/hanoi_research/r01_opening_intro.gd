extends Node

const DialogueBox = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const INTRO_SHOWN := &"s1_intro_shown"
const AWAKENING_DONE := &"r01_awakening_done"
const EYES_SPLASH_PATH := "res://assets/ui/sam_eyes_splash.png"

static var _cached_lid_shader: Shader = null
static var _cached_tunnel_shader: Shader = null

static func get_lid_shader() -> Shader:
	if _cached_lid_shader == null:
		_cached_lid_shader = Shader.new()
		_cached_lid_shader.code = """
shader_type canvas_item;
uniform float open_amount : hint_range(0.0, 1.0) = 0.0;
uniform float overall_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	float cx = (uv.x - 0.5) * 2.0;
	// Subtle eye-socket arch curve so the slit opens like real eyelids
	float arch = (1.0 - clamp(cx * cx * 0.45, 0.0, 0.45));
	float half_gap = open_amount * 0.62 * arch;
	float dy = abs(uv.y - 0.52);
	float blur = mix(0.03, 0.14, open_amount);
	float lid_mask = smoothstep(max(0.0, half_gap - blur), half_gap + blur, dy);
	// Slight dark vignette around the edges even when open
	float edge_vig = smoothstep(0.55, 1.15, length((uv - vec2(0.5, 0.52)) * vec2(1.1, 1.35))) * 0.45;
	float final_black = clamp(max(lid_mask, edge_vig), 0.0, 1.0);
	COLOR = vec4(0.0, 0.01, 0.03, final_black * overall_alpha);
}
"""
	return _cached_lid_shader

static func get_tunnel_shader() -> Shader:
	if _cached_tunnel_shader == null:
		_cached_tunnel_shader = Shader.new()
		_cached_tunnel_shader.code = """
shader_type canvas_item;
uniform vec2 focus_uv = vec2(0.5, 0.5);
uniform float radius : hint_range(0.0, 2.0) = 0.115;
uniform float softness : hint_range(0.01, 1.0) = 0.095;
uniform float darkness : hint_range(0.0, 1.0) = 1.0;
uniform float aspect = 1.7777;

void fragment() {
	vec2 diff = (SCREEN_UV - focus_uv) * vec2(aspect, 1.0);
	float dist = length(diff);
	float pulse = 1.0 + 0.025 * sin(TIME * 2.6);
	float r = radius * pulse;
	float alpha = smoothstep(r, r + softness, dist) * darkness;
	// Subtle cold blue rim right at the edge of tunnel vision
	float rim = smoothstep(r * 0.75, r + softness * 0.35, dist) * (1.0 - smoothstep(r + softness * 0.35, r + softness, dist));
	vec3 col = mix(vec3(0.0, 0.0, 0.0), vec3(0.03, 0.14, 0.28), rim * 0.45);
	COLOR = vec4(col, alpha);
}
"""
	return _cached_tunnel_shader

@export_group("💬 Lời thoại KCC Mở Đầu (R01 Intro)")
@export var speaker: Area2D
@export var chamber: Node2D
## Nếu điền lời thoại vào đây trên Inspector, cảnh mở đầu R01 sẽ dùng lời thoại này; nếu để trống sẽ tự lấy lời thoại từ node KienCunCon.
@export_multiline var override_intro_lines: PackedStringArray = []
## Nhập nhanh nhiều dòng (mỗi dòng Enter là 1 hộp thoại). Nếu để trống sẽ dùng override_intro_lines hoặc lời thoại của KienCunCon.
@export_multiline var override_intro_text: String = ""

@export_group("🌌 Cảnh Mở Đầu Buồng Thức Tỉnh")
@export var awakening_line: String = "Đây là đâu, tôi là ai?"
@export var kcc_trigger_distance: float = 190.0
@export var tunnel_radius: float = 0.42
@export var tunnel_softness: float = 0.38

var _camera: Camera2D
var _player: CharacterBody2D
var _world: Node
var _start_position: Vector2
var _start_zoom: Vector2
var _interpolation_mode: int
var _camera_taken := false

var _tunnel_layer: CanvasLayer
var _tunnel_mat: ShaderMaterial
var _tunnel_focus_world := Vector2.ZERO
var _last_tunnel_uv := Vector2(-999.0, -999.0)
var _last_tunnel_aspect := -1.0
var _tunnel_track_player := false
var _waiting_for_kcc := false
var _kcc_intro_running := false

var _saved_visuals_pos := Vector2.ZERO
var _saved_visuals_rot := 0.0
var _saved_visuals_modulate := Color.WHITE
var _visuals_modified := false


class _BlueOrbOverlay extends Node2D:
	var screen_pos := Vector2(-999.0, -999.0)
	var orb_scale := 1.0
	var orb_alpha := 1.0
	var trail_length := 120.0
	var burst_progress := 0.0
	var _t := 0.0

	func _ready() -> void:
		material = VFX_ART.additive_material()

	func _process(dt: float) -> void:
		if orb_alpha <= 0.005 and burst_progress <= 0.005:
			return
		_t += dt
		queue_redraw()

	func _draw() -> void:
		if orb_alpha <= 0.005 and burst_progress <= 0.005:
			return
		var pulse := 0.92 + 0.08 * sin(_t * 9.0)
		var r := 24.0 * orb_scale * pulse
		var tail_top := screen_pos + Vector2(0.0, -trail_length)

		# Tapered luminous soul-comet tail + painted thrust wake (zero stacked draw_circle balls)
		if trail_length > 4.0 and orb_alpha > 0.01:
			VFX_ART.draw_energy_beam(self, tail_top, screen_pos, r * 1.45, Color(0.14, 0.68, 1.0), 0.72 * orb_alpha)
			VFX_ART.draw_energy_beam(self, screen_pos + Vector2(0.0, -trail_length * 0.62), screen_pos, r * 0.62, Color(0.84, 0.98, 1.0), 0.92 * orb_alpha)
			VFX_ART.draw_approved_cell(self, screen_pos + Vector2(0.0, 10.0), Vector2.DOWN, trail_length * 1.15, r * 2.3, 5, Color(0.28, 0.86, 1.0), 0.68 * orb_alpha)
			VFX_ART.draw_lightning_arc(self, tail_top, screen_pos, r * 1.15, Color(0.55, 0.94, 1.0), 0.45 * orb_alpha, int(_t * 24.0), true)

		# Soft radiant soul orb core + Nine Sols star-flare + anamorphic sheen
		if orb_alpha > 0.01:
			VFX_ART.draw_soft_light(self, screen_pos, Vector2(r * 7.8, r * 7.8), Color(0.12, 0.64, 1.0), 0.56 * orb_alpha)
			VFX_ART.draw_optical_flare(self, screen_pos, Vector2(r * 5.2, r * 1.8), 0.0, Color(0.58, 0.95, 1.0), 0.86 * orb_alpha)
			VFX_ART.draw_parry_star(self, screen_pos, r * 3.1, _t * 1.8, Color(0.92, 0.99, 1.0), 0.96 * orb_alpha)

		# Impact awakening wave when the soul orb fuses into Sam
		if burst_progress > 0.005 and burst_progress < 1.0:
			var fade := 1.0 - smoothstep(0.12, 1.0, burst_progress)
			var ring_r := lerpf(20.0, 215.0, 1.0 - pow(1.0 - burst_progress, 2.2))
			VFX_ART.draw_emp_ring(self, screen_pos, ring_r, burst_progress * 2.2, Color(0.32, 0.88, 1.0), fade * 0.92)
			VFX_ART.draw_parry_star(self, screen_pos, lerpf(64.0, 240.0, burst_progress), burst_progress * 0.9, Color(0.88, 0.99, 1.0), fade * 0.95)
			VFX_ART.draw_soft_light(self, screen_pos, Vector2(ring_r * 2.4, ring_r * 2.4), Color(0.24, 0.80, 1.0), fade * 0.45)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _should_skip_intro_and_hide_kcc():
		GameManager.set_meta(INTRO_SHOWN, true)
		GameManager.set_meta(AWAKENING_DONE, true)
		if is_instance_valid(chamber):
			chamber.set("canopy_open", 1.0)
		if is_instance_valid(speaker):
			speaker.visible = false
			speaker.queue_free()
		set_process(false)
		return
	_begin_opening.call_deferred()


func _should_skip_intro_and_hide_kcc() -> bool:
	if GameManager.get_meta(INTRO_SHOWN, false):
		return true
	if GameManager.get_meta("s1_color_unlocked", false) or GameManager.get_meta("r01_has_crowbar", false):
		return true
	if GameManager.has_skill("dash") or GameManager.has_skill("double_jump") or GameManager.has_skill("air_dash"):
		GameManager.set_meta("s1_color_unlocked", true)
		return true
	return false


func _begin_opening() -> void:
	_world = get_tree().get_first_node_in_group("world_controller")
	if _world == null or _world.current_room != get_parent() or not is_instance_valid(speaker):
		set_process(false)
		return
	_player = _world.get("player") as CharacterBody2D
	if not is_instance_valid(_player):
		set_process(false)
		return

	# Entered R01 from R02 or shortcut pipe -> skip awakening & KCC intro
	if _player.global_position.y < 950.0 or _player.global_position.x < -3000.0:
		GameManager.set_meta(INTRO_SHOWN, true)
		GameManager.set_meta(AWAKENING_DONE, true)
		GameManager.set_meta("s1_color_unlocked", true)
		if is_instance_valid(chamber):
			chamber.set("canopy_open", 1.0)
		speaker.visible = false
		speaker.queue_free()
		set_process(false)
		return
	if get_tree().paused or _should_skip_intro_and_hide_kcc():
		if is_instance_valid(chamber):
			chamber.set("canopy_open", 1.0)
		if is_instance_valid(speaker):
			speaker.visible = false
			speaker.queue_free()
		set_process(false)
		return

	if is_instance_valid(chamber) and not GameManager.get_meta(AWAKENING_DONE, false):
		_set_hud_visible(false)
		await _play_chamber_awakening()
	else:
		# Fallback if awakening was already done before meeting KCC
		_set_hud_visible(false)
		_setup_tunnel_vision(tunnel_radius, tunnel_softness, 1.0)
		_tunnel_track_player = true
		if _player.has_method("set_opening_slow_walk_mode"):
			_player.call("set_opening_slow_walk_mode", true)
		_waiting_for_kcc = true


func _play_chamber_awakening() -> void:
	var chamber_pos: Vector2 = chamber.global_position
	var sam_bed_pos := chamber_pos + Vector2(0.0, -56.0)
	var sam_stand_pos := Vector2(chamber_pos.x, 1084.0)

	# 1. Pause world & prepare pitch-black tunnel vision
	_take_camera(_world.camera)
	get_tree().paused = true
	if _player.has_method("set_opening_slow_walk_mode"):
		_player.call("set_opening_slow_walk_mode", true)
	_player.velocity = Vector2.ZERO
	_player.facing = -1.0
	_player.global_position = sam_stand_pos
	if _player.has_node("Visuals"):
		var vis := _player.get_node("Visuals") as Node2D
		_saved_visuals_pos = vis.position
		_saved_visuals_rot = vis.rotation
		_saved_visuals_modulate = vis.modulate
		_visuals_modified = true
		# Pose Sam lying peacefully inside the high-tech chamber bed using dedicated wakeup sprite
		vis.rotation = 0.0
		vis.position = _saved_visuals_pos + Vector2(6.0, -56.0)
		vis.modulate = Color(0.88, 0.96, 1.0, 1.0)
		if vis.has_method("set_chamber_pose"):
			vis.call("set_chamber_pose", 0, 1.0)

	chamber.set("canopy_open", 0.0)
	chamber.set("energy_pulse", 0.0)

	_setup_tunnel_vision(0.11, 0.13, 0.99)
	_tunnel_track_player = false

	# 2. Glowing ocean-blue orb falls from the sky into the chamber
	var orb_start := Vector2(chamber_pos.x, chamber_pos.y - 780.0)
	var orb_end := sam_bed_pos + Vector2(0.0, -8.0)
	_tunnel_focus_world = orb_start

	var closeup_zoom := _start_zoom * 1.18
	var cam_start := _clamp_camera_pos(orb_start + Vector2(0.0, 180.0), closeup_zoom)
	var cam_chamber := _clamp_camera_pos(sam_bed_pos + Vector2(0.0, -35.0), closeup_zoom)
	_camera.global_position = cam_start
	_camera.zoom = closeup_zoom
	_camera.force_update_scroll()

	var orb_layer := CanvasLayer.new()
	orb_layer.name = "OpeningBlueOrbLayer"
	orb_layer.layer = 16
	orb_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var orb := _BlueOrbOverlay.new()
	orb.process_mode = Node.PROCESS_MODE_ALWAYS
	orb_layer.add_child(orb)
	add_child(orb_layer)

	var orb_world_pos := orb_start
	orb.screen_pos = _world_to_screen(orb_world_pos)
	_update_tunnel_shader()

	# Brief dark beat before the orb descends
	await _wait_seconds(0.35)

	var fall_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fall_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fall_tw.tween_method(func(t: float) -> void:
		var sway_x := sin(t * PI * 2.0) * 14.0 * (1.0 - t)
		orb_world_pos = orb_start.lerp(orb_end, t) + Vector2(sway_x, 0.0)
		_camera.global_position = cam_start.lerp(cam_chamber, clampf(t * 1.12, 0.0, 1.0))
		_camera.force_update_scroll()
		orb.screen_pos = _world_to_screen(orb_world_pos)
		orb.trail_length = lerpf(135.0, 50.0, t)
		_tunnel_focus_world = orb_world_pos
		_update_tunnel_shader()
	, 0.0, 1.0, 2.15)
	await fall_tw.finished

	# Orb touches Sam inside the chamber -> blue energy pulse + absorb
	if GameManager.has_method("play_sfx"):
		GameManager.call("play_sfx", "terminal_activate", 0.05)
	var impact_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	impact_tw.set_parallel(true)
	impact_tw.tween_method(func(t: float) -> void:
		orb.screen_pos = _world_to_screen(orb_end)
		orb.burst_progress = t
		orb.orb_alpha = maxf(0.0, 1.0 - t * 2.0)
		orb.orb_scale = lerpf(1.0, 1.8, t)
		if is_instance_valid(chamber):
			chamber.set("energy_pulse", 1.0 - t)
		if is_instance_valid(_tunnel_mat):
			_tunnel_mat.set_shader_parameter("radius", lerpf(0.11, 0.20, sin(t * PI)))
		_tunnel_focus_world = orb_end
		_update_tunnel_shader()
	, 0.0, 1.0, 0.85)
	await impact_tw.finished
	if is_instance_valid(orb_layer):
		orb_layer.queue_free()

	# 3. Splash art of Sam's eyes gradually opening
	await _play_eyes_opening_splash()

	# 4. Chamber canopy opens & Sam wakes up smoothly through 4-frame sequence (lying -> elbow -> sitting -> hunched stand)
	var stand_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	stand_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var vis_node := _player.get_node_or_null("Visuals") as Node2D
	var bed_offset := _saved_visuals_pos + Vector2(6.0, -56.0)
	stand_tw.tween_method(func(t: float) -> void:
		if is_instance_valid(chamber):
			chamber.set("canopy_open", clampf(t * 1.35, 0.0, 1.0))
		if is_instance_valid(vis_node):
			var frame_idx := 0
			if t >= 0.78:
				frame_idx = 3
			elif t >= 0.48:
				frame_idx = 2
			elif t >= 0.18:
				frame_idx = 1
			var step_facing := -1.0 if frame_idx == 3 else 1.0
			if vis_node.has_method("set_chamber_pose"):
				vis_node.call("set_chamber_pose", frame_idx, step_facing)
			var drop_t := clampf((t - 0.55) / 0.45, 0.0, 1.0)
			var smooth_drop := drop_t * drop_t * (3.0 - 2.0 * drop_t)
			vis_node.rotation = _saved_visuals_rot
			vis_node.position = bed_offset.lerp(_saved_visuals_pos, smooth_drop)
			vis_node.modulate = Color(0.84, 0.93, 1.0, 1.0).lerp(_saved_visuals_modulate, clampf(t * 1.25, 0.0, 1.0))
		_tunnel_focus_world = _player.global_position + Vector2(0.0, -10.0)
		_update_tunnel_shader()
	, 0.0, 1.0, 1.55)
	await stand_tw.finished
	if is_instance_valid(vis_node) and vis_node.has_method("set_chamber_pose"):
		vis_node.call("set_chamber_pose", -1, -1.0)
	_visuals_modified = false

	# Smoothly settle camera onto Sam before showing the awakening text box
	var target_cam := _clamp_camera_pos(_player.global_position, _start_zoom)
	await _pan_to(target_cam, _start_zoom, 0.65)
	_tunnel_focus_world = _player.global_position + Vector2(0.0, -10.0)
	_set_tunnel_params(tunnel_radius, tunnel_softness, 1.0)
	_update_tunnel_shader()

	# 5. Textbox: "Đây là đâu, tôi là ai?"
	var sam_box := DialogueBox.new()
	add_child(sam_box)
	var sam_style := {
		"show_portrait": false,
		"center_text": true,
		"typing_speed": 26.0,
		"close_button_text": "TIẾP TỤC",
	}
	sam_box.open_dialogue("Sam", PackedStringArray([awakening_line]), null, _player, true, sam_style)
	sam_box.previous_pause = false
	await sam_box.closed

	GameManager.set_meta(AWAKENING_DONE, true)

	# 6. Enter slow-limp pitch-black tunnel vision exploration toward Kien Cun Con (4000 px left)
	_restore_camera()
	get_tree().paused = false
	if _player.has_method("set_opening_slow_walk_mode"):
		_player.call("set_opening_slow_walk_mode", true)
	GameManager.isolate_menu_input(_player)
	_tunnel_track_player = true
	_waiting_for_kcc = true


func _play_eyes_opening_splash() -> void:
	var splash_layer := CanvasLayer.new()
	splash_layer.name = "SamEyesSplashLayer"
	splash_layer.layer = 24
	splash_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(splash_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 1.0)
	splash_layer.add_child(bg)

	var tex := _load_eyes_splash_texture()
	var tex_rect := TextureRect.new()
	tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex_rect.texture = tex
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex_rect.pivot_offset = Vector2(640.0, 360.0)
	tex_rect.scale = Vector2(1.06, 1.06)
	splash_layer.add_child(tex_rect)

	# Eyelid-opening mask shader over the eyes splash art
	var lid_rect := ColorRect.new()
	lid_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	lid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lid_mat := ShaderMaterial.new()
	lid_mat.shader = get_lid_shader()
	lid_mat.set_shader_parameter("open_amount", 0.0)
	lid_mat.set_shader_parameter("overall_alpha", 1.0)
	lid_rect.material = lid_mat
	splash_layer.add_child(lid_rect)

	# Fade black curtain in cleanly
	bg.modulate.a = 0.0
	tex_rect.modulate.a = 0.0
	lid_rect.modulate.a = 0.0
	var in_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	in_tw.set_parallel(true)
	in_tw.tween_property(bg, "modulate:a", 1.0, 0.35)
	in_tw.tween_property(tex_rect, "modulate:a", 1.0, 0.35)
	in_tw.tween_property(lid_rect, "modulate:a", 1.0, 0.35)
	await in_tw.finished

	# Groggy first slit -> blink shut -> gradually open wide
	var open_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	open_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	open_tw.tween_method(func(v: float) -> void:
		lid_mat.set_shader_parameter("open_amount", v)
	, 0.0, 0.26, 0.75)
	open_tw.tween_method(func(v: float) -> void:
		lid_mat.set_shader_parameter("open_amount", v)
	, 0.26, 0.06, 0.30)
	open_tw.tween_method(func(v: float) -> void:
		lid_mat.set_shader_parameter("open_amount", v)
		tex_rect.scale = Vector2.ONE * lerpf(1.06, 1.0, v)
	, 0.06, 1.0, 1.45)
	await open_tw.finished

	# Hold briefly so the player sees Sam's eyes clearly
	await _wait_seconds(0.85)

	# Fade out back to the chamber
	var out_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	out_tw.set_parallel(true)
	out_tw.tween_property(bg, "modulate:a", 0.0, 0.70)
	out_tw.tween_property(tex_rect, "modulate:a", 0.0, 0.70)
	out_tw.tween_property(lid_rect, "modulate:a", 0.0, 0.70)
	await out_tw.finished

	if is_instance_valid(splash_layer):
		splash_layer.queue_free()


func _load_eyes_splash_texture() -> Texture2D:
	if ResourceLoader.exists(EYES_SPLASH_PATH):
		var loaded := load(EYES_SPLASH_PATH) as Texture2D
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(EYES_SPLASH_PATH)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _process(_dt: float) -> void:
	if _tunnel_track_player and is_instance_valid(_player):
		_tunnel_focus_world = _player.global_position + Vector2(0.0, -10.0)
		_update_tunnel_shader()
	if _waiting_for_kcc and not _kcc_intro_running and not get_tree().paused:
		if is_instance_valid(_player) and is_instance_valid(speaker):
			if _player.global_position.x <= speaker.global_position.x + kcc_trigger_distance:
				_waiting_for_kcc = false
				_kcc_intro_running = true
				_play_kcc_encounter.call_deferred()


func _play_kcc_encounter() -> void:
	if not is_instance_valid(_world) or not is_instance_valid(speaker) or not is_instance_valid(_player):
		return
	GameManager.set_meta(INTRO_SHOWN, true)
	if _player.has_method("set_opening_slow_walk_mode"):
		_player.call("set_opening_slow_walk_mode", false)
	var vis := _player.get_node_or_null("Visuals")
	if is_instance_valid(vis):
		if vis.has_method("set_chamber_pose"):
			vis.call("set_chamber_pose", -1, _player.facing)
		if vis.has_method("set_pose"):
			vis.call("set_pose", _player.facing, false)
	_player.velocity.x = 0.0

	_take_camera(_world.camera)
	get_tree().paused = true

	# Dissolve tunnel vision to reveal Kien Cun Con & the monochrome R01 world
	if is_instance_valid(_tunnel_mat):
		var lift_tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		lift_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		lift_tw.tween_method(func(t: float) -> void:
			if is_instance_valid(_tunnel_mat):
				_tunnel_mat.set_shader_parameter("radius", lerpf(tunnel_radius, 1.35, t))
				_tunnel_mat.set_shader_parameter("darkness", lerpf(1.0, 0.0, t))
		, 0.0, 1.0, 0.95)
		await lift_tw.finished
	_clear_tunnel_vision()

	var closeup_zoom := _start_zoom * 1.8
	var focus := _clamp_camera_pos(speaker.global_position - Vector2(0, 34), closeup_zoom)
	await _pan_to(focus, closeup_zoom, 0.9)

	var box := DialogueBox.new()
	add_child(box)
	var lines_to_show := _resolve_intro_lines()
	var style_cfg: Dictionary = speaker.call("get_textbox_style_config") if speaker.has_method("get_textbox_style_config") else {}
	var center_txt: bool = bool(speaker.get("textbox_center_text")) if "textbox_center_text" in speaker else false
	box.open_dialogue(speaker.npc_name, lines_to_show, speaker.dialogue_portrait, _player, center_txt, style_cfg)
	await box.closed
	GameManager.set_meta("hud_unlocked", true)
	_set_hud_visible(true)
	await _pan_to(_start_position, _start_zoom, 0.65)
	_restore_camera()
	GameManager.isolate_menu_input(_player)
	_kcc_intro_running = false
	set_process(false)


func _set_hud_visible(show_hud: bool) -> void:
	var hud := get_tree().get_first_node_in_group("hud_text_overlay")
	if is_instance_valid(hud) and hud.has_method("set_gameplay_hud_visible"):
		hud.call("set_gameplay_hud_visible", show_hud)


func _setup_tunnel_vision(rad: float, soft: float, dark: float) -> void:
	_clear_tunnel_vision()
	_tunnel_layer = CanvasLayer.new()
	_tunnel_layer.name = "OpeningTunnelVisionLayer"
	_tunnel_layer.layer = 18
	_tunnel_layer.process_mode = Node.PROCESS_MODE_ALWAYS

	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tunnel_mat = ShaderMaterial.new()
	_tunnel_mat.shader = get_tunnel_shader()
	_set_tunnel_params(rad, soft, dark)
	rect.material = _tunnel_mat
	_tunnel_layer.add_child(rect)
	add_child(_tunnel_layer)


func _set_tunnel_params(rad: float, soft: float, dark: float) -> void:
	if not is_instance_valid(_tunnel_mat):
		return
	_tunnel_mat.set_shader_parameter("radius", rad)
	_tunnel_mat.set_shader_parameter("softness", soft)
	_tunnel_mat.set_shader_parameter("darkness", dark)


func _update_tunnel_shader() -> void:
	if not is_instance_valid(_tunnel_mat) or not is_inside_tree():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	var sp := _world_to_screen(_tunnel_focus_world)
	var uv := Vector2(sp.x / vp_size.x, sp.y / vp_size.y)
	var aspect := vp_size.x / vp_size.y
	if not uv.is_equal_approx(_last_tunnel_uv):
		_last_tunnel_uv = uv
		_tunnel_mat.set_shader_parameter("focus_uv", uv)
	if not is_equal_approx(aspect, _last_tunnel_aspect):
		_last_tunnel_aspect = aspect
		_tunnel_mat.set_shader_parameter("aspect", aspect)


func _clear_tunnel_vision() -> void:
	_tunnel_track_player = false
	if is_instance_valid(_tunnel_layer):
		_tunnel_layer.queue_free()
	_tunnel_layer = null
	_tunnel_mat = null


func _world_to_screen(world_pos: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(640.0, 360.0)
	return vp.get_canvas_transform() * world_pos


func _clamp_camera_pos(pos: Vector2, zoom_val: Vector2) -> Vector2:
	if not is_instance_valid(_camera) or not is_instance_valid(_world) or not is_instance_valid(_world.current_room):
		return pos
	var half_view := _camera.get_viewport_rect().size / zoom_val * 0.5
	var room_bounds: Rect2 = _world.current_room.camera_bounds
	return pos.clamp(room_bounds.position + half_view, room_bounds.end - half_view)


func _take_camera(cam: Camera2D) -> void:
	if not is_instance_valid(cam):
		return
	_camera = cam
	_start_position = _camera.global_position
	_start_zoom = _camera.zoom
	_interpolation_mode = _camera.physics_interpolation_mode
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera_taken = true


func _resolve_intro_lines() -> PackedStringArray:
	var result := PackedStringArray()
	if not override_intro_text.strip_edges().is_empty():
		for raw_line in override_intro_text.split("\n"):
			var trimmed := raw_line.strip_edges()
			if not trimmed.is_empty():
				result.append(trimmed)
		if not result.is_empty():
			return result
	for line in override_intro_lines:
		if not line.strip_edges().is_empty():
			result.append(line)
	if not result.is_empty():
		return result
	if is_instance_valid(speaker) and speaker.has_method("get_configured_dialogue_lines"):
		return speaker.call("get_configured_dialogue_lines")
	if is_instance_valid(speaker) and "dialogue_lines" in speaker:
		return speaker.dialogue_lines
	return result


func _pan_to(position: Vector2, zoom: Vector2, duration: float) -> void:
	if not is_instance_valid(_camera):
		return
	var from_position := _camera.global_position
	var from_zoom := _camera.zoom
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(weight: float) -> void:
		if not is_instance_valid(_camera):
			return
		_camera.global_position = from_position.lerp(position, weight)
		_camera.zoom = from_zoom.lerp(zoom, weight)
		_camera.force_update_scroll()
	, 0.0, 1.0, duration)
	await tween.finished


func _wait_seconds(sec: float) -> void:
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(sec)
	await tw.finished


func _restore_camera() -> void:
	if _camera_taken and is_instance_valid(_camera):
		_camera.global_position = _start_position
		_camera.zoom = _start_zoom
		_camera.physics_interpolation_mode = _interpolation_mode
		_camera.reset_physics_interpolation()
		_camera.force_update_scroll()
		_camera = null
		_camera_taken = false
		get_tree().paused = false


func _exit_tree() -> void:
	_clear_tunnel_vision()
	if is_instance_valid(_player):
		if _player.has_method("set_opening_slow_walk_mode"):
			_player.call("set_opening_slow_walk_mode", false)
		if _visuals_modified and _player.has_node("Visuals"):
			var vis := _player.get_node("Visuals") as Node2D
			vis.position = _saved_visuals_pos
			vis.rotation = _saved_visuals_rot
			vis.modulate = _saved_visuals_modulate
			_visuals_modified = false
	_restore_camera()

@tool
extends "res://scenes/world/room_base.gd"

@export var start_monochrome := false
@export var is_r01_start_room := false
## Bật để dùng bộ Background mới cho R01..R05; tắt trên Inspector (hoặc bấm phím [F9] khi đang chơi) để quay lại bộ Background cũ.
@export var use_new_background_set: bool = true:
	set(value):
		use_new_background_set = value
		if is_inside_tree():
			_apply_background_set_mode()

@export_group("💬 Lời thoại KCC (Chỉnh nhanh trên node gốc phòng)")
## Nếu điền lời thoại vào đây trên Inspector của node gốc phòng (ví dụ Hanoi_R01), nó sẽ tự động cập nhật lời thoại cho KCC trong phòng.
@export_multiline var kcc_dialogue_lines: PackedStringArray = []:
	set(value):
		kcc_dialogue_lines = value
		if is_inside_tree():
			_sync_kcc_dialogue_from_room()

## Nhập nhanh lời thoại KCC nhiều dòng (mỗi dòng Enter là 1 hộp thoại). Nếu để trống sẽ dùng kcc_dialogue_lines hoặc cấu hình trên node KienCunCon.
@export_multiline var kcc_quick_dialogue_text: String = "":
	set(value):
		kcc_quick_dialogue_text = value
		if is_inside_tree():
			_sync_kcc_dialogue_from_room()

var _bw_layer: CanvasLayer
var _bw_rect: ColorRect
var _bw_mat: ShaderMaterial
var _gm_ref: Node
var _player_ref: Node2D
var _antenna_ref: Node2D
var _antenna_looked_up := false
var _last_aura_uv := Vector2(-999.0, -999.0)
var _last_aura_active := -1.0
var _bgm_poll_timer := 0.0
var _last_zone_bgm := ""

const LAB_SHORTCUT_PIPE_SCRIPT = preload("res://scenes/levels/hanoi_research/lab_shortcut_pipe.gd")
const R04_LEFT_BOOT_FLOW_SCRIPT = preload("res://scenes/levels/hanoi_research/r04_left_boot_flow.gd")
const R03_HIDDEN_ZONE_SCRIPT = preload("res://scenes/levels/hanoi_research/r03_hidden_zone.gd")
const SECRET_REVEAL_SCRIPT = preload("res://scenes/levels/hanoi_research/secret_zone_reveal.gd")
const R02_CHECKPOINT_INTRO_SCRIPT = preload("res://scenes/levels/hanoi_research/r02_checkpoint_intro.gd")
const R03_ENTRY_INTRO_SCRIPT = preload("res://scenes/levels/hanoi_research/r03_entry_intro.gd")
const NEW_BG_TEXTURES = preload("res://scenes/levels/hanoi_research/new_bg_textures.gd")

func _get_gm() -> Node:
	if is_instance_valid(_gm_ref):
		return _gm_ref
	if not is_inside_tree() or Engine.is_editor_hint():
		return null
	var tree := get_tree()
	if tree == null or tree.root == null:
		return null
	_gm_ref = tree.root.get_node_or_null("GameManager")
	return _gm_ref

func _ready() -> void:
	super._ready()
	_ensure_r02_scene_adjustments()
	_ensure_r03_scene_adjustments()
	_sync_kcc_dialogue_from_room()
	_spawn_r01_real_cryopod_prop()
	_spawn_lab_shortcut_pipe()
	_spawn_r03_hidden_zone()
	_spawn_secret_zone_reveal()
	_spawn_world_far_backdrop()
	_apply_background_set_mode()
	if Engine.is_editor_hint():
		return
	var gm := _get_gm()
	if gm != null and gm.has_method("update_room_bgm"):
		gm.call("update_room_bgm", room_id, scene_file_path)
	if not (start_monochrome or is_r01_start_room):
		if gm != null:
			gm.set_meta("s1_color_unlocked", true)
			gm.set_meta(&"s1_intro_shown", true)
	elif not _is_color_unlocked(gm):
		_setup_monochrome_overlay()
		_update_s1_aura_shader()
		_verify_monochrome_state.call_deferred()
	else:
		_hide_r01_antenna_if_unlocked()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)

func _is_color_unlocked(gm: Node) -> bool:
	if gm == null:
		return false
	if bool(gm.get_meta("s1_color_unlocked", false)) or bool(gm.get_meta("r01_has_crowbar", false)):
		gm.set_meta("s1_color_unlocked", true)
		return true
	if gm.has_method("has_skill") and (bool(gm.call("has_skill", "dash")) or bool(gm.call("has_skill", "double_jump")) or bool(gm.call("has_skill", "air_dash"))):
		gm.set_meta("s1_color_unlocked", true)
		return true
	if not is_inside_tree():
		return false
	var tree := get_tree()
	if tree == null:
		return false
	var player := tree.get_first_node_in_group("player") as Node2D
	if is_instance_valid(player) and (player.global_position.y < 950.0 or player.global_position.x < -3000.0):
		gm.set_meta("s1_color_unlocked", true)
		return true
	return false

func _verify_monochrome_state() -> void:
	if not is_inside_tree():
		return
	var gm := _get_gm()
	if _is_color_unlocked(gm):
		if is_instance_valid(_bw_layer):
			_bw_layer.queue_free()
			_bw_layer = null
		_hide_r01_antenna_if_unlocked()

func _hide_r01_antenna_if_unlocked() -> void:
	var ant := find_child("AntennaPickup_S1", true, false) as Area2D
	if is_instance_valid(ant):
		ant.hide()
		ant.set_deferred("monitoring", false)

func _ensure_r02_scene_adjustments() -> void:
	if room_id != "Hanoi_R02":
		return
	var hint := get_node_or_null("Khu_R02_HanhLangPhanTich/R02_RangedCombatHint")
	if is_instance_valid(hint):
		hint.visible = false
		if not Engine.is_editor_hint():
			hint.queue_free()
	if not Engine.is_editor_hint() and get_node_or_null("R02_CheckpointIntro") == null:
		var cp_intro := Node.new()
		cp_intro.name = "R02_CheckpointIntro"
		cp_intro.set_script(R02_CHECKPOINT_INTRO_SCRIPT)
		add_child(cp_intro)

func _ensure_r03_scene_adjustments() -> void:
	if room_id != "Hanoi_R03":
		return
	if not Engine.is_editor_hint() and get_node_or_null("R03_EntryIntro") == null:
		var r03_intro := Node.new()
		r03_intro.name = "R03_EntryIntro"
		r03_intro.set_script(R03_ENTRY_INTRO_SCRIPT)
		add_child(r03_intro)

func _sync_kcc_dialogue_from_room() -> void:
	var kcc := get_node_or_null("KienCunCon")
	if kcc == null:
		kcc = find_child("*KienCunCon*", true, false)
	if kcc == null:
		kcc = get_node_or_null("R02_CheckpointIntro")
	if kcc == null:
		kcc = get_node_or_null("R03_EntryIntro")
	if kcc == null:
		return
	if not kcc_quick_dialogue_text.strip_edges().is_empty() and "quick_dialogue_text" in kcc:
		kcc.set("quick_dialogue_text", kcc_quick_dialogue_text)
	if not kcc_dialogue_lines.is_empty() and "dialogue_lines" in kcc:
		kcc.set("dialogue_lines", kcc_dialogue_lines)

func _spawn_world_far_backdrop() -> void:
	# Dọn dẹp node cũ nếu đã tồn tại để editor cập nhật ngay lập tức
	for old_name in ["WorldFarBackdropLayer", "GlobalBackdrop_FarSky", "GlobalBackdrop_MidInstitute", "GlobalBackdrop_NearRays"]:
		var old_node := get_node_or_null(old_name)
		if is_instance_valid(old_node):
			old_node.queue_free()

	# Phòng đơn lập dưới lòng đất như R01 (hoặc phòng hẹp theo chiều dọc) đã có backdrop nội thất liền mạch,
	# không sinh 3 dải bầu trời/tòa nhà lặp lại lơ lửng phía trên bản đồ.
	if is_r01_start_room or room_id == "Hanoi_R01" or camera_bounds.size.y < 2000.0:
		return

	# TỔNG THỂ MAP 1: camera_bounds = Rect2(-1600, -2200, 7400, 3800)
	# Trục X: -1600 .. 5800 (Tâm X = 2100.0, Chiều rộng cần phủ >= 7400)
	# Trục Y: -2200 .. 1600 (Tổng chiều cao = 3800)
	# Dàn trải 3 tầng theo chiều dọc (Top -> Mid -> Bottom) bao trọn toàn bộ bản đồ không một kẽ hở:
	var sx: float = 8.15 # 1024 * 8.15 = 8345.6 (phủ trọn từ x = -2072 đến +6272)

	# TẦNG 1 (TRÊN CÙNG / TOP SKY TIER): Bầu trời xanh, Hành tinh, Mây trắng & Núi thác viễn cảnh (Phủ R05 & R04 trên cao)
	# Y: -2300 .. -530 (Tâm Y = -1420.0)
	var par_far := Parallax2D.new()
	par_far.name = "GlobalBackdrop_FarSky"
	par_far.scroll_scale = Vector2(0.06, 0.04)
	par_far.z_index = -36
	var tex_far := NEW_BG_TEXTURES.get_zone_texture("GLOBAL_FAR")
	if tex_far != null:
		var spr_far := Sprite2D.new()
		spr_far.name = "FarSkySprite"
		spr_far.texture = tex_far
		var sy_far: float = 9.2 # 193 * 9.2 = 1775.6
		spr_far.scale = Vector2(sx, sy_far)
		spr_far.position = Vector2(2100.0, -1420.0)
		spr_far.modulate = Color(0.96, 0.98, 1.0, 0.92)
		par_far.repeat_size = Vector2(tex_far.get_width() * sx, 0.0)
		par_far.repeat_times = 3
		par_far.add_child(spr_far)
		add_child(par_far)

	# TẦNG 2 (TRUNG CẢNH / MID TIER): Cầu cạn công nghiệp, Trụ tháp & Vách Research Institute R-01 (Phủ R03 & R04 giữa)
	# Y: -920 .. +820 (Tâm Y = -50.0, Gối đầu lên Tầng 1 tới 390px!)
	var par_mid := Parallax2D.new()
	par_mid.name = "GlobalBackdrop_MidInstitute"
	par_mid.scroll_scale = Vector2(0.10, 0.06)
	par_mid.z_index = -28
	var tex_mid := NEW_BG_TEXTURES.get_zone_texture("GLOBAL_MID")
	if tex_mid != null:
		var spr_mid := Sprite2D.new()
		spr_mid.name = "MidInstituteSprite"
		spr_mid.texture = tex_mid
		var sy_mid: float = 9.2 # 190 * 9.2 = 1748.0
		spr_mid.scale = Vector2(sx, sy_mid)
		spr_mid.position = Vector2(2100.0, -50.0)
		spr_mid.modulate = Color(0.96, 0.98, 1.0, 0.95)
		par_mid.repeat_size = Vector2(tex_mid.get_width() * sx, 0.0)
		par_mid.repeat_times = 3
		par_mid.add_child(spr_mid)
		add_child(par_mid)

	# TẦNG 3 (DƯỚI SÂU / BOTTOM DEEP TIER): Khí quyển sương lam, Tia sáng Volumetric God Rays (Phủ R01, R02 & Khu ẩn bí mật)
	# Y: +230 .. +1930 (Tâm Y = +1080.0, Gối đầu lên Tầng 2 tới 590px!)
	var par_near := Parallax2D.new()
	par_near.name = "GlobalBackdrop_NearRays"
	par_near.scroll_scale = Vector2(0.13, 0.08)
	par_near.z_index = -20
	var tex_near := NEW_BG_TEXTURES.get_zone_texture("GLOBAL_NEAR")
	if tex_near != null:
		var spr_near := Sprite2D.new()
		spr_near.name = "NearRaysSprite"
		spr_near.texture = tex_near
		var sy_near: float = 9.5 # 179 * 9.5 = 1700.5
		spr_near.scale = Vector2(sx, sy_near)
		spr_near.position = Vector2(2100.0, 1080.0)
		spr_near.modulate = Color(0.85, 0.95, 1.0, 0.82)
		par_near.repeat_size = Vector2(tex_near.get_width() * sx, 0.0)
		par_near.repeat_times = 3
		par_near.add_child(spr_near)
		add_child(par_near)

func _spawn_lab_shortcut_pipe() -> void:
	if has_node("R04_To_R01_BioLabPipe"):
		return
	if get_node_or_null("Khu_R01_BuongTrungSinh") == null:
		return
	var pipe_node := Node2D.new()
	pipe_node.name = "R04_To_R01_BioLabPipe"
	pipe_node.set_script(LAB_SHORTCUT_PIPE_SCRIPT)
	add_child(pipe_node)

func _try_boss_intro(boss: Node2D, sam_pos: Vector2) -> void:
	# Cơ chế chung cho MỌI boss: phóng camera + tiếng gào + nhạc BOSS + bảng cảnh báo (chỉ 1 lần / boss)
	if boss.has_meta("_boss_intro_done"):
		return
	if absf(sam_pos.y - boss.global_position.y) > 340.0:
		return
	if "_intro_played" in boss and bool(boss.get("_intro_played")):
		boss.set_meta("_boss_intro_done", true)
		return
	boss.set_meta("_boss_intro_done", true)
	if "_intro_played" in boss:
		boss.set("_intro_played", true)
	if "roar_ring_radius" in boss:
		boss.set("roar_ring_radius", 24.0)
		boss.set("roar_ring_alpha", 0.95)
	var title: String = boss.name
	if boss.has_method("get_boss_title"):
		title = str(boss.call("get_boss_title"))
	var cam := get_tree().get_first_node_in_group("camera_rig")
	if cam != null and cam.has_method("play_boss_intro_pan"):
		cam.call("play_boss_intro_pan", boss.global_position, title, "KẺ THÙ NGUY HIỂM ĐANG CHẶN ĐƯỜNG!")

func _spawn_secret_zone_reveal() -> void:
	if Engine.is_editor_hint():
		return
	var sec := get_node_or_null("Khu_An_PhongKyUcVo")
	if sec == null or sec.has_node("R02_SecretReveal"):
		return
	var rv := Node2D.new()
	rv.name = "R02_SecretReveal"
	rv.set_script(SECRET_REVEAL_SCRIPT)
	sec.add_child(rv)

func _spawn_r03_hidden_zone() -> void:
	var r03 := get_node_or_null("Khu_R03_TrungTamDuLieu")
	if r03 == null or r03.has_node("R03_HiddenZone"):
		return
	var hz := Node2D.new()
	hz.name = "R03_HiddenZone"
	hz.set_script(R03_HIDDEN_ZONE_SCRIPT)
	r03.add_child(hz)

func _spawn_r04_left_boot_flow() -> void:
	var r04 := get_node_or_null("Khu_R04_KhuThuNghiem")
	if r04 == null or r04.has_node("R04_LeftBootFlow"):
		return
	var boot_flow := Node2D.new()
	boot_flow.name = "R04_LeftBootFlow"
	boot_flow.set_script(R04_LEFT_BOOT_FLOW_SCRIPT)
	r04.add_child(boot_flow)

func _apply_background_set_mode() -> void:
	var backdrop_paths: Array[String] = [
		"Khu_R01_BuongTrungSinh/R01_CustomBackdrop",
		"Khu_R02_HanhLangPhanTich/R02_CustomBackdrop",
		"Khu_An_PhongKyUcVo/Secret_CustomBackdrop",
		"Khu_R03_TrungTamDuLieu/R03_CustomBackdrop",
		"Khu_R04_KhuThuNghiem/R04_CustomBackdrop",
		"Khu_R05_SanhThoat/R05_CustomBackdrop"
	]
	for bpath in backdrop_paths:
		var bnode := get_node_or_null(bpath)
		if bnode != null and "use_new_concept_bg" in bnode:
			bnode.set("use_new_concept_bg", use_new_background_set)
			if bnode is CanvasItem:
				(bnode as CanvasItem).queue_redraw()
	var legacy_sprites: Array[String] = [
		"Khu_R01_BuongTrungSinh/R01_CryoPodsWall",
		"Khu_R01_BuongTrungSinh/RealCryoPodSprite",
		"Khu_R05_SanhThoat/R05_SkylineFar"
	]
	for spath in legacy_sprites:
		var snode := get_node_or_null(spath) as CanvasItem
		if snode != null:
			snode.visible = not use_new_background_set

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		use_new_background_set = not use_new_background_set
		var gm := _get_gm()
		if gm != null:
			if gm.has_method("play_sfx"):
				gm.call("play_sfx", "terminal_activate", 0.04)
			if gm.has_signal("notice"):
				if use_new_background_set:
					gm.emit_signal("notice", "🖼️ ĐANG DÙNG: BỘ BACKGROUND MỚI (R01–R05) · Bấm [F9] để chuyển về Bộ Cũ")
				else:
					gm.emit_signal("notice", "🖼️ ĐANG DÙNG: BỘ BACKGROUND CŨ (R01–R05) · Bấm [F9] để chuyển sang Bộ Mới")

func _spawn_r01_real_cryopod_prop() -> void:
	var r01 := get_node_or_null("Khu_R01_BuongTrungSinh")
	if r01 == null or r01.has_node("RealCryoPodSprite"):
		return
	if ResourceLoader.exists("res://assets/ảnh mẫu/trang tri.png"):
		var spr := Sprite2D.new()
		spr.name = "RealCryoPodSprite"
		spr.texture = load("res://assets/ảnh mẫu/trang tri.png") as Texture2D
		spr.position = Vector2(3760.0, 998.0)
		spr.scale = Vector2(0.42, 0.42)
		spr.z_index = -3
		r01.add_child(spr)

func _update_s1_aura_shader() -> void:
	if not is_inside_tree() or not is_instance_valid(_bw_mat) or not is_instance_valid(_bw_layer):
		return
	var vp := get_viewport()
	if vp == null:
		return
	if not _antenna_looked_up:
		_antenna_looked_up = true
		_antenna_ref = find_child("AntennaPickup_S1", true, false) as Node2D
	if is_instance_valid(_antenna_ref) and _antenna_ref.is_visible_in_tree():
		var vp_rect := vp.get_visible_rect()
		var vp_size := vp_rect.size if vp_rect.size.x > 0.0 else Vector2(1280.0, 720.0)
		var screen_pos: Vector2 = vp.get_canvas_transform() * _antenna_ref.global_position
		var uv := Vector2(screen_pos.x / vp_size.x, screen_pos.y / vp_size.y)
		if not uv.is_equal_approx(_last_aura_uv):
			_last_aura_uv = uv
			_bw_mat.set_shader_parameter("s1_aura_uv", uv)
		if _last_aura_active != 1.0:
			_last_aura_active = 1.0
			_bw_mat.set_shader_parameter("s1_aura_active", 1.0)
	else:
		if _last_aura_active != 0.0:
			_last_aura_active = 0.0
			_bw_mat.set_shader_parameter("s1_aura_active", 0.0)

func _process(dt: float) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _bw_mat != null:
		_update_s1_aura_shader()
	var tree := get_tree()
	if tree == null or tree.paused:
		return

	_bgm_poll_timer -= dt
	if _bgm_poll_timer > 0.0:
		return
	_bgm_poll_timer = 0.12
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_player_ref):
		return
	var gm := _get_gm()
	if gm == null or not gm.has_method("set_zone_bgm"):
		return
	var p: Vector2 = _player_ref.global_position
	# Check if Sam is actively fighting any Boss in the map
	for b in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(b) and b is Node2D and (b as CanvasItem).visible:
			var bhp: int = int(b.get("health")) if "health" in b else 0
			if bhp > 0 and p.distance_squared_to((b as Node2D).global_position) <= 680.0 * 680.0:
				_try_boss_intro(b as Node2D, p)
				if _last_zone_bgm != "BOSS":
					_last_zone_bgm = "BOSS"
					gm.call("set_zone_bgm", "BOSS")
				return
	var zone_id: String = "R01"
	if p.y < -820.0:
		if p.x < 2800.0:
			zone_id = "R05"
		else:
			zone_id = "R04"
	elif p.y < 320.0:
		zone_id = "R03"
	elif p.x < 900.0:
		zone_id = "SECRET"
	elif p.x < 3500.0:
		zone_id = "R02"
	else:
		zone_id = "R01"
	if zone_id != _last_zone_bgm:
		_last_zone_bgm = zone_id
		gm.call("set_zone_bgm", zone_id)

func _setup_monochrome_overlay() -> void:
	_bw_layer = CanvasLayer.new()
	_bw_layer.layer = 15
	_bw_layer.name = "MonochromeLayer"
	_bw_rect = ColorRect.new()
	_bw_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bw_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float wave_progress : hint_range(0.0, 2.0) = 0.0;
uniform vec2 wave_center = vec2(0.5, 0.5);
uniform vec2 s1_aura_uv = vec2(-2.0, -2.0);
uniform float s1_aura_active : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 col = texture(screen_tex, SCREEN_UV);
	float gray = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	vec3 bw = vec3(gray * 0.92, gray * 0.95, gray * 1.02);

	// Vùng Aura quanh chiếc Galaxy S1 màu vàng: vật duy nhất rực sáng sắc màu giữa thế giới trắng đen!
	vec2 aspect = vec2(1280.0 / 720.0, 1.0);
	float aura_dist = length((SCREEN_UV - s1_aura_uv) * aspect);
	float pulse = 1.0 + 0.08 * sin(TIME * 4.2);
	float aura_radius = 0.135 * pulse;
	float aura_color_mask = (1.0 - smoothstep(aura_radius * 0.45, aura_radius, aura_dist)) * s1_aura_active;
	float aura_ring = smoothstep(aura_radius * 0.72, aura_radius * 0.90, aura_dist) * (1.0 - smoothstep(aura_radius * 0.90, aura_radius * 1.08, aura_dist)) * s1_aura_active;
	vec3 base_world = mix(bw, col.rgb, aura_color_mask) + vec3(1.0, 0.85, 0.22) * aura_ring * 0.45;

	if (wave_progress <= 0.001) {
		COLOR = vec4(base_world, 1.0);
	} else {
		vec2 radial = (SCREEN_UV - wave_center) * vec2(1.0, SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y);
		float dist = length(radial);
		float front = dist - wave_progress;
		float mask = smoothstep(-0.052, 0.01, front);
		float sweep_angle = atan(radial.y, radial.x + 0.00001);
		float shimmer = 0.55 + 0.27 * sin(sweep_angle * 5.0 + wave_progress * 14.0)
			+ 0.18 * sin(sweep_angle * 11.0 - wave_progress * 8.0);
		float core = exp(-pow(abs(front) / 0.004, 2.0)) * (0.23 + 0.36 * shimmer);
		float soft = exp(-pow(abs(front + 0.010) / 0.023, 2.0)) * 0.15;
		vec3 refraction = vec3(1.0, 0.84, 0.52) * core + vec3(0.46, 0.68, 0.85) * soft;
		vec3 final_rgb = mix(col.rgb, base_world, mask) + refraction;
		COLOR = vec4(final_rgb, 1.0);
	}
}
"""
	_bw_mat = ShaderMaterial.new()
	_bw_mat.shader = sh
	_bw_mat.set_shader_parameter("wave_progress", 0.0)
	_bw_rect.material = _bw_mat
	_bw_layer.add_child(_bw_rect)
	add_child(_bw_layer)

func unlock_world_color(world_pos: Vector2) -> void:
	var gm := _get_gm()
	if gm != null:
		gm.set_meta("s1_color_unlocked", true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "pickup_item", 0.04)
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "📱 ĐÃ NHẶT GALAXY S1 → KÍCH HOẠT SẮC MÀU THẾ GIỚI (SUPER AMOLED)!")
	if is_instance_valid(_bw_mat) and is_instance_valid(_bw_layer):
		var vp_rect := get_viewport().get_visible_rect()
		var vp_size := vp_rect.size if vp_rect.size.x > 0.0 else Vector2(1280.0, 720.0)
		var screen_pos: Vector2 = get_viewport().get_canvas_transform() * world_pos
		var wave_center := (screen_pos / vp_size).clamp(Vector2.ZERO, Vector2.ONE)
		_bw_mat.set_shader_parameter("wave_center", wave_center)
		var fixtures := get_node_or_null("CyberpunkDetails")
		var tw := create_tween()
		tw.tween_method(func(v: float):
			if is_instance_valid(_bw_mat):
				_bw_mat.set_shader_parameter("wave_progress", v)
			if is_instance_valid(fixtures):
				fixtures.set_opening_wave(wave_center, v),
			0.0, 1.6, 1.25
		)
		tw.tween_callback(func():
			if is_instance_valid(_bw_layer):
				_bw_layer.queue_free()
		)

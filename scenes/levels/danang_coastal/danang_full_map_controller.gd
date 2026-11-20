@tool
extends "res://scenes/levels/hollow_opening/opening_room.gd"
class_name DanangFullMapController

@export var start_at_zone: String = "R06" # "R06", "R07", "R08", "R09", "R10", "Secret"
## Bật để camera tự khóa gọn vào đúng khung hình của từng phòng R hiện tại (có thể nhấn [F7] để bật/tắt nhanh khi chơi).
@export var per_room_camera_lock: bool = true

const ZONE_DEFS := {
	"R06": {
		"tag": "ROOM 6",
		"title": "ROOM 6 — VEN BIỂN & TÀU ĐẮM (S3 · P1)",
		"subtitle": "Neo đồng hành · 3 đợt quái trên boong tàu đắm · Gặp Cướp Biển & Rương bí mật",
		"color": Color(0.35, 0.9, 1.0),
		"bounds": Rect2(0, -48, 1536, 684),
	},
	"R07": {
		"tag": "ROOM 7",
		"title": "ROOM 7 — TRÊN TÀU: MỞ RƯƠNG BÍ MẬT (S3 · P2)",
		"subtitle": "Nhận Mảnh S3 + Gươm S-Beam (thay gậy) · Combo 3 đòn phá khiên & lưới thép",
		"color": Color(0.28, 0.98, 0.88),
		"bounds": Rect2(1536, -10, 960, 684),
	},
	"R08": {
		"tag": "ROOM 8",
		"title": "ROOM 8 — ĐƯỜNG ĐÁ & TRẠM ĐÊ IP67 (S4)",
		"subtitle": "Giáp Ngực · Phục kích 3 đợt & Hải Đăng · Vũng nước IP67 · Trạm Đê KCD (50$)",
		"color": Color(1.0, 0.58, 0.28),
		"bounds": Rect2(2496, -10, 1728, 682),
	},
	"R09": {
		"tag": "ROOM 9",
		"title": "ROOM 9 — BÃI TRƯỚC TRẠM ĐÊ (BOSS IPHONE 6)",
		"subtitle": "Boss Chính 1/6 iPhone 6 · Giữ Công Tắc Đôi để Neo bắn phá lõi · Mảnh S4",
		"color": Color(1.0, 0.35, 0.42),
		"bounds": Rect2(4224, -100, 1728, 700),
	},
	"R10": {
		"tag": "ROOM 10",
		"title": "ROOM 10 — CẦU RỒNG: RỒNG LỬA & LEO TRỤ (S5)",
		"subtitle": "Trạm Sửa Chữa -> Tay 1 (Bám Tường) · Đầu Rồng phun lửa · 4 Trụ Cầu -> EXIT Map 3",
		"color": Color(1.0, 0.82, 0.22),
		"bounds": Rect2(5952, 16, 2308, 828),
	},
	"Secret": {
		"tag": "KHU ẨN",
		"title": "KHU ẨN — KHOANG BẢO TRÌ DƯỚI GẦM CẦU",
		"subtitle": "Đèn chớp 4s · Cần trục 8s · Tinh Thể Ký Ức · Lõi Ultimate (+1 Ô) · Neo chờ trên cầu",
		"color": Color(0.82, 0.52, 1.0),
		"bounds": Rect2(6660, 930, 1250, 680),
	},
}

var current_zone_id := ""
var _banner_layer: CanvasLayer = null
var _banner_panel: PanelContainer = null
var _banner_tag_label: Label = null
var _banner_title_label: Label = null
var _banner_sub_label: Label = null
var _banner_tween: Tween = null

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint() or get_parent() == get_tree().root:
		return

	add_to_group("danang_rooms")
	_build_zone_banner_ui()
	_setup_full_camera()
	call_deferred("_setup_player_start")

	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("🌊 BẢN ĐỒ TỔNG THỂ ZONE 02: BÃI BIỂN ĐÀ NẴNG — Nhấn [F7] để bật/tắt khóa Camera theo từng phòng R")

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or get_parent() == get_tree().root:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		per_room_camera_lock = not per_room_camera_lock
		_apply_camera_for_zone(current_zone_id if not current_zone_id.is_empty() else "R01")
		var gm = get_node_or_null("/root/GameManager")
		if gm:
			var mode_txt := "BẬT (Khóa gọn theo từng phòng R)" if per_room_camera_lock else "TẮT (Xem thông suốt toàn Map)"
			gm.notice.emit("🎥 Chế độ Camera theo từng phòng: " + mode_txt)

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var players = get_tree().get_nodes_in_group("player")
	if players.size() == 0:
		return
	var sam = players[0]
	var pos: Vector2 = sam.global_position
	var detected_id := _detect_zone_id(pos)

	if detected_id != current_zone_id:
		current_zone_id = detected_id
		_on_zone_changed(current_zone_id)

func _detect_zone_id(pos: Vector2) -> String:
	# Khu ẩn nằm dưới gầm cầu Room 10 (y > 930) hoặc trong ống thông gió đứng (x: 7720..7920, y > 290)
	if pos.y > 930.0 and pos.x >= 6620.0 and pos.x <= 7920.0:
		return "Secret"
	if pos.y > 290.0 and pos.x >= 7720.0 and pos.x <= 7920.0:
		return "Secret"
	if pos.x < 1536.0:
		return "R06"
	if pos.x < 2496.0:
		return "R07"
	if pos.x < 4224.0:
		return "R08"
	if pos.x < 5952.0:
		return "R09"
	return "R10"

func _on_zone_changed(zone_id: String) -> void:
	var cfg: Dictionary = ZONE_DEFS.get(zone_id, ZONE_DEFS["R06"])
	var title: String = cfg["title"]
	var subtitle: String = cfg["subtitle"]
	var col: Color = cfg["color"]

	# 1. Cập nhật tiêu đề HUD ngay lập tức để phân biệt R hiện tại
	var world := get_tree().get_first_node_in_group("world_controller")
	if is_instance_valid(world):
		var hud_node := world.get_node_or_null("UI/HUD/Margin/Rows/Title") as Label
		if is_instance_valid(hud_node):
			hud_node.text = title + "  /  CHRONICLES OF S"

	# 2. Hiển thị banner chuyển khu ở đầu màn hình
	_show_zone_banner(cfg["tag"], title, subtitle, col)

	# 3. Thông báo nhanh trên HUD & chuyển BGM theo từng phòng R
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("🚩 " + title)
		if gm.has_method("set_zone_bgm"):
			gm.call("set_zone_bgm", zone_id)

	# 4. Cập nhật giới hạn camera nếu đang bật chế độ từng phòng hoặc vừa chui vào Khu Ẩn
	_apply_camera_for_zone(zone_id)

func _apply_camera_for_zone(zone_id: String) -> void:
	var world_controllers = get_tree().get_nodes_in_group("world_controller")
	if world_controllers.size() == 0:
		return
	var wc = world_controllers[0]
	if not is_instance_valid(wc) or not ("camera" in wc) or not is_instance_valid(wc.camera):
		return

	var target_bounds := camera_bounds
	if per_room_camera_lock or zone_id == "Secret":
		var cfg: Dictionary = ZONE_DEFS.get(zone_id, {})
		if cfg.has("bounds"):
			target_bounds = cfg["bounds"]
	wc.camera.room = target_bounds

func _setup_full_camera() -> void:
	var world_controllers = get_tree().get_nodes_in_group("world_controller")
	if world_controllers.size() > 0:
		var wc = world_controllers[0]
		if is_instance_valid(wc) and "camera" in wc and is_instance_valid(wc.camera):
			if per_room_camera_lock:
				_apply_camera_for_zone(start_at_zone)
			else:
				wc.camera.room = camera_bounds

func _setup_player_start() -> void:
	var players = get_tree().get_nodes_in_group("player")
	if players.size() == 0:
		return
	var sam = players[0]

	if start_at_zone != "R06":
		match start_at_zone:
			"R07": sam.global_position = Vector2(1600.0, 464.0)
			"R08": sam.global_position = Vector2(2560.0, 560.0)
			"R09": sam.global_position = Vector2(4320.0, 512.0)
			"R10": sam.global_position = Vector2(6020.0, 224.0)
			"Secret": sam.global_position = Vector2(6860.0, 1280.0)
		sam.velocity = Vector2.ZERO
		if "reset_physics_interpolation" in sam:
			sam.reset_physics_interpolation()

	var gm = get_node_or_null("/root/GameManager")
	if gm:
		var dash_changed := false
		if bool(gm.unlocked_skills.get("dash", false)):
			gm.unlocked_skills["dash"] = false
			dash_changed = true
		if bool(gm.unlocked_skills.get("air_dash", false)):
			gm.unlocked_skills["air_dash"] = false
			dash_changed = true
		if dash_changed:
			gm.skills_changed.emit()
		if not gm.has_skill("double_jump"):
			gm.unlock_skill("double_jump")

	# Cập nhật ngay tên R ban đầu
	var init_id := _detect_zone_id(sam.global_position)
	current_zone_id = init_id
	_on_zone_changed(init_id)

func _build_zone_banner_ui() -> void:
	_banner_layer = CanvasLayer.new()
	_banner_layer.name = "ZoneBannerLayer"
	_banner_layer.layer = 18
	add_child(_banner_layer)

	_banner_panel = PanelContainer.new()
	_banner_panel.anchors_preset = Control.PRESET_TOP_WIDE
	_banner_panel.offset_left = 300.0
	_banner_panel.offset_right = -300.0
	_banner_panel.offset_top = 64.0
	_banner_panel.offset_bottom = 128.0
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.modulate.a = 0.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.12, 0.86)
	sb.border_color = Color(0.35, 0.9, 1.0, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_banner_panel.add_theme_stylebox_override("panel", sb)
	_banner_layer.add_child(_banner_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	_banner_panel.add_child(vbox)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(hbox)

	_banner_tag_label = Label.new()
	_banner_tag_label.add_theme_font_size_override("font_size", 14)
	hbox.add_child(_banner_tag_label)

	_banner_title_label = Label.new()
	_banner_title_label.add_theme_font_size_override("font_size", 17)
	hbox.add_child(_banner_title_label)

	_banner_sub_label = Label.new()
	_banner_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub_label.add_theme_font_size_override("font_size", 12)
	_banner_sub_label.modulate = Color(0.82, 0.9, 0.98, 0.92)
	vbox.add_child(_banner_sub_label)

func _show_zone_banner(tag: String, title: String, subtitle: String, accent: Color) -> void:
	if not is_instance_valid(_banner_panel):
		return
	var sb := _banner_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.border_color = accent
	_banner_tag_label.text = "[ %s ]" % tag
	_banner_tag_label.modulate = accent
	_banner_title_label.text = title
	_banner_title_label.modulate = Color(0.97, 0.99, 1.0, 1.0)
	_banner_sub_label.text = subtitle

	if is_instance_valid(_banner_tween):
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_panel.modulate.a = 0.0
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.22)
	_banner_tween.tween_interval(2.0)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.45)

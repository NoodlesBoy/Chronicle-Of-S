extends CanvasLayer

const TRIAL_ROOMS := [
	{"id": "Trial_dash", "label": "4: Trial Dash"},
	{"id": "Trial_double_jump", "label": "5: Trial Double Jump"},
	{"id": "Trial_air_dash", "label": "6: Trial Air Dash"},
]

const HANOI_RND_ROOMS := [
	{"id": "Hanoi_R01", "label": "R01 · Sảnh Tiếp Đón"},
	{"id": "Hanoi_MiniBoss1", "label": "Mini Boss 1"},
	{"id": "Hanoi_R02", "label": "R02 · Phòng Phân Tích"},
	{"id": "Hanoi_R02_Secret", "label": "R02 Secret · Khu Vực Ẩn"},
	{"id": "Hanoi_R03", "label": "R03 · Lõi Dữ Liệu"},
	{"id": "Hanoi_R03_HTC", "label": "R03 Boss · HTC (M7)"},
	{"id": "Hanoi_R04", "label": "R04 · Thử Nghiệm Nâng Cao"},
	{"id": "Hanoi_R05", "label": "R05 · Đấu Trường (Neo)"},
	{"id": "Hanoi_R06", "label": "R06 · Trục Trung Chuyển"},
]

const DANANG_ROOMS := [
	{"id": "Danang_R06", "label": "R06 · Ven Biển & Tàu Đắm"},
	{"id": "Danang_R07", "label": "R07 · Khoang Tàu"},
	{"id": "Danang_R08", "label": "R08 · Đê Đá & Trạm KCC"},
	{"id": "Danang_R09", "label": "R09 · Đấu Trường Boss"},
	{"id": "Danang_R10", "label": "R10 · Cầu Rồng"},
	{"id": "Danang_Secret", "label": "Secret · Bảo Trì Cầu"},
]


func _ready() -> void:
	add_to_group("hud_text_overlay")
	get_node("/root/GameManager").settings_changed.connect(apply_visibility)
	_setup_group_menu("Buttons/TrialGroupBtn", TRIAL_ROOMS)
	_setup_group_menu("Buttons/HanoiGroupBtn", HANOI_RND_ROOMS)
	_setup_group_menu("Buttons/DanangGroupBtn", DANANG_ROOMS)
	apply_visibility()


func _setup_group_menu(node_path: String, entries: Array) -> void:
	var menu_btn := get_node_or_null(node_path) as MenuButton
	if menu_btn == null:
		return
	var popup := menu_btn.get_popup()
	popup.clear()
	for i in range(entries.size()):
		popup.add_item(Loc.t(str(entries[i]["label"])), i)
	popup.id_pressed.connect(func(id: int) -> void:
		if id >= 0 and id < entries.size():
			var target_id: String = str(entries[id]["id"])
			var world := get_parent()
			if world != null and world.has_method("load_room"):
				world.call("load_room", target_id)
		menu_btn.release_focus()
	)


func apply_visibility() -> void:
	if is_inside_tree():
		visible = get_node("/root/GameManager").hud_text_enabled

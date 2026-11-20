@tool
extends "res://scenes/levels/hollow_opening/opening_room.gd"
class_name DanangRoomController

@export var wait_for_intro_dialogue: bool = false
@export var per_room_camera_lock: bool = false

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint() or get_parent() == get_tree().root:
		return

	add_to_group("danang_rooms")
	call_deferred("_apply_map2_rules")

	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("📍 " + room_title)

func _apply_map2_rules() -> void:
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		# Map 2 (Đà Nẵng) chưa mở khóa kỹ năng Dash / Air Dash
		var dash_changed := false
		if bool(gm.unlocked_skills.get("dash", false)):
			gm.unlocked_skills["dash"] = false
			dash_changed = true
		if bool(gm.unlocked_skills.get("air_dash", false)):
			gm.unlocked_skills["air_dash"] = false
			dash_changed = true
		if dash_changed:
			gm.skills_changed.emit()
	if gm and room_id in ["Danang_R08", "Danang_R09", "Danang_R10", "Danang_Secret"]:
		gm.set_meta("has_s_beam", true)
		gm.has_ultimate_core = true
		gm.set_meta("has_ultimate_core", true)
		var target_cells: int = 2 if bool(gm.get_meta("danang_secret_energy_core", false)) else 1
		gm.max_ultimate_cells = target_cells
		gm.ultimate_charge = clampf(gm.ultimate_charge, 0.0, float(target_cells) * 100.0)
		gm.ultimate_changed.emit(gm.ultimate_charge, gm.max_ultimate_cells, gm.has_ultimate_core)
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		var sam = players[0]
		if "dash_cooldown" in sam:
			sam.set_meta("dash_locked_map2", true)
		if is_instance_valid(sam.get("combat")) and gm:
			sam.combat.unarmed_mode = not bool(gm.get_meta("has_s_beam", false))
		if gm and not gm.has_skill("double_jump"):
			gm.unlock_skill("double_jump")

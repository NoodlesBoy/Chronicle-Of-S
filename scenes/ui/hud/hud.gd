extends CanvasLayer

const HEART_FULL: Texture2D = preload("res://assets/ui/hearts/heart_full.svg")
const HEART_EMPTY: Texture2D = preload("res://assets/ui/hearts/heart_empty.svg")

var _progression_ref: Node
var progression: Node:
	get:
		if not is_instance_valid(_progression_ref):
			_progression_ref = get_node_or_null("/root/GameManager")
		return _progression_ref

@export var player: CharacterBody2D
@export var camera: Camera2D
var debug_enabled := false
@onready var measurements: Label = $Margin/Rows/Measurements
@onready var hearts: HBoxContainer = $StatusBar/MarginContainer/VBoxContainer/Hearts
@onready var energy_bar: ProgressBar = $StatusBar/MarginContainer/VBoxContainer/EnergyBar
@onready var gold_label: Label = $StatusBar/MarginContainer/VBoxContainer/GoldRow/GoldCount
@onready var sam_status_panel: Control = get_node_or_null("StatusBar/SamStatusPanel")

var notice_left := 0.0
var _measurements_left := 0.0

func set_debug_enabled(enabled: bool) -> void:
	debug_enabled = enabled
	_measurements_left = 0.0
	measurements.visible = enabled
	set_process(debug_enabled or notice_left > 0.0)
	apply_text_visibility()

func _ready() -> void:
	add_to_group("hud_text_overlay")
	set_process(debug_enabled or notice_left > 0.0)
	update_health(5, 5)
	progression.settings_changed.connect(apply_text_visibility)
	apply_text_visibility()
	progression.skills_changed.connect(update_progression)
	progression.gold_changed.connect(_on_gold_changed)
	progression.energy_changed.connect(update_energy)
	if progression.has_signal("qi_changed"):
		progression.qi_changed.connect(_on_qi_changed)
	progression.checkpoint_changed.connect(update_progression)
	progression.notice.connect(show_notice)
	update_energy(progression.energy, progression.MAX_ENERGY)
	update_gold(progression.gold)
	update_progression()
	_sync_intro_hud_visibility()
	call_deferred("setup_player")


func set_gameplay_hud_visible(show_hud: bool) -> void:
	var status_layer := get_node_or_null("StatusBar") as CanvasLayer
	if status_layer != null:
		status_layer.visible = show_hud
	var mm_layer := get_node_or_null("MiniMapLayer") as CanvasLayer
	if mm_layer != null:
		mm_layer.visible = show_hud


func _sync_intro_hud_visibility() -> void:
	if progression == null:
		return
	var in_r01 := str(progression.get("current_room_id")) == "Hanoi_R01"
	var unlocked := bool(progression.get_meta("hud_unlocked", false)) or bool(progression.get_meta("s1_intro_shown", false)) or bool(progression.get_meta("s1_color_unlocked", false))
	set_gameplay_hud_visible((not in_r01) or unlocked)

func setup_player() -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if not is_instance_valid(player):
		return
	if player.has_signal("health_changed") and not player.health_changed.is_connected(update_health):
		player.health_changed.connect(update_health)
	update_health(int(player.get("hp")), int(player.get("max_hp")))

func _on_qi_changed(qi_val: float, max_qi: int) -> void:
	energy_bar.max_value = float(max_qi)
	energy_bar.value = qi_val
	energy_bar.tooltip_text = Loc.t("Khí Qi: %.1f/%d") % [qi_val, max_qi]
	if is_instance_valid(sam_status_panel) and sam_status_panel.has_method("set_mana_data"):
		sam_status_panel.call("set_mana_data", qi_val, float(max_qi))
	update_progression()

func update_health(current_hp: int, max_hp: int) -> void:
	var heart_count: int = maxi(max_hp, 0)
	while hearts.get_child_count() > heart_count:
		var heart = hearts.get_child(hearts.get_child_count() - 1)
		hearts.remove_child(heart)
		heart.queue_free()
	while hearts.get_child_count() < heart_count:
		var heart := TextureRect.new()
		heart.custom_minimum_size = Vector2(32, 32)
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hearts.add_child(heart)
	var filled: int = clampi(current_hp, 0, heart_count)
	for index in range(heart_count):
		var heart: TextureRect = hearts.get_child(index)
		heart.texture = HEART_FULL if index < filled else HEART_EMPTY
		heart.self_modulate = Color.WHITE
	if is_instance_valid(sam_status_panel) and sam_status_panel.has_method("set_health_data"):
		sam_status_panel.call("set_health_data", filled, heart_count)

func update_energy(current: int, maximum: int) -> void:
	energy_bar.max_value = float(maximum)
	var qi_val: float = float(progression.get("qi_points")) if "qi_points" in progression else float(current)
	energy_bar.value = qi_val
	energy_bar.tooltip_text = Loc.t("Khí Qi: %.1f/%d") % [qi_val, maximum]
	if is_instance_valid(sam_status_panel) and sam_status_panel.has_method("set_mana_data"):
		sam_status_panel.call("set_mana_data", qi_val, float(maximum))

func _on_gold_changed(total: int) -> void:
	update_gold(total)
	update_progression()

func update_gold(total: int) -> void:
	gold_label.text = str(total)
	if is_instance_valid(sam_status_panel) and sam_status_panel.has_method("set_gold_data"):
		sam_status_panel.call("set_gold_data", total)

func update_progression() -> void:
	var states: Array[String] = []
	for skill in ["dash", "double_jump", "air_dash"]:
		states.append(skill.to_upper().replace("_", " ") + Loc.t(": MỞ" if progression.has_skill(skill) else ": KHÓA"))
	var qi_val: float = float(progression.get("qi_points")) if "qi_points" in progression else float(progression.energy)
	$Margin/Rows/Progression.text = " · ".join(states) + "  |  Qi: %.1f/5" % qi_val

func show_notice(message: String) -> void:
	$Margin/Rows/Notice.text = Loc.t(message)
	notice_left = 3.0
	set_process(true)

func _process(_dt: float) -> void:
	if notice_left > 0.0:
		notice_left = maxf(0.0, notice_left - _dt)
		if notice_left <= 0.0:
			$Margin/Rows/Notice.text = ""
	if not debug_enabled:
		if notice_left <= 0.0:
			set_process(false)
		return
	if not is_instance_valid(player) or not is_instance_valid(camera):
		return
	_measurements_left -= _dt
	if _measurements_left > 0.0:
		return
	_measurements_left = 0.08
	var fps: int = roundi(Engine.get_frames_per_second())
	var frame_ms: float = 1000.0 / maxf(1.0, float(fps))
	var vx_u: float = player.velocity.x / 2.95
	var vy_u: float = -player.velocity.y / 2.95
	var fov_deg: float = float(camera.get("fov_degrees")) if "fov_degrees" in camera else 68.0
	var vis_h_u: float = camera.call("get_visible_height_u") if camera.has_method("get_visible_height_u") else 323.76
	var combat_node: Node = player.get_node_or_null("Combat")
	var c_state: String = str(combat_node.get("current_state_name")) if combat_node != null else "NONE"
	var hp_pts: float = float(player.get("hp_points")) if "hp_points" in player else 100.0
	measurements.text = "FPS: %d (%.1f ms) | Nine Sols Vel: (%.1f, %.1f) u/s | Collider: 10×30 u | Hurtbox: 12×34 u | Idle Mesh: 27.1×39 u\nCamera FOV: %.0f° (Z=-240 u, ViewH=%.1f u, SmoothDamp=0.07s) | Combat: %s | HP: %.0f/100" % [
		fps, frame_ms, vx_u, vy_u, fov_deg, vis_h_u, c_state, hp_pts
	]

func apply_text_visibility() -> void:
	if not is_inside_tree():
		return
	var show_text: bool = progression.hud_text_enabled
	$Margin/Rows/Title.visible = show_text
	$Margin/Rows/Controls.visible = show_text
	$Margin/Rows/Progression.visible = show_text
	$Margin/Rows/Notice.visible = show_text
	measurements.visible = debug_enabled
	visible = show_text or debug_enabled

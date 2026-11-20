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
	call_deferred("setup_player")

func setup_player() -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if not is_instance_valid(player):
		return
	if player.has_signal("health_changed") and not player.health_changed.is_connected(update_health):
		player.health_changed.connect(update_health)
	if player.has_signal("internal_injury_changed") and not player.internal_injury_changed.is_connected(_on_internal_injury_changed):
		player.internal_injury_changed.connect(_on_internal_injury_changed)
	update_health(int(player.get("hp")), int(player.get("max_hp")))

func _on_internal_injury_changed(_hp_pts: float, _injury_pts: float, _max_pts: float) -> void:
	if is_instance_valid(player):
		update_health(int(player.get("hp")), int(player.get("max_hp")))
		update_progression()

func _on_qi_changed(qi_val: float, max_qi: int) -> void:
	energy_bar.max_value = float(max_qi)
	energy_bar.value = qi_val
	energy_bar.tooltip_text = "Khí Qi: %.1f/%d" % [qi_val, max_qi]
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
	var injury_hearts := 0
	if is_instance_valid(player) and "internal_injury" in player:
		injury_hearts = int(ceil(float(player.get("internal_injury")) / 20.0 - 0.05))
	for index in range(heart_count):
		var heart: TextureRect = hearts.get_child(index)
		heart.texture = HEART_FULL if index < filled else HEART_EMPTY
		if index < filled and index >= filled - injury_hearts:
			# Tint hearts affected by Nine Sols Internal Injury (Nội Thương) amber-crimson
			heart.self_modulate = Color(1.0, 0.58, 0.25, 0.92)
		else:
			heart.self_modulate = Color.WHITE

func update_energy(current: int, maximum: int) -> void:
	energy_bar.max_value = float(maximum)
	var qi_val: float = float(progression.get("qi_points")) if "qi_points" in progression else float(current)
	energy_bar.value = qi_val
	energy_bar.tooltip_text = "Khí Qi: %.1f/%d" % [qi_val, maximum]

func _on_gold_changed(total: int) -> void:
	update_gold(total)
	update_progression()

func update_gold(total: int) -> void:
	gold_label.text = str(total)

func update_progression() -> void:
	var states: Array[String] = []
	for skill in ["dash", "double_jump", "air_dash"]:
		states.append(skill.to_upper().replace("_", " ") + (": MỞ" if progression.has_skill(skill) else ": KHÓA"))
	var qi_val: float = float(progression.get("qi_points")) if "qi_points" in progression else float(progression.energy)
	var injury_val: float = float(player.get("internal_injury")) if is_instance_valid(player) and "internal_injury" in player else 0.0
	var pipes: int = int(player.get("pipe_charges")) if is_instance_valid(player) and "pipe_charges" in player else 2
	$Margin/Rows/Progression.text = " · ".join(states) + "  |  Qi: %.1f/5  |  Nội thương: %.0f  |  Bình thuốc (H/Q): %d" % [qi_val, injury_val, pipes]

func show_notice(message: String) -> void:
	$Margin/Rows/Notice.text = message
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
	var inj_pts: float = float(player.get("internal_injury")) if "internal_injury" in player else 0.0
	measurements.text = "FPS: %d (%.1f ms) | Nine Sols Vel: (%.1f, %.1f) u/s | Collider: 10×30 u | Hurtbox: 12×34 u | Idle Mesh: 27.1×39 u\nCamera FOV: %.0f° (Z=-240 u, ViewH=%.1f u, SmoothDamp=0.07s) | Combat: %s | HP: %.0f/100 (Nội thương: %.0f)" % [
		fps, frame_ms, vx_u, vy_u, fov_deg, vis_h_u, c_state, hp_pts, inj_pts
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

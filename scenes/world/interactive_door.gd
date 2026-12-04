@tool
extends Area2D

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

@export var target_room: String = "Town"
@export var entry_marker: String = "default"
@export var door_title: String = "CỬA RA CITY"
@export var prompt_text: String = "[J / C] Mở cửa"
@export var draw_door_frame: bool = true
@export var door_size: Vector2 = Vector2(96.0, 176.0):
	set(value):
		door_size = Vector2(maxf(value.x, 40.0), maxf(value.y, 80.0))
		if is_node_ready():
			_refresh_collision()
		queue_redraw()

var _nearby_player: Node2D = null
var _activated: bool = false
var _time: float = 0.0
var _col_shape: CollisionShape2D = null
var _caption_lbl: Label = null

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	_setup_nodes()
	_refresh_collision()
	_update_caption()
	queue_redraw()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _setup_nodes() -> void:
	_col_shape = get_node_or_null("CollisionShape2D")
	if _col_shape == null:
		_col_shape = CollisionShape2D.new()
		_col_shape.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(door_size.x + 36.0, door_size.y)
		_col_shape.shape = rect
		_col_shape.position = Vector2(0.0, -door_size.y * 0.5)
		add_child(_col_shape)

	_caption_lbl = get_node_or_null("Caption") as Label
	if _caption_lbl == null:
		_caption_lbl = Label.new()
		_caption_lbl.name = "Caption"
		_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption_lbl.offset_left = -160.0
		_caption_lbl.offset_right = 160.0
		_caption_lbl.offset_top = -door_size.y - 54.0
		_caption_lbl.offset_bottom = -door_size.y - 10.0
		_caption_lbl.add_theme_font_size_override("font_size", 14)
		_caption_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0, 0.98))
		_caption_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12, 0.98))
		_caption_lbl.add_theme_constant_override("outline_size", 4)
		add_child(_caption_lbl)

func _refresh_collision() -> void:
	if _col_shape != null and _col_shape.shape is RectangleShape2D:
		(_col_shape.shape as RectangleShape2D).size = Vector2(door_size.x + 36.0, door_size.y)
		_col_shape.position = Vector2(0.0, -door_size.y * 0.5)
	if _caption_lbl != null:
		_caption_lbl.offset_top = -door_size.y - 54.0
		_caption_lbl.offset_bottom = -door_size.y - 10.0

func _update_caption() -> void:
	if _caption_lbl == null:
		return
	if Engine.is_editor_hint():
		_caption_lbl.visible = true
		_caption_lbl.text = door_title
		return
	if is_instance_valid(_nearby_player) and not _activated:
		_caption_lbl.visible = true
		_caption_lbl.text = door_title + "\n" + prompt_text
		_caption_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.38, 1.0))
	else:
		_caption_lbl.visible = true
		_caption_lbl.text = door_title
		_caption_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0, 0.85))

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_nearby_player = body
	_update_caption()

func _on_body_exited(body: Node2D) -> void:
	if body == _nearby_player:
		_nearby_player = null
		_update_caption()

func _process(dt: float) -> void:
	_time += dt
	if draw_door_frame:
		queue_redraw()
	if Engine.is_editor_hint() or _activated:
		return
	if is_instance_valid(_nearby_player):
		if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("interact"):
			_enter_door()

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _activated or not is_instance_valid(_nearby_player):
		return
	if event.is_action_pressed("attack") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_enter_door()

func _enter_door() -> void:
	if _activated or target_room.is_empty():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and (bool(gm.get("upgrade_dialog_open")) or bool(gm.get("shop_dialog_open")) or bool(gm.get("transition_playing"))):
		return
	_activated = true
	_update_caption()
	var world := get_tree().get_first_node_in_group("world_controller")
	if world != null:
		world.call_deferred("enter_room", target_room, entry_marker)
		var tree := get_tree()
		if tree != null:
			tree.create_timer(0.8).timeout.connect(func():
				if is_instance_valid(self):
					_activated = false
					_update_caption()
			, CONNECT_ONE_SHOT)

func _draw() -> void:
	if not draw_door_frame:
		return
	var w: float = door_size.x
	var h: float = door_size.y
	var hw: float = w * 0.5
	var pulse: float = 0.72 + 0.28 * sin(_time * 3.8)
	var is_near: bool = is_instance_valid(_nearby_player)

	var frame_col := Color(0.10, 0.16, 0.26, 0.98)
	var panel_col := Color(0.05, 0.09, 0.16, 0.98)
	var glow_col := Color(1.0, 0.88, 0.32, 0.95) if is_near else Color(0.28, 0.88, 0.98, 0.88 * pulse)

	# 1. Bậc thềm & Khung bao thép ngoài cánh cửa (Heavy Armored Door Frame)
	SURFACE_ART.plate(self, Rect2(-hw - 12.0, -h - 10.0, w + 24.0, h + 10.0), frame_col)

	# 2. Hai cánh cửa trượt kim loại khép ở giữa (Double Sliding Blast Doors)
	SURFACE_ART.plate(self, Rect2(-hw, -h, w, h), panel_col)

	# Khe giữa 2 cánh cửa + vệt sáng năng lượng dọc khe
	draw_line(Vector2(0.0, -h), Vector2(0.0, 0.0), Color(0.02, 0.04, 0.08, 0.98), 3.0)
	VFX_ART.draw_energy_beam(self, Vector2(0.0, -h + 8.0), Vector2(0.0, -8.0), 12.0 if is_near else 8.0, glow_col, (0.78 if is_near else 0.50) * pulse)

	# Các gân thép gia cố trên 2 cánh cửa
	for y_ratio in [0.25, 0.52, 0.78]:
		var ry: float = -h * y_ratio
		draw_line(Vector2(-hw + 8.0, ry), Vector2(-6.0, ry), Color(0.18, 0.30, 0.45, 0.9), 2.5)
		draw_line(Vector2(6.0, ry), Vector2(hw - 8.0, ry), Color(0.18, 0.30, 0.45, 0.9), 2.5)

	# Khóa cảm biến trung tâm (Holographic Interlock Seal + Optical Flare)
	var lock_center := Vector2(0.0, -h * 0.52)
	draw_circle(lock_center, 13.0, frame_col)
	VFX_ART.draw_soft_light(self, lock_center, Vector2(88.0, 88.0), glow_col, (0.44 if is_near else 0.24) * pulse)
	VFX_ART.draw_emp_ring(self, lock_center, 15.0 + (2.5 if is_near else 0.0), _time * (1.8 if is_near else 0.9), glow_col, (0.78 if is_near else 0.52) * pulse)
	VFX_ART.draw_optical_flare(self, lock_center, Vector2(68.0 if is_near else 46.0, 16.0), 0.0, glow_col, (0.85 if is_near else 0.56) * pulse)
	draw_circle(lock_center, 4.0, Color(1.0, 0.98, 0.92, 0.95))

	# Đèn báo hiệu phía trên đỉnh cửa + luồng chiếu nhẹ
	VFX_ART.draw_energy_beam(self, Vector2(-28.0, -h - 5.0), Vector2(28.0, -h - 5.0), 10.0, glow_col, 0.80 * pulse)
	VFX_ART.draw_optical_flare(self, Vector2(0.0, -h - 5.0), Vector2(92.0, 20.0), 0.0, glow_col, (0.75 if is_near else 0.48) * pulse)

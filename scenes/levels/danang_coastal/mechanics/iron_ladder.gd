@tool
extends Area2D
class_name IronLadder

## Thang sắt nối 2 tầng trong khoang tàu Room 7:
## Cho phép Sam trèo lên/xuống mượt mà bằng [W/S] hoặc [Lên/Xuống] qua nắp hầm tàu một chiều.

@export var ladder_height: float = 156.0:
	set(value):
		ladder_height = maxf(64.0, value)
		_refresh_shape()
		queue_redraw()

@export var ladder_width: float = 40.0:
	set(value):
		ladder_width = maxf(24.0, value)
		_refresh_shape()
		queue_redraw()
@export var climb_speed: float = 215.0

var _sam_near: CharacterBody2D = null
var _climbing: bool = false
var _hatch_exception: PhysicsBody2D = null

@onready var col_shape: CollisionShape2D = $CollisionShape2D
@onready var prompt_label: Label = $PromptLabel

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_refresh_shape()
	if prompt_label:
		prompt_label.visible = false
	if Engine.is_editor_hint():
		queue_redraw()
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _refresh_shape() -> void:
	if col_shape and col_shape.shape is RectangleShape2D:
		(col_shape.shape as RectangleShape2D).size = Vector2(ladder_width + 32.0, ladder_height + 64.0)
		col_shape.position = Vector2(0.0, ladder_height * 0.5 - 12.0)

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D and body.is_in_group("player"):
		_sam_near = body as CharacterBody2D
		if prompt_label:
			prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body == _sam_near:
		_release_ladder(_sam_near)
		_sam_near = null
		if prompt_label:
			prompt_label.visible = false

func _release_ladder(sam: CharacterBody2D) -> void:
	_climbing = false
	if is_instance_valid(sam):
		sam.set_meta("on_ladder", false)
		sam.set_meta("ladder_vel_y", 0.0)
		if is_instance_valid(_hatch_exception):
			sam.remove_collision_exception_with(_hatch_exception)
	_hatch_exception = null

func _find_top_hatch() -> PhysicsBody2D:
	if get_parent() == null:
		return null
	for node_name in ["HatchGrateOneWay", "DikeUpperFloorOneWay"]:
		var hatch := get_parent().get_node_or_null(node_name) as PhysicsBody2D
		if is_instance_valid(hatch):
			return hatch
	return null

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_sam_near):
		return
	if Time.get_ticks_msec() < int(_sam_near.get_meta("ladder_jump_until_ms", 0)):
		_release_ladder(_sam_near)
		return
	var v_axis := Input.get_axis("look_up", "look_down")
	var top_sam_y := global_position.y - 56.0
	var bot_sam_y := global_position.y + ladder_height - 56.0

	var at_top := _sam_near.global_position.y <= top_sam_y + 1.5
	var at_bot := _sam_near.global_position.y >= bot_sam_y - 1.5 and _sam_near.is_on_floor()

	# Thả hatch exception khi đã vượt qua nắp hầm (xuống hẳn khoang dưới hoặc đã leo lên hẳn mặt boong)
	if is_instance_valid(_hatch_exception):
		if _sam_near.global_position.y > top_sam_y + 28.0 or (at_top and v_axis <= 0.15):
			_sam_near.remove_collision_exception_with(_hatch_exception)
			_hatch_exception = null

	if (v_axis < -0.15 and not at_top) or (v_axis > 0.15 and not at_bot):
		_climbing = true
		var hatch := _find_top_hatch()
		if v_axis > 0.15 and is_instance_valid(hatch) and _sam_near.global_position.y <= top_sam_y + 24.0:
			if _hatch_exception != hatch:
				_sam_near.add_collision_exception_with(hatch)
				_hatch_exception = hatch
				if _sam_near.is_on_floor():
					_sam_near.global_position.y += 2.0
		_sam_near.set_meta("on_ladder", true)
		_sam_near.set_meta("ladder_vel_y", v_axis * climb_speed)
		_sam_near.velocity.y = v_axis * climb_speed
		# Kéo nhẹ vào tâm thang để vượt qua khe cửa boong trên (52px) không bị kẹt vai
		if absf(Input.get_axis("left", "right")) < 0.2:
			_sam_near.global_position.x = lerpf(_sam_near.global_position.x, global_position.x, minf(1.0, delta * 14.0))
		if "wall_climbed" in _sam_near:
			_sam_near.set("wall_climbed", false)
		# Clamp mềm nếu đã chạm giới hạn đỉnh/đáy thang
		if v_axis < -0.15 and _sam_near.global_position.y <= top_sam_y + 0.5:
			_sam_near.global_position.y = top_sam_y
			_release_ladder(_sam_near)
			_sam_near.velocity.y = 0.0
	elif _climbing and not _sam_near.is_on_floor() and _sam_near.global_position.y > top_sam_y + 3.0 and _sam_near.global_position.y < bot_sam_y - 3.0:
		# Giữ Sam bám vững trên thang khi ngừng nhấn phím giữa chừng
		_sam_near.set_meta("on_ladder", true)
		_sam_near.set_meta("ladder_vel_y", 0.0)
		_sam_near.velocity.y = 0.0
	else:
		_release_ladder(_sam_near)

func _draw() -> void:
	var hw := ladder_width * 0.5
	var col_outline := Color(0.10, 0.08, 0.05, 0.96)
	var col_yellow_dk := Color(0.56, 0.36, 0.04, 1.0)
	var col_yellow := Color(0.92, 0.68, 0.10, 1.0)
	var col_yellow_hi := Color(1.0, 0.88, 0.36, 1.0)
	var col_steel := Color(0.18, 0.21, 0.26, 1.0)
	var col_rivet := Color(0.98, 0.90, 0.52, 0.95)

	# Hốc tấm thép nền phía sau lòng thang (che kín hoàn toàn hình thang mờ trong ảnh nền để chỉ hiển thị duy nhất 1 thang sắc nét)
	draw_rect(Rect2(-hw - 8.0, -4.0, ladder_width + 16.0, ladder_height + 4.0), Color(0.08, 0.11, 0.17, 0.98), true)
	draw_rect(Rect2(-hw - 2.0, -2.0, ladder_width + 4.0, ladder_height), Color(0.11, 0.15, 0.22, 0.96), true)
	draw_line(Vector2(0.0, 0.0), Vector2(0.0, ladder_height - 2.0), Color(0.06, 0.08, 0.13, 0.85), 2.0)

	# Giá thép bắt bu-lông nối khít 2 mép sàn boong trên (y = 0..22)
	for side_x in [-hw - 7.0, hw - 1.0]:
		draw_rect(Rect2(side_x, 0.0, 8.0, 22.0), col_outline, true)
		draw_rect(Rect2(side_x + 1.0, 1.0, 6.0, 20.0), col_yellow_dk, true)
		draw_circle(Vector2(side_x + 4.0, 6.0), 1.6, col_rivet)
		draw_circle(Vector2(side_x + 4.0, 16.0), 1.6, col_rivet)

	# Hai thanh dầm chữ C màu vàng công nghiệp gân guốc (mép ngoài +-26 quanh tâm)
	for side_dir in [-1.0, 1.0]:
		var rx := -hw - 6.0 if side_dir < 0.0 else hw
		# Viền tối + khối vàng chính + rãnh sâu bên trong + gờ bắt sáng
		draw_rect(Rect2(rx - 1.0, -6.0, 8.0, ladder_height + 8.0), col_outline, true)
		draw_rect(Rect2(rx, -5.0, 6.0, ladder_height + 6.0), col_yellow, true)
		draw_rect(Rect2(rx + (4.0 if side_dir < 0.0 else 0.0), -5.0, 2.0, ladder_height + 6.0), col_yellow_dk, true)
		draw_line(Vector2(rx + 1.5, -4.0), Vector2(rx + 1.5, ladder_height), col_yellow_hi, 1.4)
		# Chân đế neo sàn dưới có gờ vát hầm hố
		draw_rect(Rect2(rx - 2.0, ladder_height - 6.0, 10.0, 7.0), col_steel, true)
		draw_rect(Rect2(rx - 2.0, ladder_height - 6.0, 10.0, 7.0), col_yellow_dk, false, 1.2)

	# Các bậc thang gân guốc bản dày có gân nhám chống trượt & bu-lông hai đầu
	var step := 18.0
	var y := 8.0
	var idx := 0
	while y < ladder_height - 4.0:
		# Bóng đổ & khung bậc dày 6px
		draw_rect(Rect2(-hw, y - 3.0, ladder_width, 7.0), col_outline, true)
		draw_rect(Rect2(-hw, y - 2.5, ladder_width, 5.0), col_yellow_dk, true)
		draw_rect(Rect2(-hw + 1.0, y - 2.5, ladder_width - 2.0, 2.5), col_yellow, true)
		draw_line(Vector2(-hw + 2.0, y - 2.0), Vector2(hw - 2.0, y - 2.0), col_yellow_hi, 1.1)
		# Gân khía chống trượt dọc thân bậc
		for gx in range(int(-hw + 5.0), int(hw - 4.0), 5):
			draw_line(Vector2(float(gx), y - 2.0), Vector2(float(gx) + 1.5, y + 2.0), col_outline if (idx % 2 == 0) else col_yellow_dk, 1.3)
		# Khớp tán bu-lông gắn bậc vào dầm
		draw_circle(Vector2(-hw - 3.0, y), 1.7, col_rivet)
		draw_circle(Vector2(hw + 3.0, y), 1.7, col_rivet)
		y += step
		idx += 1

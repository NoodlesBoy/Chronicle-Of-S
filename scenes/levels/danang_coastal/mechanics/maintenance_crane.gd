@tool
extends AnimatableBody2D
class_name MaintenanceCrane

@export var cycle_time: float = 7.0 # 7s cycle back and forth
@export var move_distance: float = 380.0
@export var platform_width: float = 104.0
@export var platform_height: float = 18.0
@export var ceiling_offset_y: float = -365.0 # Treo sát trần hầm bảo trì (y = 1345 - 365 = 980)

var elapsed: float = 0.0
var start_x: float = 0.0

@onready var col_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	add_to_group("moving_platforms")
	start_x = position.x
	if col_shape and col_shape.shape is RectangleShape2D:
		col_shape.shape.size = Vector2(platform_width, platform_height)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		start_x = position.x
		queue_redraw()
		return
	elapsed += delta
	# Smooth sine oscillation across the chasm
	var phase = sin(TAU * (elapsed / cycle_time))
	position.x = start_x + phase * (move_distance * 0.5)
	queue_redraw()

func _draw() -> void:
	var half_w := platform_width * 0.5
	var half_h := platform_height * 0.5
	var rect := Rect2(-half_w, -half_h, platform_width, platform_height)
	var ceil_y := ceiling_offset_y

	# 0. Thanh ray dầm chữ I cố định sát trần hầm (đứng yên theo start_x khi bệ di chuyển)
	var anchor_ox := (start_x - position.x) if not Engine.is_editor_hint() else 0.0
	var rail_half := move_distance * 0.5 + 64.0
	var rx0 := anchor_ox - rail_half
	var rx1 := anchor_ox + rail_half
	# Giá đỡ bắt vít dầm ray lên trần đá
	var step_b := 110.0
	var bx := rx0 + 18.0
	while bx <= rx1 - 12.0:
		draw_rect(Rect2(bx - 6.0, ceil_y - 10.0, 12.0, 10.0), Color(0.16, 0.19, 0.28, 0.96), true)
		draw_rect(Rect2(bx - 6.0, ceil_y - 10.0, 12.0, 10.0), Color(0.42, 0.48, 0.62, 0.85), false, 1.2)
		bx += step_b
	# Dầm ray thép chữ I sát trần
	draw_rect(Rect2(rx0, ceil_y, rx1 - rx0, 10.0), Color(0.18, 0.22, 0.32, 0.98), true)
	draw_line(Vector2(rx0, ceil_y + 1.5), Vector2(rx1, ceil_y + 1.5), Color(0.55, 0.64, 0.80, 0.90), 2.0)
	draw_line(Vector2(rx0, ceil_y + 8.5), Vector2(rx1, ceil_y + 8.5), Color(0.92, 0.76, 0.20, 0.88), 2.0)

	# 1. Cụm con lăn & tời điện (Motorized Ceiling Trolley) trượt dọc thanh ray trần
	var trolley_y := ceil_y + 10.0
	draw_rect(Rect2(-26.0, trolley_y - 6.0, 52.0, 16.0), Color(0.14, 0.17, 0.25, 0.98), true)
	draw_rect(Rect2(-26.0, trolley_y - 6.0, 52.0, 16.0), Color(0.95, 0.80, 0.22, 0.95), false, 1.8)
	# Hai bánh xe thép lăn trên ray trần
	for wx in [-16.0, 16.0]:
		draw_circle(Vector2(wx, ceil_y + 5.0), 5.5, Color(0.28, 0.34, 0.44))
		draw_circle(Vector2(wx, ceil_y + 5.0), 2.5, Color(0.95, 0.82, 0.28))

	# 2. Hai dây cáp thép chịu tải kéo thẳng từ tời trên trần xuống cụm ròng rọc đỡ bệ
	var pulley_y := -54.0
	for cable_x in [-14.0, 14.0]:
		draw_line(Vector2(cable_x, trolley_y + 10.0), Vector2(cable_x, pulley_y), Color(0.58, 0.65, 0.76, 0.92), 2.2)
		draw_line(Vector2(cable_x - 0.8, trolley_y + 10.0), Vector2(cable_x - 0.8, pulley_y), Color(0.82, 0.88, 0.96, 0.55), 1.0)

	# 3. Cụm ròng rọc trung gian & cáp chằng chữ V nối vào 2 đầu bệ đá
	draw_line(Vector2(-half_w * 0.72, -half_h), Vector2(-14.0, pulley_y), Color(0.65, 0.72, 0.82, 0.95), 2.4)
	draw_line(Vector2(half_w * 0.72, -half_h), Vector2(14.0, pulley_y), Color(0.65, 0.72, 0.82, 0.95), 2.4)
	draw_rect(Rect2(-20.0, pulley_y - 6.0, 40.0, 12.0), Color(0.16, 0.19, 0.28, 0.98), true)
	draw_rect(Rect2(-20.0, pulley_y - 6.0, 40.0, 12.0), Color(0.92, 0.76, 0.20, 0.95), false, 1.6)
	draw_circle(Vector2(-12.0, pulley_y), 3.0, Color(0.92, 0.78, 0.22))
	draw_circle(Vector2(12.0, pulley_y), 3.0, Color(0.92, 0.78, 0.22))

	# 4. Nền móng phiến đá cống ngầm tím xanh đồng nhất với ảnh nền
	draw_rect(rect, Color(0.12, 0.14, 0.22, 0.98), true)
	draw_rect(Rect2(-half_w + 1.5, -half_h + 1.5, platform_width - 3.0, platform_height - 3.0), Color(0.22, 0.25, 0.38, 0.98), true)

	# Các phiến gạch đá lát trên mặt bệ cần cẩu
	var tile_w := 34.0
	var cur_x := -half_w
	while cur_x < half_w:
		var tw := minf(tile_w, half_w - cur_x)
		draw_line(Vector2(cur_x + tw - 1.0, -half_h), Vector2(cur_x + tw - 1.0, half_h), Color(0.08, 0.09, 0.14, 0.95), 1.5)
		cur_x += tile_w

	# Vát cạnh sáng bóng đỉnh bậc đá + ánh tím pha lê
	draw_line(Vector2(-half_w, -half_h + 1.0), Vector2(half_w, -half_h + 1.0), Color(0.68, 0.76, 0.98, 0.95), 1.8)
	draw_line(Vector2(-half_w + 8.0, -half_h + 2.5), Vector2(half_w - 8.0, -half_h + 2.5), Color(0.72, 0.45, 1.0, 0.45), 1.2)

	# Gờ an toàn sơn vàng đen mép sàn
	draw_rect(Rect2(-half_w, -half_h + 3.5, platform_width, 4.0), Color(0.92, 0.80, 0.22, 0.92), true)
	var num_s := int(platform_width / 14.0)
	for i in range(num_s):
		var sx := -half_w + float(i) * 14.0
		draw_line(Vector2(sx, -half_h + 3.5), Vector2(sx + 5.0, -half_h + 7.5), Color(0.12, 0.12, 0.16, 0.95), 1.8)
	draw_line(Vector2(-half_w, -half_h + 7.5), Vector2(half_w, -half_h + 7.5), Color(0.08, 0.09, 0.14, 0.95), 1.2)

	# Khung kẹp thép công nghiệp ôm hai bên mép bệ đá
	draw_rect(Rect2(-half_w - 2.0, -half_h - 1.0, 6.0, platform_height + 2.0), Color(0.40, 0.45, 0.55), true)
	draw_rect(Rect2(half_w - 4.0, -half_h - 1.0, 6.0, platform_height + 2.0), Color(0.40, 0.45, 0.55), true)

@tool
extends Node2D
class_name SecretMossyStoneFloor

## Vẽ trực quan Sàn Gạch Đá Đồng Nhất Với Hình Nền Khoang Bảo Trì Bí Mật (Map 2):
## - Thiết kế đồng bộ hoàn hảo với sàn gạch đá công nghệ tím xanh trong hình nền (y ≈ 1530.0)
## - Các phiến đá / gạch lát khổ lớn vát cạnh tinh xảo, rãnh nối sâu vững chắc
## - Gờ viền vàng đen phản quang an toàn (Hazard Stripe) tại mép hố vực nước đục
## - Phản chiếu ánh tím pha lê và ánh lam công nghệ nhẹ nhàng trên mặt đá bóng ẩm

@export var floor_left_x: float = 6700.0
@export var chasm_left_x: float = 7030.0
@export var chasm_right_x: float = 7460.0
@export var floor_right_x: float = 7910.0
@export var floor_top_y: float = 1530.0
@export var floor_height: float = 80.0

var _anim_t: float = 0.0

func _ready() -> void:
	z_index = 0
	queue_redraw()

func _process(delta: float) -> void:
	_anim_t += delta
	if Engine.is_editor_hint():
		queue_redraw()

func _draw() -> void:
	# 1. Đoạn sàn trái: x = floor_left_x .. chasm_left_x (6700..7030)
	_draw_crystal_stone_floor(floor_left_x, chasm_left_x, floor_top_y, floor_height, 17)
	# 2. Đoạn sàn phải: x = chasm_right_x .. floor_right_x (7460..7910)
	_draw_crystal_stone_floor(chasm_right_x, floor_right_x, floor_top_y, floor_height, 53)

func _draw_crystal_stone_floor(x0: float, x1: float, y0: float, h: float, seed_val: int) -> void:
	var w := x1 - x0
	var shimmer := 0.5 + 0.5 * sin(_anim_t * 2.2 + float(seed_val))

	# A. Nền móng khối đá bê tông chịu lực ngầm dưới sàn
	draw_rect(Rect2(x0, y0, w, h), Color(0.10, 0.11, 0.18, 1.0), true)
	draw_rect(Rect2(x0, y0 + h - 14.0, w, 14.0), Color(0.05, 0.06, 0.10, 1.0), true)

	# B. Các phiến gạch đá chữ nhật lát sàn (mỗi phiến rộng 64px, cao 26px)
	var tile_w := 64.0
	var tile_h := 26.0
	var num_rows := int(h / tile_h)

	for row in range(num_rows):
		var ty := y0 + float(row) * tile_h
		var row_offset := 32.0 if (row % 2 == 1) else 0.0
		var cur_x := x0 - (tile_w - row_offset)
		var col_idx := 0

		while cur_x < x1:
			var bx := maxf(x0, cur_x)
			var ex := minf(x1, cur_x + tile_w)
			if ex > bx:
				var pw := ex - bx
				var tone := 0.02 * float(((col_idx * 7 + row * 13 + seed_val) % 5) - 2)
				# Tông màu gạch đá tím xanh công nghệ đồng nhất với ảnh nền
				var base_col := Color(0.20 + tone, 0.22 + tone, 0.35 + tone * 1.2, 0.98)
				if row == 0:
					base_col = Color(0.23 + tone, 0.26 + tone, 0.40 + tone * 1.2, 0.98)

				# Thân viên gạch đá
				draw_rect(Rect2(bx + 1.2, ty + 1.2, maxf(1.0, pw - 2.4), tile_h - 2.4), base_col, true)

				# Vát cạnh sáng bóng (Chiseled bevel top)
				draw_line(Vector2(bx + 2.0, ty + 2.0), Vector2(ex - 2.0, ty + 2.0), Color(0.42, 0.48, 0.68, 0.75), 1.2)
				draw_line(Vector2(bx + 2.0, ty + 2.0), Vector2(bx + 2.0, ty + tile_h - 2.0), Color(0.35, 0.40, 0.58, 0.60), 1.0)
				# Bóng đổ đáy rãnh
				draw_line(Vector2(bx + 2.0, ty + tile_h - 1.5), Vector2(ex - 1.5, ty + tile_h - 1.5), Color(0.06, 0.07, 0.12, 0.85), 1.2)
				draw_line(Vector2(ex - 1.5, ty + 2.0), Vector2(ex - 1.5, ty + tile_h - 1.5), Color(0.06, 0.07, 0.12, 0.85), 1.0)

			cur_x += tile_w
			col_idx += 1

		# Đường mạch vữa ngang phân tách các hàng gạch
		if ty > y0:
			draw_line(Vector2(x0, ty), Vector2(x1, ty), Color(0.07, 0.08, 0.13, 0.95), 1.8)

	# C. Mép trên cùng của mặt sàn đi: Viền sáng phản chiếu ánh tinh thể tím & ánh đèn xanh
	draw_line(Vector2(x0, y0 + 1.0), Vector2(x1, y0 + 1.0), Color(0.68, 0.76, 0.98, 0.95), 2.0)
	draw_line(Vector2(x0, y0 + 2.5), Vector2(x1, y0 + 2.5), Color(0.40, 0.48, 0.72, 0.80), 1.2)

	# D. Gờ sơn phản quang vàng đen (Safety Hazard Striping) chạy dọc mép sàn trên khớp hoàn hảo với ảnh nền
	draw_rect(Rect2(x0, y0 + 3.5, w, 5.0), Color(0.94, 0.82, 0.22, 0.95), true)
	var num_stripes := int(w / 14.0)
	for si in range(num_stripes):
		var sx := x0 + float(si) * 14.0
		draw_line(Vector2(sx, y0 + 3.5), Vector2(sx + 5.5, y0 + 8.5), Color(0.10, 0.11, 0.16, 0.95), 2.2)
	draw_line(Vector2(x0, y0 + 8.5), Vector2(x1, y0 + 8.5), Color(0.08, 0.09, 0.14, 0.95), 1.5)

	# E. Phản chiếu ánh tím pha lê lung linh trên mặt đá (Crystal Ambient Glow)
	var glow_step := 96.0
	var gx := x0 + 48.0
	while gx < x1 - 32.0:
		var gl_w := 36.0 + 18.0 * sin(gx * 0.05 + _anim_t * 2.0)
		var glow_col := Color(0.72, 0.42, 1.0, 0.18 + 0.12 * shimmer)
		draw_rect(Rect2(gx - gl_w * 0.5, y0 + 9.5, gl_w, 4.0), glow_col, true)
		gx += glow_step

	# F. Vách mép cắt hố nước chasm (Chasm Lip) bọc viền thép chịu lực & đèn chỉ báo
	if x1 == chasm_left_x:
		# Mép hố bên trái
		draw_rect(Rect2(x1 - 6.0, y0, 6.0, 48.0), Color(0.14, 0.16, 0.24, 0.98), true)
		draw_line(Vector2(x1 - 1.0, y0), Vector2(x1 - 1.0, y0 + 48.0), Color(0.45, 0.75, 1.0, 0.90), 2.0)
		draw_circle(Vector2(x1 - 3.5, y0 + 16.0), 2.4, Color(1.0, 0.35, 0.25, 0.90 + 0.10 * shimmer))
	if x0 == chasm_right_x:
		# Mép hố bên phải
		draw_rect(Rect2(x0, y0, 6.0, 48.0), Color(0.14, 0.16, 0.24, 0.98), true)
		draw_line(Vector2(x0 + 1.0, y0), Vector2(x0 + 1.0, y0 + 48.0), Color(0.45, 0.75, 1.0, 0.90), 2.0)
		draw_circle(Vector2(x0 + 3.5, y0 + 16.0), 2.4, Color(1.0, 0.35, 0.25, 0.90 + 0.10 * shimmer))

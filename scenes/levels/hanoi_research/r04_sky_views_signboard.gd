@tool
extends Node2D

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")

## Bảng Chỉ Dẫn Sky Views ở cuối R04 (R04 Sky Views Directional Signboard)
## Gợi ý người chơi đi ra ban công tầng cao để sang Sảnh Thoát R05 (Panoramic Skyline View)

var _time: float = 0.0
var _redraw_accum: float = 0.0
var _nearby_player: bool = false
var _notice_cooldown: float = 0.0
var _player_ref: Node2D = null

func _ready() -> void:
	z_index = 2
	queue_redraw()

func _process(dt: float) -> void:
	_time += dt
	if _notice_cooldown > 0.0:
		_notice_cooldown = maxf(0.0, _notice_cooldown - dt)

	var on_screen := true
	if not Engine.is_editor_hint():
		if not is_instance_valid(_player_ref) and is_inside_tree():
			_player_ref = get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(_player_ref):
			var dist := absf(_player_ref.global_position.x - global_position.x)
			var dy := absf(_player_ref.global_position.y - global_position.y)
			on_screen = dist <= 950.0 and dy <= 650.0
			if dist <= 120.0 and dy <= 80.0:
				if not _nearby_player and _notice_cooldown <= 0.0:
					_nearby_player = true
					_notice_cooldown = 8.0
					var gm := get_node_or_null("/root/GameManager")
					if gm != null:
						if gm.has_method("play_sfx"):
							gm.call("play_sfx", "data_tick", 0.04)
						if gm.has_signal("notice"):
							gm.emit_signal("notice", "🔭 ĐÃ ĐẾN BAN CÔNG SKY VIEWS! Đi sang trái để tiến vào Sảnh Thoát R05 ngắm toàn cảnh Hà Nội!")
			elif dist > 160.0:
				_nearby_player = false

	if on_screen:
		_redraw_accum += dt
		if _redraw_accum >= 0.066:
			_redraw_accum = 0.0
			queue_redraw()

func _draw() -> void:
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)
	var arrow_pulse: float = fmod(_time * 3.0, 1.0)
	var cyan := Color(0.25, 0.95, 1.0, 0.95)
	var gold := Color(1.0, 0.85, 0.35, 0.95)

	# 1. Trụ đỡ cơ khí công nghệ cao (Support Column)
	draw_rect(Rect2(-8.0, 0.0, 16.0, 42.0), Color(0.12, 0.20, 0.28, 0.96), true)
	draw_rect(Rect2(-8.0, 0.0, 16.0, 42.0), cyan, false, 1.5)
	draw_circle(Vector2(0.0, 42.0), 12.0, Color(0.10, 0.16, 0.22, 0.98))
	draw_circle(Vector2(0.0, 42.0), 12.0, gold, false, 2.0)

	# 2. Khung Bảng Hologram Chỉ Dẫn (Main Holographic Board + Soft Glow & Sweep Flare)
	var bw: float = 260.0
	var bh: float = 64.0
	var bx: float = -bw * 0.5
	var by: float = -bh - 10.0
	VFX_ART.draw_soft_light(self, Vector2(0.0, by + bh * 0.5), Vector2(bw * 1.32, bh * 2.1), cyan, 0.24 * pulse)
	draw_rect(Rect2(bx, by, bw, bh), Color(0.04, 0.12, 0.22, 0.88), true)
	draw_rect(Rect2(bx, by, bw, bh), cyan, false, 2.0)
	var scan_x := lerpf(bx + 18.0, bx + bw - 18.0, fposmod(_time * 0.55, 1.0))
	VFX_ART.draw_optical_flare(self, Vector2(scan_x, by), Vector2(64.0, 14.0), 0.0, cyan, 0.65 * pulse)
	VFX_ART.draw_optical_flare(self, Vector2(0.0, by + bh), Vector2(140.0, 16.0), 0.0, gold, 0.42 * pulse)

	# Góc viền công nghệ
	var cw: float = 8.0
	draw_rect(Rect2(bx, by, cw, cw), gold, true)
	draw_rect(Rect2(bx + bw - cw, by, cw, cw), gold, true)
	draw_rect(Rect2(bx, by + bh - cw, cw, cw), gold, true)
	draw_rect(Rect2(bx + bw - cw, by + bh - cw, cw, cw), gold, true)

	# 3. Mũi tên chỉ hướng sang trái (Pointing ➜ Left to R05)
	var arrow_x: float = bx + 28.0 - arrow_pulse * 10.0
	var arrow_y: float = by + bh * 0.5
	VFX_ART.draw_optical_flare(self, Vector2(arrow_x + 12.0, arrow_y), Vector2(56.0, 26.0), 0.0, gold, 0.68 * pulse)
	var arr_pts := PackedVector2Array([
		Vector2(arrow_x, arrow_y),
		Vector2(arrow_x + 14.0, arrow_y - 10.0),
		Vector2(arrow_x + 14.0, arrow_y - 4.0),
		Vector2(arrow_x + 28.0, arrow_y - 4.0),
		Vector2(arrow_x + 28.0, arrow_y + 4.0),
		Vector2(arrow_x + 14.0, arrow_y + 4.0),
		Vector2(arrow_x + 14.0, arrow_y + 10.0)
	])
	draw_colored_polygon(arr_pts, gold)
	draw_polyline(arr_pts, Color.WHITE, 1.5)

	# 4. Chữ hiển thị chỉ đường
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			Vector2(bx + 48.0, by + 24.0),
			"🔭 SKY VIEWS · LỐI SANG R05",
			HORIZONTAL_ALIGNMENT_LEFT,
			bw - 55.0,
			13,
			Color(1.0, 0.90, 0.40, 0.98)
		)
		draw_string(
			font,
			Vector2(bx + 48.0, by + 44.0),
			"Sảnh Thoát Skyline · Toàn cảnh Hà Nội",
			HORIZONTAL_ALIGNMENT_LEFT,
			bw - 55.0,
			10,
			Color(0.45, 0.95, 1.0, 0.85 * pulse)
		)

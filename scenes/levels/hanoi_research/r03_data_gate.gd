@tool
extends StaticBody2D

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

## Cổng Khóa Keycard Viện Nghiên Cứu (R03 Keycard Vault Gate)
## Hiển thị 3 biểu tượng Pixel Art Keycard (1: Đỏ, 2: Xanh, 3: Vàng).
## Người chơi nhặt được Keycard nào thì đúng vị trí Keycard đó trên cổng sẽ sáng rực lên!

const VFX_STYLE := preload("res://assets/vfx/world/polished_world.tres")
const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const CLEARANCE_LIFE := 0.44

const TEX_KEYCARD_RED: Texture2D = preload("res://assets/items/keycards/keycard_red.png")
const TEX_KEYCARD_BLUE: Texture2D = preload("res://assets/items/keycards/keycard_blue.png")
const TEX_KEYCARD_YELLOW: Texture2D = preload("res://assets/items/keycards/keycard_yellow.png")

@export var size := Vector2(56.0, 240.0):
	set(value):
		size = Vector2(maxf(value.x, 16.0), maxf(value.y, 32.0))
		if is_node_ready():
			_refresh_collision()
		queue_redraw()

@export var gate_height := 240.0:
	set(value):
		gate_height = maxf(value, 32.0)
		size = Vector2(size.x, gate_height)

@export var boss_id := "r03_all_terminals"
@export var gate_title := "CỔNG KHÓA KEYCARD R03"

var opened: bool = false
var _time: float = 0.0
var _anim_state: int = 0 # 0: chờ, 1: thẻ từ bay nhập cửa, 2: cửa trượt lên, 3: đã mở xong
var _slide_offset: float = 0.0
var _socket_docked: Array[bool] = [false, false, false]
var _fragments: Array[Dictionary] = []
var _col_shape: CollisionShape2D = null
var _player_ref: Node2D = null
var _idle_poll := 0.0
var _redraw_accum := 0.0
var _clearance_age := CLEARANCE_LIFE
var _r03_feedback := false
var _socket_flash_at := PackedFloat32Array([-10.0, -10.0, -10.0])
@onready var _release_glow := PARTICLES.soft_texture()

static func _get_card_tex(slot_idx: int) -> Texture2D:
	match slot_idx:
		0:
			return TEX_KEYCARD_RED
		1:
			return TEX_KEYCARD_BLUE
		_:
			return TEX_KEYCARD_YELLOW

static func _get_card_color(slot_idx: int) -> Color:
	match slot_idx:
		0:
			return Color(1.0, 0.28, 0.36, 1.0) # Đỏ (Trạm 1)
		1:
			return Color(0.20, 0.76, 1.0, 1.0) # Xanh (Trạm 2)
		_:
			return Color(1.0, 0.84, 0.20, 1.0) # Vàng (Trạm 3)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hide_legacy_boss_gate_nodes()
	_setup_nodes()
	_refresh_collision()
	if Engine.is_editor_hint():
		queue_redraw()
		return
	var room := get_parent().get_parent()
	_r03_feedback = name == &"R03_LockedGate_ToR04" and room != null \
		and "room_id" in room and room.room_id == "Hanoi_R03"
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		_sync_collected_keycards()
		var already_open: bool = bool(gm.get_meta("r03_data_gate_opened", false))
		if already_open:
			_open_instant()
			return
	set_process(true)

func _hide_legacy_boss_gate_nodes() -> void:
	# Ẩn các node mặc định của prefab boss_gate.tscn ("CỔNG BOSS", Visuals) để không đè lên biểu tượng Keycard
	for child_name in ["GateLabel", "Visuals"]:
		var node := get_node_or_null(child_name)
		if node != null and node is CanvasItem:
			(node as CanvasItem).visible = false

func _setup_nodes() -> void:
	_col_shape = get_node_or_null("CollisionShape2D")
	if _col_shape == null:
		_col_shape = CollisionShape2D.new()
		_col_shape.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = size
		_col_shape.shape = rect
		add_child(_col_shape)

func _refresh_collision() -> void:
	if _col_shape != null and _col_shape.shape is RectangleShape2D:
		(_col_shape.shape as RectangleShape2D).size = size

func _sync_collected_keycards() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return
	for i in range(3):
		_socket_docked[i] = bool(gm.get_meta("r03_term_%d" % (i + 1), false))

func _all_terminals_active() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return false
	for i in range(1, 4):
		if not bool(gm.get_meta("r03_term_%d" % i, false)):
			return false
	return true

func _count_active_terminals() -> int:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return 0
	var count := 0
	for i in range(1, 4):
		if bool(gm.get_meta("r03_term_%d" % i, false)):
			count += 1
	return count

func _open_instant() -> void:
	opened = true
	_anim_state = 3
	_slide_offset = size.y + 20.0
	_socket_docked = [true, true, true]
	if is_instance_valid(_col_shape):
		_col_shape.set_deferred("disabled", true)
	set_process(false)
	queue_redraw.call_deferred()

func _process(dt: float) -> void:
	_time += dt
	if Engine.is_editor_hint():
		return

	if _anim_state == 0:
		_idle_poll += dt
		if _idle_poll >= 0.10:
			_idle_poll = 0.0
			# Cập nhật đúng vị trí từng Keycard đã nhặt (1: Đỏ, 2: Xanh, 3: Vàng)
			_sync_collected_keycards()
			# Khi đã nhặt đủ cả 3 Keycard và Sam tới gần cổng thì kích hoạt mở cổng
			if not is_instance_valid(_player_ref):
				_player_ref = get_tree().get_first_node_in_group("player") as Node2D
			if is_instance_valid(_player_ref) and _all_terminals_active():
				if global_position.distance_squared_to(_player_ref.global_position) <= 240.0 * 240.0:
					_start_insert_animation(_player_ref)
		_redraw_accum += dt
		if _redraw_accum >= 0.066:
			_redraw_accum = 0.0
			queue_redraw()
		return

	elif _anim_state == 1:
		_update_fragments(dt)

	elif _anim_state == 2:
		# Cửa trượt nâng lên trên với tốc độ mượt mà
		var target_slide: float = size.y + 24.0
		_slide_offset = move_toward(_slide_offset, target_slide, dt * 175.0)
		if _slide_offset >= target_slide:
			_anim_state = 3
			opened = true
			if is_instance_valid(_col_shape):
				_col_shape.set_deferred("disabled", true)
			var gm := get_node_or_null("/root/GameManager")
			if gm != null:
				gm.set_meta("r03_data_gate_opened", true)
				if gm.get("defeated_bosses") is Dictionary:
					gm.get("defeated_bosses")[boss_id] = true
				if gm.has_signal("notice"):
					gm.emit_signal("notice", "🔓 CỔNG KHÓA ĐÃ XÁC THỰC ĐỦ 3 KEYCARD! Lối lên R04 đã mở!")
			if _r03_feedback:
				_clearance_age = 0.0
			else:
				set_process(false)

	elif _anim_state == 3 and _passage_is_clear() and not get_tree().paused:
		_clearance_age = minf(_clearance_age + dt, CLEARANCE_LIFE)
		if _clearance_age >= CLEARANCE_LIFE:
			set_process(false)

	queue_redraw()

func _start_insert_animation(player: Node2D) -> void:
	_anim_state = 1
	_fragments.clear()
	var sam_local := to_local(player.global_position + Vector2(0.0, -32.0))
	var socket_ys := [-65.0, 0.0, 65.0]

	for i in range(3):
		_fragments.append({
			"start": sam_local,
			"target": Vector2(0.0, socket_ys[i]),
			"current": sam_local,
			"delay": float(i) * 0.35,
			"timer": 0.0,
			"duration": 0.65,
			"docked": false,
			"index": i,
			"color": _get_card_color(i),
			"tex": _get_card_tex(i)
		})

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_signal("notice"):
		gm.emit_signal("notice", "✨ ĐÃ XÁC THỰC 3 KEYCARD (ĐỎ · XANH · VÀNG) TRÊN CỔNG KHÓA!")

func _update_fragments(dt: float) -> void:
	var all_docked: bool = true
	var gm := get_node_or_null("/root/GameManager")

	for frag in _fragments:
		if frag["docked"]:
			continue
		frag["timer"] += dt
		if frag["timer"] < frag["delay"]:
			all_docked = false
			continue
		var t: float = clampf((frag["timer"] - frag["delay"]) / frag["duration"], 0.0, 1.0)
		var s: Vector2 = frag["start"]
		var e: Vector2 = frag["target"]
		var mid := (s + e) * 0.5 + Vector2(-40.0, -70.0)
		var p := (1.0 - t) * (1.0 - t) * s + 2.0 * (1.0 - t) * t * mid + t * t * e
		frag["current"] = p

		if t >= 1.0:
			frag["docked"] = true
			var idx: int = frag["index"]
			_socket_docked[idx] = true
			_socket_flash_at[idx] = _time
			if get_parent() != null:
				VFX_ART.spawn_spark_burst(get_parent(), to_global(frag["target"] as Vector2), Vector2.LEFT, 14, frag["color"] as Color, 0.95)
			if gm != null and gm.has_method("play_sfx"):
				gm.call("play_sfx", "terminal_activate", 0.04)
				gm.call("play_sfx", "data_tick", 0.05)
		else:
			all_docked = false

	if all_docked:
		_anim_state = 2
		load("res://scenes/vfx/event_vfx.gd").spawn(get_parent(),global_position,"door",size)
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "gate_open", 0.04)

func _draw_gate_release(half: Vector2, gain: float) -> void:
	var travel := clampf(_slide_offset / (size.y + 24.0), 0.0, 1.0)
	var light := Color("#89e3de")
	var floor_edge := Vector2(0.0, half.y)
	var opening := minf(_slide_offset, 64.0)
	var visibility := smoothstep(0.0, 13.0, _slide_offset) * (1.0 - smoothstep(0.55, 0.97, travel))
	var slit := Rect2(-half.x + 3.0, half.y - opening, size.x - 6.0, opening)
	draw_texture_rect(_release_glow, slit, false, Color(light, gain * visibility * 0.66))
	var spread := Vector2(size.x + 2.0 * opening, 14.0 + opening * 0.30)
	draw_texture_rect(_release_glow, Rect2(floor_edge - Vector2(spread.x * 0.5, spread.y * 0.55), spread),
		false, Color(light, gain * visibility * 0.81))
	var rim := Vector2(0.0, half.y - _slide_offset)
	var rim_tint := light.lerp(Color.WHITE, 0.55)
	draw_polyline_colors(PackedVector2Array([rim - Vector2(half.x - 3.0, 0), rim, rim + Vector2(half.x - 3.0, 0)]),
		PackedColorArray([Color(light, 0.0), Color(rim_tint, gain * visibility), Color(light, 0.0)]), 2.2, true)

	# Short, staggered streaks at the fixed guides fall as the slab rises.
	for side in [-1.0, 1.0]:
		for index in 4:
			var age := clampf((travel - float(index) * 0.075) / 0.48, 0.0, 1.0)
			var alpha := smoothstep(0.0, 0.13, age) * (1.0 - smoothstep(0.34, 1.0, age))
			var x: float = side * (half.x + 3.0 + age * (5.0 + float(index % 2) * 6.0))
			var y := -half.y + 16.0 + float(index) * 39.0 + age * age * 48.0
			var dust := Vector2(12.0 + age * 15.0, 19.0 + age * 19.0)
			draw_texture_rect(_release_glow, Rect2(Vector2(x, y) - dust * 0.5, dust),
				false, Color(0.70, 0.77, 0.78, alpha * gain * 0.48))
			draw_line(Vector2(x, y), Vector2(x + side * 2.0, y + 4.0 + age * 6.0),
				Color(light, alpha * gain * 0.52), 1.2, true)


func _passage_is_clear() -> bool:
	return is_instance_valid(_col_shape) and _col_shape.disabled


func _draw_passage_state(half: Vector2) -> void:
	var floor_y := half.y - 15.0
	var passable := _passage_is_clear()
	var outline := Color(0.02, 0.08, 0.13, 0.94)
	var signal_ink := Color("#c1f1e9") if passable else Color("#dedbe1")
	# The crossbar stays fixed over the threshold throughout physical door travel.
	if not passable:
		var band := Rect2(-half.x - 11.0, floor_y - 7.0, size.x + 22.0, 14.0)
		draw_rect(band, outline)
		var end_x := half.x + 7.0
		draw_line(Vector2(-end_x, floor_y), Vector2(end_x, floor_y), signal_ink, 2.0, true)
		for i in range(5):
			var x := lerpf(-half.x, half.x, float(i) / 4.0)
			draw_line(Vector2(x - 3.0, floor_y + 5.0), Vector2(x + 3.0, floor_y - 5.0),
				signal_ink, 1.7, true)
		return
	# Open brackets flank a directional tread. The shape remains on restored gates.
	for side in [-1.0, 1.0]:
		var corner := Vector2(side * (half.x + 7.0), floor_y + 5.0)
		draw_polyline(PackedVector2Array([corner + Vector2.UP * 16.0, corner,
			corner - Vector2(side * 11.0, 0)]), signal_ink, 2.1, true)
	for x in [-12.0, 2.0, 16.0]:
		draw_polyline(PackedVector2Array([Vector2(x - 4.0, floor_y - 3.0),
			Vector2(x + 1.0, floor_y + 1.0), Vector2(x - 4.0, floor_y + 5.0)]),
			Color(signal_ink, 0.76), 1.7, true)
	if _clearance_age < CLEARANCE_LIFE and VFX_STYLE.door_gain > 0.0:
		var phase := _clearance_age / CLEARANCE_LIFE
		var pulse := 1.0 - smoothstep(0.12, 1.0, phase)
		var spread := Vector2(lerpf(size.x, size.x * 2.25, phase), 23.0)
		draw_texture_rect(_release_glow, Rect2(Vector2(0, floor_y + 7.0) - spread * 0.5, spread),
			false, Color(signal_ink, pulse * VFX_STYLE.door_gain * 0.76))


func _draw() -> void:
	var half := size * 0.5
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)
	var cyan := Color(0.28, 0.92, 1.0, 0.95)
	var emerald := Color(0.35, 1.0, 0.72, 0.95)

	# 1. Khung cơ khí cố định hai bên (Fixed Left & Right Heavy Pillar Guides)
	var guide_w: float = 8.0
	var frame_h: float = size.y + 16.0
	SURFACE_ART.plate(self, Rect2(-half.x - guide_w, -half.y - 8.0, guide_w, frame_h), Color(0.08, 0.12, 0.18, 0.98))
	SURFACE_ART.plate(self, Rect2(half.x, -half.y - 8.0, guide_w, frame_h), Color(0.08, 0.12, 0.18, 0.98))

	# Đỉnh trượt thủy lực (Top Hydraulic Box)
	SURFACE_ART.plate(self, Rect2(-half.x - guide_w - 4.0, -half.y - 24.0, size.x + guide_w * 2.0 + 8.0, 18.0), Color(0.12, 0.18, 0.28, 0.98))

	# 2. Cánh Cửa Thật Bọc Giáp (Sliding Heavy Armored Vault Door)
	var door_y: float = -half.y - _slide_offset
	var door_rect := Rect2(-half.x, door_y, size.x, size.y)

	SURFACE_ART.plate(self, door_rect, Color(0.07, 0.13, 0.22, 0.98))

	# Các nan thép gia cường ngang
	for i in range(5):
		var rib_y: float = door_y + 20.0 + float(i) * 44.0
		SURFACE_ART.plate(self, Rect2(-half.x + 3.0, rib_y, size.x - 6.0, 6.0), Color(0.21, 0.28, 0.39))

	# Dải mạch nối dọc 3 khe Keycard
	draw_line(Vector2(0.0, door_y + 16.0), Vector2(0.0, door_y + size.y - 16.0), Color(0.25, 0.88, 1.0, 0.38 * pulse), 2.5)

	# 3. Ba Khe Cắm Biểu Tượng Pixel Art Keycard (0: Đỏ, 1: Xanh, 2: Vàng)
	var socket_local_ys := [size.y * 0.22, size.y * 0.50, size.y * 0.78]
	var card_w: float = 36.0
	var card_h: float = 24.0
	var slot_w: float = 42.0
	var slot_h: float = 30.0

	for i in range(3):
		var sy: float = door_y + socket_local_ys[i]
		var is_lit: bool = _socket_docked[i]
		var card_col := _get_card_color(i)
		var dock_flash := 1.0 - smoothstep(0.0, 0.28, _time - _socket_flash_at[i])
		var card_tex := _get_card_tex(i)
		var slot_rect := Rect2(-slot_w * 0.5, sy - slot_h * 0.5, slot_w, slot_h)
		var card_rect := Rect2(-card_w * 0.5, sy - card_h * 0.5, card_w, card_h)

		# Hốc cắm thẻ trên thân cửa
		SURFACE_ART.plate(self, slot_rect, Color(0.03, 0.06, 0.11, 0.98))

		if is_lit:
			# Vị trí Keycard đã nhặt: Hào quang ánh sáng mềm + vòng EMP xác thực khi vừa gắn thẻ!
			VFX_ART.draw_soft_light(self, Vector2(0.0, sy), Vector2(88.0, 88.0) * (0.92 + 0.08 * pulse), card_col, 0.42 * pulse)
			draw_rect(slot_rect.grow(2.0), Color(card_col.r, card_col.g, card_col.b, 0.48 * pulse), false, 2.0)
			draw_rect(slot_rect, card_col, false, 2.0)
			if card_tex != null:
				draw_texture_rect(card_tex, card_rect, false, Color(1.0, 1.0, 1.0, 1.0))
			VFX_ART.draw_optical_flare(self, Vector2(-slot_w * 0.5 - 4.0, sy), Vector2(18.0, 10.0), PI * 0.5, card_col, 0.85)
			VFX_ART.draw_optical_flare(self, Vector2(slot_w * 0.5 + 4.0, sy), Vector2(18.0, 10.0), PI * 0.5, card_col, 0.85)
			if dock_flash > 0.0 and VFX_STYLE.door_gain > 0.0:
				var ring_r := lerpf(18.0, 56.0, 1.0 - dock_flash)
				VFX_ART.draw_emp_ring(self, Vector2(0.0, sy), ring_r, (1.0 - dock_flash) * 2.5, card_col.lightened(0.35), dock_flash * VFX_STYLE.door_gain * 0.92)
				VFX_ART.draw_parry_star(self, Vector2(0.0, sy), lerpf(42.0, 88.0, 1.0 - dock_flash), 0.15, card_col.lightened(0.55), dock_flash * VFX_STYLE.door_gain * 0.90)
				VFX_ART.draw_optical_flare(self, Vector2(0.0, sy), Vector2(115.0, 30.0), 0.0, card_col.lightened(0.3), dock_flash * VFX_STYLE.door_gain)
		else:
			# Vị trí Keycard chưa nhặt: Tối mờ (Silhouette chờ kích hoạt)
			var dim_border := Color(card_col.r * 0.55, card_col.g * 0.55, card_col.b * 0.55, 0.48)
			draw_rect(slot_rect, dim_border, false, 1.5)
			if card_tex != null:
				draw_texture_rect(card_tex, card_rect, false, Color(0.22, 0.26, 0.34, 0.45))

	# 4. Vẽ hiệu ứng Keycard bay vào ổ khóa khi Sam tới gần cửa với đủ 3 thẻ
	if _anim_state == 2 and _slide_offset > 0.0 and VFX_STYLE.door_gain > 0.0:
		_draw_gate_release(half, VFX_STYLE.door_gain)
	if _r03_feedback:
		_draw_passage_state(half)
	if _anim_state == 1:
		for frag in _fragments:
			if frag["docked"]:
				continue
			if frag["timer"] < frag["delay"]:
				continue
			var cur: Vector2 = frag["current"]
			var st: Vector2 = frag["start"]
			var col: Color = frag["color"]
			var ftex: Texture2D = frag["tex"]
			var tail_pt := cur.lerp(st, 0.35)
			VFX_ART.draw_energy_beam(self, tail_pt, cur, 14.0, col, 0.78)
			VFX_ART.draw_soft_light(self, cur, Vector2(64.0, 64.0), col, 0.52)
			VFX_ART.draw_parry_star(self, cur, 48.0, _time * 4.0, col.lightened(0.45), 0.72)
			if ftex != null:
				draw_texture_rect(ftex, Rect2(cur.x - 18.0, cur.y - 12.0, 36.0, 24.0), false)

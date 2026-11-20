@tool
extends Area2D
class_name WaterHazardZone

enum WaterType {
	SHALLOW_WATER,      # Slows Sam 30%, stuns machine enemies 2s every 3s
	WATERFALL,          # Soft wall for enemies (stun 2s, deflect bullets), Sam IP67 walks through freely
	DEEP_CHASM,         # Falls in = -1 HP and respawn to nearest edge
	SURGING_TIDE,       # 20s cycle: rises 8s, recedes 12s (Boss arena)
	MURKY_LETHAL_CHASM  # Murky rising/falling water with popping bubbles; falling in = instant death
}

@export var water_type: WaterType = WaterType.SHALLOW_WATER
@export var flow_speed: float = 0.0 # positive = right, negative = left (48 px/s = 1 tile/s)
@export var zone_size: Vector2 = Vector2(200.0, 48.0)
@export var safe_respawn_point: Vector2 = Vector2.ZERO
@export var tide_cycle: float = 20.0
@export var tide_rise_duration: float = 8.0

var tide_timer: float = 0.0
var tide_height: float = 0.0
var is_tide_high: bool = false
var machine_stun_timer: float = 0.0
var _wave_t: float = 0.0
var _redraw_accum: float = 0.0
var _ip67_notice_shown: bool = false

@onready var col_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	add_to_group("water_zones")
	collision_layer = 16
	collision_mask = 6
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	area_entered.connect(_on_area_entered)

	if water_type == WaterType.SHALLOW_WATER or water_type == WaterType.SURGING_TIDE or water_type == WaterType.MURKY_LETHAL_CHASM:
		z_index = 8
	if col_shape and col_shape.shape is RectangleShape2D:
		col_shape.shape.size = zone_size
		col_shape.position = Vector2(zone_size.x * 0.5, zone_size.y * 0.5)
	queue_redraw()

func _physics_process(delta: float) -> void:
	_wave_t += delta
	if Engine.is_editor_hint():
		queue_redraw()
		return
	var bodies = get_overlapping_bodies()

	# Machine enemy periodic stun in shallow water (stun 2s every 3s)
	machine_stun_timer += delta
	var should_stun_pulse = false
	if machine_stun_timer >= 3.0:
		machine_stun_timer = 0.0
		should_stun_pulse = true

	# Handle Surging Tide (customizable cycle & rise duration)
	if water_type == WaterType.SURGING_TIDE:
		tide_timer += delta
		if tide_timer >= tide_cycle:
			tide_timer = 0.0
		var rise_speed := zone_size.y / maxf(0.5, tide_rise_duration)
		var fall_speed := zone_size.y / maxf(0.5, tide_cycle - tide_rise_duration)
		if tide_timer <= tide_rise_duration:
			is_tide_high = true
			tide_height = move_toward(tide_height, zone_size.y, delta * rise_speed)
		else:
			is_tide_high = false
			tide_height = move_toward(tide_height, 0.0, delta * fall_speed)
	elif water_type == WaterType.MURKY_LETHAL_CHASM:
		# Giữ mực nước ổn định (chỉ lăn tăn nhẹ nhàng, không dâng hạ lộ đáy/nền)
		tide_height = zone_size.y * 0.88 + sin(_wave_t * 1.6) * 1.5

	for b in bodies:
		if not is_instance_valid(b): continue

		# Murky lethal chasm check (falls in = instant death)
		if water_type == WaterType.MURKY_LETHAL_CHASM and b.is_in_group("player"):
			_handle_murky_lethal_fall(b)
			continue

		# Deep chasm check
		if water_type == WaterType.DEEP_CHASM and b.is_in_group("player"):
			_handle_deep_chasm_fall(b)
			continue

		# Water effects on Sam (IP67)
		if b.is_in_group("player"):
			if water_type == WaterType.SHALLOW_WATER or (water_type == WaterType.SURGING_TIDE and tide_height > 10.0):
				if water_type == WaterType.SHALLOW_WATER and not _ip67_notice_shown:
					_ip67_notice_shown = true
					var gm := get_node_or_null("/root/GameManager")
					if gm:
						gm.notice.emit("💧 Nước chảy xiết IP67: Không mất máu — nhưng Sam di chuyển chậm lại!")
				if b.has_method("apply_water_slow"):
					b.apply_water_slow(0.38, 0.78)
				else:
					b.velocity.x *= 0.38
				if flow_speed != 0.0:
					b.velocity.x += flow_speed
			# Waterfall: Sam is IP67 safe, show small water splash particles

		# Water effects on Machine Enemies
		elif b.is_in_group("enemies"):
			if water_type == WaterType.WATERFALL:
				# Waterfall instantly stuns machine enemies on contact
				if b.has_method("apply_electric_stun"):
					b.apply_electric_stun(2.0)
			elif water_type == WaterType.SHALLOW_WATER or (water_type == WaterType.SURGING_TIDE and is_tide_high):
				if should_stun_pulse:
					if b.has_method("apply_electric_stun"):
						b.apply_electric_stun(2.0)

	_redraw_accum += delta
	var redraw_interval := 0.066 if OS.has_feature("web") else 0.033
	if _redraw_accum >= redraw_interval:
		_redraw_accum = 0.0
		queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemies"):
		if water_type == WaterType.WATERFALL:
			if body.has_method("apply_electric_stun"):
				body.apply_electric_stun(2.0)
		elif water_type == WaterType.SHALLOW_WATER:
			if body.has_method("apply_electric_stun"):
				body.apply_electric_stun(2.0)

func _on_body_exited(_body: Node2D) -> void:
	pass

func _on_area_entered(area: Area2D) -> void:
	# Deflect / extinguish enemy cannon bullets entering waterfall
	if water_type == WaterType.WATERFALL:
		if area.is_in_group("enemy_bullets"):
			if area.has_method("deflect_by_water"):
				area.deflect_by_water()
			else:
				area.queue_free()

func _handle_deep_chasm_fall(player: CharacterBody2D) -> void:
	if player.has_method("take_hazard_damage"):
		player.take_hazard_damage(1)
	elif player.has_method("take_hit"):
		player.take_hit(1.0, Vector2.UP)
	elif player.has_method("take_damage"):
		player.take_damage(1)

	var target_respawn := safe_respawn_point
	var ledges := get_tree().get_nodes_in_group("pillar_safe_ledges")
	var best_d := 1e9
	for ledge in ledges:
		if not (ledge is Node2D) or not is_instance_valid(ledge):
			continue
		var d := player.global_position.distance_to((ledge as Node2D).global_position)
		if d < best_d:
			best_d = d
			target_respawn = (ledge as Node2D).global_position + Vector2(0.0, -18.0)

	if target_respawn == Vector2.ZERO:
		target_respawn = global_position + Vector2(-40.0, -40.0)
	player.global_position = target_respawn
	player.velocity = Vector2.ZERO
	if "reset_physics_interpolation" in player:
		player.reset_physics_interpolation()

func _handle_murky_lethal_fall(player: CharacterBody2D) -> void:
	if bool(player.get("is_dead")):
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		gm.notice.emit("☠️ Sam rơi xuống hố nước đục sủi bọt độc hại dưới đáy khoang bảo trì!")
	if player.has_method("die"):
		player.call("die")
	elif player.has_method("take_damage"):
		player.call("take_damage", 999)

func _draw() -> void:
	var rect = Rect2(Vector2.ZERO, zone_size)
	match water_type:
		WaterType.SHALLOW_WATER:
			# Nước dâng sóng sánh rõ rệt ở vùng bậc IP67 (dập dềnh theo nhịp sóng biển)
			var rise_level: float = 7.0 + sin(_wave_t * 1.9) * 3.5
			var poly := PackedVector2Array()
			var segs: int = maxi(12, int(zone_size.x / 14.0))
			for i in range(segs + 1):
				var wx: float = zone_size.x * float(i) / float(segs)
				var wave_y: float = rise_level + sin(_wave_t * 4.2 + wx * 0.055) * 3.2 + cos(_wave_t * 2.6 - wx * 0.03) * 1.6
				wave_y = clampf(wave_y, 1.0, zone_size.y * 0.55)
				poly.append(Vector2(wx, wave_y))
			poly.append(Vector2(zone_size.x, zone_size.y))
			poly.append(Vector2(0.0, zone_size.y))
			draw_colored_polygon(poly, Color(0.10, 0.46, 0.78, 0.52))
			# Lớp sóng thứ 2 sâu hơn ở đáy
			var inner_poly := PackedVector2Array()
			for i in range(segs + 1):
				var wx2: float = zone_size.x * float(i) / float(segs)
				var wy2: float = rise_level + 10.0 + sin(_wave_t * 3.1 - wx2 * 0.045) * 2.4
				wy2 = clampf(wy2, 4.0, zone_size.y - 2.0)
				inner_poly.append(Vector2(wx2, wy2))
			inner_poly.append(Vector2(zone_size.x, zone_size.y))
			inner_poly.append(Vector2(0.0, zone_size.y))
			draw_colored_polygon(inner_poly, Color(0.06, 0.30, 0.56, 0.42))
			# Viền bọt sóng sáng lấp lánh trên mặt nước
			var crest := PackedVector2Array()
			for i in range(segs + 1):
				crest.append(poly[i])
			draw_polyline(crest, Color(0.62, 0.94, 1.0, 0.92), 2.6, true)
			# Gợn sóng & vệt dòng chảy xiết cuộn ngang mạnh
			for j in range(7):
				var rx: float = fmod(float(j) * 44.0 + _wave_t * 68.0, maxf(24.0, zone_size.x - 16.0)) + 8.0
				var ry: float = rise_level + 10.0 + float(j % 3) * 9.0
				draw_line(Vector2(rx, ry), Vector2(rx + 24.0, ry), Color(0.80, 0.98, 1.0, 0.68), 1.8)
				draw_circle(Vector2(fmod(rx * 1.3 + _wave_t * 28.0, zone_size.x), zone_size.y - 6.0 - fmod(_wave_t * 22.0 + float(j) * 9.0, maxf(10.0, zone_size.y - 12.0))), 2.2, Color(0.84, 0.98, 1.0, 0.72))
			# Hiệu ứng ngập nước quanh chân Sam & Neo khi lội qua vùng nước
			if not Engine.is_editor_hint() and is_inside_tree():
				for b in get_overlapping_bodies():
					if not is_instance_valid(b) or not (b is Node2D):
						continue
					if not (b.is_in_group("player") or b.is_in_group("neo_companion")):
						continue
					var lx: float = clampf(to_local((b as Node2D).global_position).x, 12.0, zone_size.x - 12.0)
					var ripple_w: float = 16.0 + sin(_wave_t * 9.0 + lx * 0.1) * 3.5
					var water_y: float = rise_level + 6.0
					draw_arc(Vector2(lx, water_y), ripple_w, 0.0, PI, 14, Color(0.88, 0.99, 1.0, 0.88), 2.2, true)
					draw_line(Vector2(lx - ripple_w * 0.85, water_y - 2.0), Vector2(lx + ripple_w * 0.85, water_y - 2.0), Color(0.75, 0.96, 1.0, 0.85), 2.0)
					var spd: float = absf((b as CharacterBody2D).velocity.x) if (b is CharacterBody2D) else 0.0
					if spd > 10.0:
						for sp_i in range(4):
							var ang: float = -PI * (0.2 + 0.2 * float(sp_i))
							var sp_t: float = fmod(_wave_t * 3.6 + float(sp_i) * 0.25, 1.0)
							var sp_pos := Vector2(lx + cos(ang) * (10.0 + sp_t * 14.0), water_y - sin(sp_t * PI) * 12.0)
							draw_circle(sp_pos, 2.0, Color(0.92, 0.99, 1.0, (1.0 - sp_t) * 0.9))
		WaterType.WATERFALL:
			draw_rect(rect, Color(0.25, 0.65, 0.95, 0.45), true)
			# Flowing vertical streams
			for x in range(6, int(zone_size.x), 16):
				draw_line(Vector2(x, 0), Vector2(x, zone_size.y), Color(0.8, 0.95, 1.0, 0.7), 2.0)
		WaterType.DEEP_CHASM:
			draw_rect(rect, Color(0.02, 0.1, 0.2, 0.8), true)
			draw_line(Vector2(0, 0), Vector2(zone_size.x, 0), Color(0.15, 0.4, 0.6, 0.7), 2.0)
		WaterType.SURGING_TIDE:
			# Nước dâng cống rãnh Sông Hàn dâng trào rõ nét, sống động theo chu kỳ
			var cur_th: float = maxf(8.0, tide_height)
			var base_y: float = zone_size.y - cur_th
			var segs: int = maxi(14, int(zone_size.x / 8.0))

			# 1. Khối nước sâu ở đáy (xanh lam ngọc đậm)
			var tide_poly := PackedVector2Array()
			var crest_pts := PackedVector2Array()
			for i in range(segs + 1):
				var wx: float = zone_size.x * float(i) / float(segs)
				var wy: float = base_y + sin(_wave_t * 4.5 + wx * 0.085) * 4.2 + cos(_wave_t * 2.8 - wx * 0.04) * 2.2
				wy = clampf(wy, 2.0, zone_size.y - 2.0)
				tide_poly.append(Vector2(wx, wy))
				crest_pts.append(Vector2(wx, wy))
			tide_poly.append(Vector2(zone_size.x, zone_size.y))
			tide_poly.append(Vector2(0.0, zone_size.y))

			# Lớp nước nền sâu
			draw_colored_polygon(tide_poly, Color(0.04, 0.24, 0.44, 0.85))

			# 2. Lớp nước ngọc bích bề mặt phát sáng
			var mid_poly := PackedVector2Array()
			for i in range(segs + 1):
				var wx2: float = zone_size.x * float(i) / float(segs)
				var wy2: float = base_y + 6.0 + sin(_wave_t * 3.8 + wx2 * 0.06) * 3.0
				wy2 = clampf(wy2, 4.0, zone_size.y - 2.0)
				mid_poly.append(Vector2(wx2, wy2))
			mid_poly.append(Vector2(zone_size.x, zone_size.y))
			mid_poly.append(Vector2(0.0, zone_size.y))
			draw_colored_polygon(mid_poly, Color(0.10, 0.58, 0.82, 0.55))

			# 3. Dải bọt trắng xanh phát sáng mạnh trên đỉnh ngọn sóng
			draw_polyline(crest_pts, Color(0.72, 0.98, 1.0, 0.95), 3.5, true)
			draw_polyline(crest_pts, Color(0.95, 1.0, 1.0, 0.70), 1.5, true)

			# 4. Bọt nước dội vào 2 bên vách cột trụ (x = 0 và x = zone_size.x)
			var left_splash_y := base_y + sin(_wave_t * 6.0) * 5.0
			draw_arc(Vector2(4.0, left_splash_y), 9.0, -PI * 0.4, PI * 0.4, 8, Color(0.85, 0.98, 1.0, 0.85), 2.2)
			var right_splash_y := base_y + cos(_wave_t * 5.5) * 5.0
			draw_arc(Vector2(zone_size.x - 4.0, right_splash_y), 9.0, PI * 0.6, PI * 1.4, 8, Color(0.85, 0.98, 1.0, 0.85), 2.2)

			# 5. Bong bóng khí & hạt bọt cống dâng trào sủi tăm cuộn từ đáy lên
			for b_i in range(10):
				var bx := fmod(float(b_i) * 11.3 + sin(_wave_t * 2.0 + float(b_i)) * 6.0 + _wave_t * 18.0, maxf(10.0, zone_size.x - 6.0)) + 3.0
				var by := zone_size.y - fmod(_wave_t * (35.0 + float(b_i % 4) * 8.0) + float(b_i) * 16.0, maxf(4.0, cur_th))
				var b_radius := 1.8 + float(b_i % 3) * 0.8
				var b_alpha := clampf((zone_size.y - by) / maxf(1.0, cur_th), 0.2, 0.9)
				draw_circle(Vector2(bx, by), b_radius, Color(0.78, 0.96, 1.0, b_alpha * 0.75))
				draw_arc(Vector2(bx, by), b_radius, 0.0, TAU, 8, Color(0.95, 1.0, 1.0, b_alpha * 0.9), 1.0)
		WaterType.MURKY_LETHAL_CHASM:
			# Nước đục độc hại dưới đáy khoang bảo trì: giữ mực nước đầy ổn định, chỉ lăn tăn lượn sóng và nổ bong bóng để không bị lộ nền
			draw_rect(Rect2(0.0, 0.0, zone_size.x, zone_size.y), Color(0.05, 0.06, 0.10, 0.98), true)
			draw_line(Vector2(1.0, 0.0), Vector2(1.0, zone_size.y), Color(0.32, 0.38, 0.52, 0.85), 2.0)
			draw_line(Vector2(zone_size.x - 1.0, 0.0), Vector2(zone_size.x - 1.0, zone_size.y), Color(0.32, 0.38, 0.52, 0.85), 2.0)

			var cur_th := zone_size.y * 0.88 + sin(_wave_t * 1.6) * 1.5
			var base_y := zone_size.y - cur_th
			var segs: int = maxi(22, int(zone_size.x / 10.0))

			# 1. Khối nước đục sẫm màu ở đáy hố
			var sludge_poly := PackedVector2Array()
			var crest_pts := PackedVector2Array()
			for i in range(segs + 1):
				var wx: float = zone_size.x * float(i) / float(segs)
				var wy: float = base_y + sin(_wave_t * 3.0 + wx * 0.05) * 2.2 + cos(_wave_t * 2.0 - wx * 0.03) * 1.2
				wy = clampf(wy, 2.0, zone_size.y - 2.0)
				sludge_poly.append(Vector2(wx, wy))
				crest_pts.append(Vector2(wx, wy))
			sludge_poly.append(Vector2(zone_size.x, zone_size.y))
			sludge_poly.append(Vector2(0.0, zone_size.y))
			draw_colored_polygon(sludge_poly, Color(0.14, 0.19, 0.10, 0.96))

			# 2. Lớp bùn đục xanh rêu lăn tăn ở tầng giữa
			var mid_poly := PackedVector2Array()
			for i in range(segs + 1):
				var wx2: float = zone_size.x * float(i) / float(segs)
				var wy2: float = base_y + 7.0 + sin(_wave_t * 2.6 - wx2 * 0.045) * 2.0
				wy2 = clampf(wy2, 4.0, zone_size.y - 2.0)
				mid_poly.append(Vector2(wx2, wy2))
			mid_poly.append(Vector2(zone_size.x, zone_size.y))
			mid_poly.append(Vector2(0.0, zone_size.y))
			draw_colored_polygon(mid_poly, Color(0.26, 0.36, 0.16, 0.88))

			# 3. Váng bọt nước đục lăn tăn trên mặt sóng
			draw_polyline(crest_pts, Color(0.60, 0.78, 0.34, 0.94), 3.0, true)
			draw_polyline(crest_pts, Color(0.84, 0.96, 0.58, 0.65), 1.3, true)

			# 4. Cơ chế bong bóng khí nổi lên từ đáy và NỔ BONG BÓNG trên mặt nước
			for b_i in range(16):
				var seed_f := float(b_i) * 27.3
				var speed_f := 0.45 + float(b_i % 4) * 0.14
				var phase := fmod(_wave_t * speed_f + float(b_i) * 0.19, 1.0)
				var bx := fmod(seed_f + sin(_wave_t * 1.8 + float(b_i)) * 10.0, maxf(24.0, zone_size.x - 24.0)) + 12.0
				var surf_y := base_y + sin(_wave_t * 3.0 + bx * 0.05) * 2.2
				if phase < 0.76:
					# Bong bóng đang phình to nổi từ đáy lên mặt nước
					var u_rise := phase / 0.76
					var by := lerpf(zone_size.y - 4.0, surf_y + 3.0, u_rise)
					var br := lerpf(2.2, 6.4 + float(b_i % 3) * 1.2, u_rise)
					draw_circle(Vector2(bx, by), br, Color(0.45, 0.64, 0.24, 0.55))
					draw_arc(Vector2(bx, by), br, 0.0, TAU, 14, Color(0.76, 0.94, 0.46, 0.90), 1.4)
					draw_circle(Vector2(bx - br * 0.35, by - br * 0.35), br * 0.28, Color(0.95, 1.0, 0.80, 0.85))
				else:
					# NỔ BONG BÓNG trên mặt nước: vòng sóng vỡ toác + các hạt nước bắn tung tóe
					var u_pop := (phase - 0.76) / 0.24
					var fade_pop := 1.0 - u_pop
					var pop_r := lerpf(5.0, 16.0, u_pop)
					draw_arc(Vector2(bx, surf_y), pop_r, PI, TAU, 12, Color(0.82, 0.98, 0.52, 0.92 * fade_pop), 1.8)
					draw_arc(Vector2(bx, surf_y + 1.5), pop_r * 1.25, 0.0, TAU, 14, Color(0.58, 0.78, 0.32, 0.55 * fade_pop), 1.2)
					for sp_i in range(4):
						var ang := -PI * (0.18 + float(sp_i) * 0.21)
						var drop_pos := Vector2(bx + cos(ang) * (4.0 + u_pop * 14.0), surf_y + sin(ang) * (3.0 + u_pop * 12.0) + u_pop * u_pop * 8.0)
						draw_circle(drop_pos, 1.8 * fade_pop + 0.6, Color(0.86, 0.98, 0.56, 0.92 * fade_pop))

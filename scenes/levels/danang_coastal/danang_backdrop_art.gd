extends Node2D
class_name DanangBackdropArt

@export var zone_type: String = "R01" # "R01", "R02", "R03", "R04", "R05", "Secret"
@export var zone_rect: Rect2 = Rect2(0, 0, 1800, 720)

func _draw() -> void:
	# 1. FAR LAYER: Sky & Distant Sea & Skyline
	_draw_far_layer()
	# 2. MID LAYER: Dragon Bridge & Sun Wheel
	_draw_mid_layer()
	# 3. NEAR LAYER: Coastal details per zone
	_draw_near_layer()

func _draw_far_layer() -> void:
	# Deep twilight ocean gradient
	var top_color = Color(0.04, 0.08, 0.18, 1.0)
	var horizon_color = Color(0.12, 0.25, 0.45, 1.0)
	var sea_color = Color(0.06, 0.16, 0.32, 1.0)

	var h_y = zone_rect.position.y + zone_rect.size.y * 0.52
	# Sky
	draw_rect(Rect2(zone_rect.position.x, zone_rect.position.y, zone_rect.size.x, h_y - zone_rect.position.y), top_color, true)
	# Sea
	draw_rect(Rect2(zone_rect.position.x, h_y, zone_rect.size.x, zone_rect.position.y + zone_rect.size.y - h_y), sea_color, true)

	# Distant City Skyline (Da Nang skyscrapers)
	for i in range(16):
		var bx = zone_rect.position.x + float(i) * 110.0 + 30.0
		var bh = 40.0 + sin(float(i) * 1.7) * 25.0
		var bw = 35.0 + cos(float(i) * 0.8) * 15.0
		draw_rect(Rect2(bx, h_y - bh, bw, bh), Color(0.08, 0.14, 0.28, 0.85), true)
		# Window dots
		for wy in range(int(h_y - bh + 6), int(h_y - 4), 10):
			draw_circle(Vector2(bx + bw * 0.5, wy), 1.5, Color(1.0, 0.9, 0.5, 0.4))

	# Sun Wheel (Vòng quay Mặt Trời) in distance
	var wheel_center = Vector2(zone_rect.position.x + zone_rect.size.x * 0.45, h_y - 45.0)
	draw_arc(wheel_center, 36.0, 0, TAU, 32, Color(0.3, 0.6, 0.9, 0.4), 2.0)
	for a in range(8):
		var ang = float(a) * (TAU / 8.0)
		draw_line(wheel_center, wheel_center + Vector2(cos(ang), sin(ang)) * 36.0, Color(0.4, 0.7, 1.0, 0.3), 1.0)

func _draw_mid_layer() -> void:
	var h_y = zone_rect.position.y + zone_rect.size.y * 0.52
	# Golden Dragon Bridge Arches (Cầu Rồng Đà Nẵng)
	var bridge_start_x = zone_rect.position.x + zone_rect.size.x * 0.3
	var bridge_end_x = zone_rect.position.x + zone_rect.size.x * 0.95
	var arch_height = 110.0

	# Golden arches curve
	var points: Array[Vector2] = []
	var num_pts = 40
	for i in range(num_pts + 1):
		var t = float(i) / float(num_pts)
		var px = lerpf(bridge_start_x, bridge_end_x, t)
		# Multiple dragon wave undulations
		var py = h_y - 20.0 - sin(t * PI * 2.5) * arch_height
		points.append(Vector2(px, py))

	draw_polyline(points, Color(0.95, 0.75, 0.15, 0.9), 6.0) # Golden Dragon spine
	draw_polyline(points, Color(1.0, 0.9, 0.4, 0.6), 2.5)

	# Dragon head at the end
	var head_pos = points[points.size() - 1] + Vector2(15.0, -10.0)
	draw_colored_polygon([head_pos, head_pos + Vector2(24, -14), head_pos + Vector2(36, 0), head_pos + Vector2(16, 12)], Color(0.95, 0.7, 0.1))
	draw_circle(head_pos + Vector2(20, -5), 3.0, Color(1.0, 0.2, 0.1)) # Dragon eye

	# Bridge pillars down to water
	for px in [bridge_start_x + 100.0, bridge_start_x + 350.0, bridge_start_x + 600.0]:
		draw_line(Vector2(px, h_y - 30.0), Vector2(px, h_y + 120.0), Color(0.15, 0.22, 0.32, 0.9), 18.0)

func _draw_near_layer() -> void:
	match zone_type:
		"R01":
			# Beach Palms & Thùng Thúng (Round bamboo basket boats)
			var beach_y = zone_rect.position.y + zone_rect.size.y - 120.0
			# Palm tree trunks
			for tx in [zone_rect.position.x + 80.0, zone_rect.position.x + 160.0]:
				draw_line(Vector2(tx, beach_y), Vector2(tx + 25.0, beach_y - 140.0), Color(0.35, 0.25, 0.15), 8.0)
				# Fronds
				var top = Vector2(tx + 25.0, beach_y - 140.0)
				for a in range(5):
					var ang = -PI * 0.9 + float(a) * 0.45
					draw_line(top, top + Vector2(cos(ang) * 45.0, sin(ang) * 45.0), Color(0.15, 0.55, 0.25), 4.0)
			# Thúng chai (round boat) on sand
			draw_arc(Vector2(zone_rect.position.x + 260.0, beach_y - 6.0), 22.0, 0, PI, 16, Color(0.5, 0.38, 0.22), 5.0)

		"R02":
			# Fishing village wooden stilts and drying nets
			var ground_y = zone_rect.position.y + zone_rect.size.y - 120.0
			for sx in range(int(zone_rect.position.x + 100), int(zone_rect.position.x + zone_rect.size.x - 100), 140):
				draw_line(Vector2(sx, ground_y), Vector2(sx, ground_y - 90.0), Color(0.3, 0.22, 0.14), 6.0)
				draw_line(Vector2(sx + 50, ground_y), Vector2(sx + 50, ground_y - 90.0), Color(0.3, 0.22, 0.14), 6.0)
				# Thatch roof
				draw_colored_polygon([Vector2(sx - 10, ground_y - 90), Vector2(sx + 25, ground_y - 130), Vector2(sx + 60, ground_y - 90)], Color(0.45, 0.35, 0.2))

		"R03":
			# Rocky cliffs with moss & waterfalls
			var cliff_y = zone_rect.position.y + zone_rect.size.y - 140.0
			for rx in [zone_rect.position.x + 220.0, zone_rect.position.x + 650.0, zone_rect.position.x + 1100.0]:
				draw_circle(Vector2(rx, cliff_y), 50.0, Color(0.18, 0.25, 0.24)) # Mossy rock
				draw_arc(Vector2(rx, cliff_y - 30), 40.0, PI, TAU, 16, Color(0.2, 0.55, 0.3), 6.0) # Green moss

		"R04", "R05":
			# Massive steel trusses & suspension cables of the Dragon Bridge
			var deck_y = zone_rect.position.y + zone_rect.size.y - 180.0
			for cx in range(int(zone_rect.position.x + 80), int(zone_rect.position.x + zone_rect.size.x), 180):
				draw_line(Vector2(cx, zone_rect.position.y + 40), Vector2(cx + 80, deck_y), Color(0.35, 0.45, 0.55, 0.5), 2.5)

		"Secret":
			# Dark industrial under-bridge maintenance catwalks & hanging conduits
			for py in [zone_rect.position.y + 60.0, zone_rect.position.y + 160.0]:
				draw_line(Vector2(zone_rect.position.x, py), Vector2(zone_rect.position.x + zone_rect.size.x, py), Color(0.1, 0.12, 0.16), 14.0)
				for hx in range(int(zone_rect.position.x + 40), int(zone_rect.position.x + zone_rect.size.x), 120):
					draw_line(Vector2(hx, py - 40), Vector2(hx, py), Color(0.2, 0.24, 0.3), 3.0)

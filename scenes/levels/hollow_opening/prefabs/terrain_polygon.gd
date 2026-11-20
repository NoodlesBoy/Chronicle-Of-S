@tool
extends StaticBody2D

@export var polygon := PackedVector2Array():
	set(value):
		polygon = value
		if is_node_ready():
			refresh_visuals()

@export var fill_color := Color(0.102, 0.1725, 0.2431, 1.0):
	set(value):
		fill_color = value
		if is_node_ready():
			refresh_visuals()

@export var border_color := Color(0.4941, 0.6784, 0.6824, 1.0):
	set(value):
		border_color = value
		if is_node_ready():
			refresh_visuals()

@export var trim_color := Color(0.4941, 0.6784, 0.6824, 1.0):
	set(value):
		trim_color = value
		border_color = value

@export var border_width := 2.0:
	set(value):
		border_width = maxf(value, 0.0)
		if is_node_ready():
			refresh_visuals()

@export var fill_texture: Texture2D:
	set(value):
		fill_texture = value
		if is_node_ready():
			refresh_visuals()

@export var border_texture: Texture2D:
	set(value):
		border_texture = value
		if is_node_ready():
			refresh_visuals()

@export var use_lab_overlay: bool = true:
	set(value):
		use_lab_overlay = value
		if is_node_ready():
			refresh_visuals()

func _ready() -> void:
	refresh_visuals()
	if Engine.is_editor_hint():
		set_process(true)
	else:
		set_process(false)

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		set_process(false)
		return
	var collider := get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
	var fill := get_node_or_null("Fill") as Polygon2D
	if collider != null and fill != null and collider.polygon != fill.polygon:
		refresh_visuals()

func refresh_visuals() -> void:
	var collider := get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
	if collider == null:
		return
	if not polygon.is_empty():
		collider.polygon = polygon
	var poly := collider.polygon
	var fill := get_node_or_null("Fill") as Polygon2D
	if fill != null:
		fill.polygon = poly
		if fill_texture != null:
			fill.texture = fill_texture
			fill.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			fill.color = Color.WHITE
		else:
			fill.texture = null
			fill.color = fill_color
	var border := get_node_or_null("Border") as Line2D
	if border != null:
		var pts := PackedVector2Array(poly)
		if pts.size() > 2:
			pts.append(pts[0])
		border.points = pts
		if border_texture != null:
			border.visible = true
			border.texture = border_texture
			border.texture_mode = Line2D.LINE_TEXTURE_TILE
			border.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			border.width = maxf(border_width, 14.0)
			border.default_color = Color.WHITE
		else:
			if not use_lab_overlay:
				border.visible = true
				border.texture = null
				border.width = border_width
				border.default_color = border_color
			else:
				# Hide the plain box outline so the detailed Scientific Research Facility asset overlay takes center stage
				border.visible = false
	_sync_poly_overlay(poly)

func _sync_poly_overlay(poly: PackedVector2Array) -> void:
	if not use_lab_overlay:
		for child in get_children():
			if child is RuinedPolyOverlay or child.name == "_RuinedPolyOverlay":
				child.visible = false
				child.queue_free()
		return
	var ov := get_node_or_null("_RuinedPolyOverlay") as RuinedPolyOverlay
	if ov == null:
		ov = RuinedPolyOverlay.new()
		ov.name = "_RuinedPolyOverlay"
		add_child(ov)
	ov.visible = true
	ov.poly = poly
	ov.edge_col = border_color
	ov.base_col = fill_color
	ov.seed_val = int(absf(position.x * 11.0 + position.y * 23.0))
	ov.queue_redraw()


class RuinedPolyOverlay extends Node2D:
	var poly := PackedVector2Array()
	var edge_col := Color(0.4941, 0.6784, 0.6824, 1.0)
	var base_col := Color(0.102, 0.1725, 0.2431, 1.0)
	var seed_val: int = 77
	static var _lab_near_tex: Texture2D = null
	static var _lab_mid_tex: Texture2D = null
	static var _tex_loaded: bool = false

	func _ready() -> void:
		z_index = 1
		if not _tex_loaded:
			_tex_loaded = true
			if ResourceLoader.exists("res://assets/ảnh mẫu/R01_Background_NEAR.png"):
				_lab_near_tex = load("res://assets/ảnh mẫu/R01_Background_NEAR.png") as Texture2D
			if ResourceLoader.exists("res://assets/Background/R01/R01_Background_MID.png"):
				_lab_mid_tex = load("res://assets/Background/R01/R01_Background_MID.png") as Texture2D

	func _draw() -> void:
		if poly.size() < 3:
			return
		var min_v := poly[0]
		var max_v := poly[0]
		for pt in poly:
			min_v.x = minf(min_v.x, pt.x)
			min_v.y = minf(min_v.y, pt.y)
			max_v.x = maxf(max_v.x, pt.x)
			max_v.y = maxf(max_v.y, pt.y)

		var total_w: float = maxf(16.0, max_v.x - min_v.x)
		var total_h: float = maxf(16.0, max_v.y - min_v.y)
		var rect := Rect2(min_v, Vector2(total_w, total_h))

		# 1. Base metallic laboratory chassis & real painted Research Lab texture tiling
		draw_rect(rect, Color(0.06, 0.10, 0.16, 0.98), true)
		if _lab_mid_tex != null:
			var tw: float = float(_lab_mid_tex.get_width())
			var th: float = float(_lab_mid_tex.get_height())
			var tx: float = min_v.x
			while tx < max_v.x - 1.0:
				var seg_w: float = minf(tw, max_v.x - tx)
				var ty: float = min_v.y
				while ty < max_v.y - 1.0:
					var seg_h: float = minf(th, max_v.y - ty)
					draw_texture_rect_region(
						_lab_mid_tex,
						Rect2(tx, ty, seg_w, seg_h),
						Rect2(0.0, 0.0, seg_w, seg_h),
						Color(0.55, 0.72, 0.85, 0.42)
					)
					ty += seg_h
				tx += seg_w

		if _lab_near_tex != null and total_h >= 36.0:
			var ntw: float = float(_lab_near_tex.get_width())
			var nth: float = float(_lab_near_tex.get_height())
			var ntx: float = min_v.x
			var band_h: float = minf(total_h, 96.0)
			while ntx < max_v.x - 1.0:
				var nseg_w: float = minf(ntw, max_v.x - ntx)
				draw_texture_rect_region(
					_lab_near_tex,
					Rect2(ntx, min_v.y, nseg_w, band_h),
					Rect2(0.0, nth - minf(nth, band_h * 2.0), nseg_w, minf(nth, band_h * 2.0)),
					Color(0.65, 0.85, 0.96, 0.48)
				)
				ntx += nseg_w

		var alloy_plate := Color(0.13, 0.20, 0.29, 0.92)
		var alloy_dark := Color(0.07, 0.11, 0.18, 0.94)
		var seam_col := Color(0.03, 0.05, 0.09, 0.92)
		var cyan_pipe := Color(0.22, 0.88, 0.98, 0.78)
		var cyan_dim := Color(0.14, 0.52, 0.68, 0.45)
		var hazard_y := Color(0.92, 0.72, 0.16, 0.85)
		var girder_col := Color(0.18, 0.27, 0.38, 0.88)

		# 2. Top Scientific Laboratory Deck Walk-Plates (interlocking beveled 96px alloy tiles)
		var top_deck_h: float = minf(22.0, total_h * 0.35)
		draw_rect(Rect2(min_v.x, min_v.y, total_w, top_deck_h), Color(0.16, 0.25, 0.35, 0.96), true)
		var tile_step: float = 88.0
		var tx_plate: float = min_v.x
		var tile_i: int = 0
		while tx_plate < max_v.x - 4.0:
			var pw: float = minf(tile_step - 3.0, max_v.x - tx_plate)
			if pw > 10.0:
				var plate_col := alloy_plate if (tile_i % 2 == 0) else Color(0.11, 0.18, 0.26, 0.94)
				draw_rect(Rect2(tx_plate + 1.5, min_v.y + 3.0, pw, top_deck_h - 5.0), plate_col, true)
				# Anti-slip laboratory tread ribs
				var rib_x: float = tx_plate + 10.0
				while rib_x < tx_plate + pw - 6.0:
					draw_line(Vector2(rib_x, min_v.y + 5.0), Vector2(rib_x - 3.0, min_v.y + top_deck_h - 4.0), seam_col, 1.5)
					rib_x += 12.0
				# Glowing cyan optical sensor node on every 2nd floor slab
				if tile_i % 2 == 0 and pw > 32.0:
					draw_rect(Rect2(tx_plate + pw * 0.5 - 10.0, min_v.y + top_deck_h - 4.0, 20.0, 2.5), cyan_pipe, true)
			# Caution hazard markings near floor edges or elevator/pit edges
			if (tile_i == 0 or tx_plate + tile_step >= max_v.x - 12.0) and pw >= 24.0:
				var hw: float = minf(36.0, pw)
				draw_rect(Rect2(tx_plate + 2.0, min_v.y + 3.0, hw, 6.0), hazard_y, true)
				var sx: float = tx_plate + 6.0
				while sx < tx_plate + hw:
					draw_line(Vector2(sx, min_v.y + 3.0), Vector2(sx - 4.0, min_v.y + 9.0), seam_col, 2.2)
					sx += 8.0
			tx_plate += tile_step
			tile_i += 1

		# 3. Sub-Floor Laboratory Infrastructure (Cryo-Conduit Trenches, Server Modules & Steel I-Beam Trusses)
		if total_h >= 48.0:
			var sub_top: float = min_v.y + top_deck_h + 2.0
			var sub_bot: float = max_v.y - 10.0
			var sub_h: float = sub_bot - sub_top
			if sub_h >= 20.0:
				# Horizontal cryo-coolant pipes running through the laboratory sub-floor
				var pipe_y1: float = sub_top + sub_h * 0.32
				var pipe_y2: float = sub_top + sub_h * 0.68
				draw_line(Vector2(min_v.x + 6.0, pipe_y1), Vector2(max_v.x - 6.0, pipe_y1), Color(0.08, 0.16, 0.24, 0.95), 9.0)
				draw_line(Vector2(min_v.x + 6.0, pipe_y1), Vector2(max_v.x - 6.0, pipe_y1), cyan_pipe, 3.2)
				if sub_h >= 52.0:
					draw_line(Vector2(min_v.x + 6.0, pipe_y2), Vector2(max_v.x - 6.0, pipe_y2), Color(0.10, 0.15, 0.22, 0.95), 8.0)
					draw_line(Vector2(min_v.x + 6.0, pipe_y2), Vector2(max_v.x - 6.0, pipe_y2), Color(0.92, 0.58, 0.18, 0.65), 2.6)

				# Modular Lab Sub-Floor Bays (every 128px: alternating Cryo-Glass Window, Server Rack Bay, and Reinforced Armor Bulkhead)
				var bay_w: float = 128.0
				var bx: float = min_v.x + 8.0
				var bay_idx: int = seed_val
				while bx < max_v.x - 16.0:
					var cur_bw: float = minf(bay_w - 10.0, max_v.x - bx - 8.0)
					if cur_bw >= 28.0:
						var bay_rect := Rect2(bx, sub_top + 4.0, cur_bw, sub_h - 8.0)
						var btype: int = posmod(bay_idx, 3)
						if btype == 0:
							# Tempered glass inspection bay with X-truss over cryo-pipes
							draw_rect(bay_rect, Color(0.05, 0.13, 0.20, 0.58), true)
							draw_line(bay_rect.position, bay_rect.end, girder_col, 2.2)
							draw_line(Vector2(bay_rect.end.x, bay_rect.position.y), Vector2(bay_rect.position.x, bay_rect.end.y), girder_col, 2.2)
							draw_rect(bay_rect, cyan_dim, false, 1.8)
						elif btype == 1:
							# Embedded Research Server Rack / Data Storage Module
							draw_rect(bay_rect, alloy_dark, true)
							draw_rect(bay_rect, girder_col, false, 2.0)
							var slot_y: float = bay_rect.position.y + 6.0
							while slot_y < bay_rect.end.y - 6.0:
								draw_line(Vector2(bx + 6.0, slot_y), Vector2(bx + cur_bw - 6.0, slot_y), Color(0.16, 0.26, 0.36, 0.9), 2.2)
								var led_c := cyan_pipe if int(slot_y) % 16 == 0 else Color(0.32, 0.96, 0.58, 0.88)
								draw_circle(Vector2(bx + cur_bw - 10.0, slot_y), 1.8, led_c)
								slot_y += 9.0
						else:
							# Heavy Ruined Armor Bulkhead Panel with rivets & fracture lines
							draw_rect(bay_rect, Color(0.11, 0.17, 0.25, 0.88), true)
							draw_rect(bay_rect, seam_col, false, 2.0)
							draw_circle(bay_rect.position + Vector2(5.0, 5.0), 1.8, edge_col)
							draw_circle(Vector2(bay_rect.end.x - 5.0, bay_rect.position.y + 5.0), 1.8, edge_col)
							draw_circle(Vector2(bay_rect.position.x + 5.0, bay_rect.end.y - 5.0), 1.8, edge_col)
							draw_circle(bay_rect.end - Vector2(5.0, 5.0), 1.8, edge_col)
							# Battle fracture crack
							var cmid := bay_rect.get_center()
							draw_line(cmid - Vector2(12.0, 8.0), cmid + Vector2(4.0, 2.0), seam_col, 2.0)
							draw_line(cmid + Vector2(4.0, 2.0), cmid + Vector2(14.0, 11.0), seam_col, 1.6)
					# Vertical Steel I-Beam Pillar separating bays
					draw_rect(Rect2(bx - 6.0, sub_top, 6.0, sub_h), girder_col, true)
					draw_line(Vector2(bx - 3.0, sub_top), Vector2(bx - 3.0, sub_bot), seam_col, 1.4)
					bx += bay_w
					bay_idx += 1

		# 4. Outer Reinforced Titanium Frame & Glowing Lab Trim
		draw_rect(Rect2(min_v.x, max_v.y - 8.0, total_w, 8.0), Color(0.12, 0.19, 0.28, 0.96), true)
		draw_rect(rect, seam_col, false, 2.8)
		draw_line(Vector2(min_v.x, min_v.y + 1.5), Vector2(max_v.x, min_v.y + 1.5), edge_col, 2.8)
		draw_line(Vector2(min_v.x, max_v.y - 1.5), Vector2(max_v.x, max_v.y - 1.5), Color(edge_col.r, edge_col.g, edge_col.b, 0.65), 2.0)

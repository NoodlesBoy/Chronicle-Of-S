@tool
extends "res://scenes/world/hazard/hazard.gd"

@export var size := Vector2(240, 36):
	set(value):
		size = Vector2(maxf(value.x, 16.0), maxf(value.y, 8.0))
		if is_node_ready():
			_refresh_geometry()
		queue_redraw()

@export var fill_color := Color(0.75, 0.16, 0.24, 0.85):
	set(value):
		fill_color = value
		if is_node_ready():
			_refresh_geometry()
		queue_redraw()

@export var visual_style: String = "plasma":
	set(value):
		visual_style = value
		queue_redraw()

@export var hazard_texture: Texture2D:
	set(value):
		hazard_texture = value
		if is_node_ready():
			_refresh_geometry()
		queue_redraw()

var _t: float = 0.0
var _redraw_accum: float = 0.0
var _damage_cooldown: float = 0.0

func _ready() -> void:
	_refresh_geometry()
	if not Engine.is_editor_hint():
		super._ready()
		set_process(hazard_texture == null)
	queue_redraw()

func _physics_process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if _damage_cooldown > 0.0:
		_damage_cooldown = maxf(0.0, _damage_cooldown - dt)
	if _damage_cooldown <= 0.0:
		for b in get_overlapping_bodies():
			if b.is_in_group("player") and is_instance_valid(b):
				if b.has_method("take_hazard_damage") and not b.get("is_dead"):
					_damage_cooldown = 0.50 # Trừ máu liên tục mỗi 0.5 giây nếu vẫn đứng trên bẫy gai
					b.call("take_hazard_damage", 1)
					break

func _process(dt: float) -> void:
	if hazard_texture != null:
		set_process(false)
		return
	_t += dt
	_redraw_accum += dt
	if _redraw_accum >= 0.083:
		_redraw_accum = 0.0
		queue_redraw()

func _refresh_geometry() -> void:
	if not has_node("CollisionShape2D") or not has_node("Visual"):
		return
	var half := size * 0.5
	var shape := $CollisionShape2D.shape as RectangleShape2D
	if shape != null:
		shape.size = size
	$Visual.polygon = PackedVector2Array([
		-half,
		Vector2(half.x, -half.y),
		half,
		Vector2(-half.x, half.y)
	])
	if hazard_texture != null:
		var tw := float(hazard_texture.get_width())
		var th := float(hazard_texture.get_height())
		var tile_w := maxf(1.0, tw * (size.y / maxf(1.0, th)))
		var u_max := (size.x / tile_w) * tw
		$Visual.uv = PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(u_max, 0.0),
			Vector2(u_max, th),
			Vector2(0.0, th)
		])
		$Visual.texture = hazard_texture
		$Visual.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		$Visual.color = Color.WHITE
		$Visual.visible = true
	else:
		$Visual.uv = PackedVector2Array()
		$Visual.texture = null
		# Hide the flat rectangle so _draw() renders high-tech plasma spikes & industrial rail
		$Visual.visible = false
	queue_redraw()

func _draw() -> void:
	if hazard_texture != null:
		return
	if visual_style == "oyster":
		_draw_oyster_shells()
		return
	var half := size * 0.5
	var x0: float = -half.x
	var x1: float = half.x
	var y_top: float = -half.y
	var y_bot: float = half.y
	var base_h: float = minf(12.0, size.y * 0.34)
	var base_top: float = y_bot - base_h
	var pulse: float = 0.72 + 0.28 * sin(_t * 7.5)

	# 1. Supernatural Energy Aura rising from the hazard bed
	draw_rect(Rect2(x0, y_top - 4.0, size.x, size.y + 4.0), Color(fill_color.r, fill_color.g, fill_color.b, 0.16 * pulse), true)

	# 2. Row of High-Tech Plasma-Crystal Spikes
	var spike_w: float = 22.0
	var count: int = maxi(2, int(round(size.x / spike_w)))
	var step_x: float = size.x / float(count)
	var prev_tip := Vector2.ZERO
	for i in range(count):
		var sx0: float = x0 + float(i) * step_x
		var sx1: float = sx0 + step_x
		var smid: float = (sx0 + sx1) * 0.5
		var tip_y: float = y_top + (3.0 if (i % 2 == 1) else 0.0)
		var tip := Vector2(smid, tip_y)

		# Left dark-titanium / plasma facet
		var left_facet := PackedVector2Array([
			Vector2(sx0 + 1.5, base_top),
			tip,
			Vector2(smid, base_top)
		])
		draw_colored_polygon(left_facet, Color(0.14, 0.18, 0.30, 0.96))

		# Right glowing supernatural plasma facet
		var right_facet := PackedVector2Array([
			Vector2(smid, base_top),
			tip,
			Vector2(sx1 - 1.5, base_top)
		])
		var glow_col := Color(fill_color.r, fill_color.g, fill_color.b, 0.92).lerp(Color(0.38, 0.96, 1.0, 0.95), 0.35)
		draw_colored_polygon(right_facet, glow_col)

		# Glowing energy edge & hot core tip
		draw_line(Vector2(sx0 + 1.5, base_top), tip, Color(1.0, 0.38, 0.68, 0.92), 1.6)
		draw_line(tip, Vector2(sx1 - 1.5, base_top), Color(0.42, 0.98, 1.0, 0.92), 1.6)
		draw_circle(tip, 2.6 * pulse, Color(1.0, 0.96, 0.88, 0.95))

		# Crackling supernatural arc between adjacent spike tips
		if i > 0 and ((i + int(_t * 10.0)) % 3 == 0):
			var mid_arc := (prev_tip + tip) * 0.5 + Vector2(0.0, sin(_t * 28.0 + float(i)) * 5.0 - 3.0)
			draw_line(prev_tip, mid_arc, Color(0.45, 0.98, 1.0, 0.82), 1.5)
			draw_line(mid_arc, tip, Color(1.0, 0.45, 0.85, 0.82), 1.5)
		prev_tip = tip

	# 3. Armored Laboratory Hazard Rail Base with Caution Stripes
	draw_rect(Rect2(x0, base_top, size.x, base_h), Color(0.08, 0.13, 0.22, 0.98), true)
	draw_rect(Rect2(x0, base_top, size.x, base_h), Color(0.32, 0.88, 1.0, 0.82), false, 1.8)
	var stripe_x: float = x0 + 6.0
	while stripe_x < x1 - 12.0:
		draw_rect(Rect2(stripe_x, base_top + 2.5, 10.0, maxf(3.0, base_h - 5.0)), Color(0.96, 0.76, 0.18, 0.85), true)
		stripe_x += 24.0

func _draw_oyster_shells() -> void:
	var half := size * 0.5
	var x0: float = -half.x
	var y_top: float = -half.y
	var y_bot: float = half.y
	var rock_h: float = minf(10.0, size.y * 0.42)
	var base_top: float = y_bot - rock_h

	# Nền tảng đá hàu ven biển ẩm ướt
	draw_rect(Rect2(x0, base_top, size.x, rock_h), Color(0.14, 0.16, 0.19, 0.98), true)
	draw_line(Vector2(x0, base_top), Vector2(half.x, base_top), Color(0.32, 0.36, 0.42, 0.9), 1.4)

	# Các cụm vỏ hàu sắc nhọn mọc chen chúc trên đá ven biển
	var shell_w: float = 13.0
	var count: int = maxi(3, int(round(size.x / shell_w)))
	var step_x: float = size.x / float(count)
	for i in range(count):
		var sx := x0 + (float(i) + 0.5) * step_x
		var lean := -2.5 if (i % 2 == 0) else 2.5
		var tip_h := y_top + (2.5 if (i % 3 == 1) else -1.0)
		var tip := Vector2(sx + lean, tip_h)
		var bw := step_x * 0.52
		# Mặt ngoài vỏ hàu xám đá + cạnh mép xà cừ trắng sắc lẹm
		draw_colored_polygon([
			Vector2(sx - bw, base_top + 1.0),
			Vector2(sx - bw * 0.4, (tip_h + base_top) * 0.48),
			tip,
			Vector2(sx + bw * 0.35, (tip_h + base_top) * 0.52),
			Vector2(sx + bw, base_top + 1.0),
		], Color(0.28, 0.30, 0.34, 0.98) if (i % 2 == 0) else Color(0.22, 0.25, 0.29, 0.98))
		draw_colored_polygon([
			Vector2(sx, base_top),
			tip,
			Vector2(sx + bw * 0.72, base_top),
		], Color(0.46, 0.48, 0.52, 0.92))
		# Sống gân vỏ hàu & viền mép vỏ trắng bén
		draw_line(Vector2(sx, base_top - 1.0), tip, Color(0.76, 0.78, 0.80, 0.85), 1.3)
		draw_line(Vector2(sx - bw, base_top), tip, Color(0.12, 0.14, 0.16, 0.95), 1.2)
		draw_line(tip, Vector2(sx + bw, base_top), Color(0.84, 0.86, 0.88, 0.92), 1.4)
		# Điểm phản sáng cạnh sắc
		draw_circle(tip, 1.4, Color(0.95, 0.96, 0.98, 0.95))

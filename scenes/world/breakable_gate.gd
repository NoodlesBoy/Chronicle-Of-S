@tool
extends StaticBody2D

@export var size := Vector2(48, 180):
	set(value):
		size = Vector2(maxf(value.x, 8.0), maxf(value.y, 8.0))
		if is_node_ready():
			_refresh_geometry()

@export var hits_required := 1:
	set(value):
		hits_required = maxi(1, value)
		hits_left = hits_required
		if is_node_ready():
			_update_gate_label()

@export var gate_title := "":
	set(value):
		gate_title = value
		if is_node_ready():
			_update_gate_label()

## 0.0 = phá từ cả 2 phía; > 0.0 = chỉ mở từ bên TRÁI chém sang phải; < 0.0 = chỉ mở từ bên PHẢI chém sang trái.
@export var required_hit_dir_x: float = 0.0:
	set(value):
		required_hit_dir_x = value
		if is_node_ready():
			_update_gate_label()

@export var solid_collision := true:
	set(value):
		solid_collision = value
		if is_node_ready():
			_refresh_geometry()

@export var reward_gold: int = 0

@export var fill_color := Color(0.29, 0.21, 0.15, 1.0):
	set(value):
		fill_color = value
		if is_node_ready():
			_refresh_geometry()

@export var border_color := Color(0.55, 0.40, 0.28, 1.0):
	set(value):
		border_color = value
		if is_node_ready():
			_refresh_geometry()

const DEFAULT_GATE_TEX := preload("res://assets/environment/lab_tiles/breakable_gate.png")

@export var gate_texture: Texture2D = DEFAULT_GATE_TEX:
	set(value):
		gate_texture = value
		if is_node_ready():
			_refresh_geometry()

var broken := false
var hits_left := 1
var flash_timer := 0.0

func _ready() -> void:
	if gate_texture == null:
		gate_texture = DEFAULT_GATE_TEX
	hits_left = maxi(1, hits_required)
	_refresh_geometry()
	_update_gate_label()
	set_process(false)

func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - dt)
		var shake_x := sin(flash_timer * 90.0) * 4.0
		$Visuals.position = Vector2(shake_x, 0.0)
		$Visuals.modulate = Color(2.4, 2.0, 2.0, 1.0) if flash_timer > 0.04 else Color.WHITE
		if flash_timer <= 0.0:
			$Visuals.position = Vector2.ZERO
			$Visuals.modulate = Color.WHITE
			set_process(false)

func _refresh_geometry() -> void:
	if not has_node("CollisionShape2D") or not has_node("Visuals/Fill"):
		return
	var half := size * 0.5
	var body_shape := $CollisionShape2D.shape as RectangleShape2D
	if body_shape != null:
		body_shape.size = size
	$CollisionShape2D.disabled = not solid_collision or broken
	if has_node("Hurtbox/CollisionShape2D"):
		var hurt_shape := $Hurtbox/CollisionShape2D.shape as RectangleShape2D
		if hurt_shape != null:
			hurt_shape.size = size + Vector2(16.0, 16.0)
	var rect_poly := PackedVector2Array([
		-half,
		Vector2(half.x, -half.y),
		half,
		Vector2(-half.x, half.y)
	])
	$Visuals/Fill.polygon = rect_poly
	if gate_texture != null:
		var tw := float(gate_texture.get_width())
		var th := float(gate_texture.get_height())
		$Visuals/Fill.uv = PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(tw, 0.0),
			Vector2(tw, th),
			Vector2(0.0, th)
		])
		$Visuals/Fill.texture = gate_texture
		$Visuals/Fill.color = Color.WHITE
	else:
		$Visuals/Fill.uv = PackedVector2Array()
		$Visuals/Fill.texture = null
		$Visuals/Fill.color = fill_color
	if has_node("Visuals/Border"):
		$Visuals/Border.points = PackedVector2Array([
			-half,
			Vector2(half.x, -half.y),
			half,
			Vector2(-half.x, half.y),
			-half
		])
		$Visuals/Border.default_color = border_color
	if has_node("GateLabel"):
		$GateLabel.offset_top = -half.y - 36.0
		$GateLabel.offset_bottom = -half.y - 8.0

func _update_gate_label() -> void:
	if not has_node("GateLabel"):
		return
	if hits_required <= 1 and gate_title.is_empty() and is_zero_approx(required_hit_dir_x):
		$GateLabel.visible = false
		return
	$GateLabel.visible = not broken
	var prefix := gate_title if not gate_title.is_empty() else "CỔNG CHẮN"
	if not is_zero_approx(required_hit_dir_x):
		var side_hint := "Mở từ bên PHẢI" if required_hit_dir_x < 0.0 else "Mở từ bên TRÁI"
		$GateLabel.text = "%s (%s) · %d/%d" % [prefix, side_hint, hits_left, hits_required]
	else:
		$GateLabel.text = "%s · Chém %d/%d" % [prefix, hits_left, hits_required]

func receive_hit(_damage: int, _direction: Vector2, _point: Vector2) -> bool:
	if broken:
		return false
	if not is_zero_approx(required_hit_dir_x):
		var allowed := (_direction.x > 0.0) if required_hit_dir_x > 0.0 else (_direction.x < 0.0)
		if not allowed:
			flash_timer = 0.08
			set_process(true)
			var gm := get_node_or_null("/root/GameManager")
			if gm != null and gm.has_signal("notice"):
				var side_msg := "phía ĐÔNG (bên phải)" if required_hit_dir_x < 0.0 else "phía TÂY (bên trái)"
				gm.emit_signal("notice", "CỬA KHÓA 1 CHIỀU! Hãy đi vòng qua %s để phá chốt mở Shortcut!" % side_msg)
			return false
	hits_left = maxi(0, hits_left - 1)
	flash_timer = 0.12
	set_process(true)
	_update_gate_label()
	if hits_left > 0:
		return true
	broken = true
	get_node("/root/GameManager").play_sfx("door_break",0.02,global_position)
	set_process(false)
	if reward_gold > 0:
		var gm := get_node_or_null("/root/GameManager")
		if gm != null:
			if gm.has_method("award_gold"):
				gm.award_gold(reward_gold, global_position)
			if gm.has_signal("notice"):
				var msg_title := gate_title if not gate_title.is_empty() else "KHO BÁU"
				gm.emit_signal("notice", "ĐÃ PHÁ %s · +%d VÀNG!" % [msg_title, reward_gold])
	hide()
	for shape in find_children("*", "CollisionShape2D", true, false):
		shape.set_deferred("disabled", true)
	for shape in find_children("*", "CollisionPolygon2D", true, false):
		shape.set_deferred("disabled", true)
	return true

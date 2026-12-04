@tool
extends "res://scenes/world/breakable_gate.gd"

# Cánh Cửa Thép Nứt Vỡ Cuối R01 (Reinforced Laboratory Blast Door with Fractures):
# - Vẽ hình ảnh cửa kim loại thật với khung viền thép đúc, chốt thủy lực, dải sơn vàng-đen cảnh báo,
#   khóa điện tử và các vết nứt rạn nẻ phát sáng do chấn động.
# - Khi Sam đấm [J]: rung lắc, chớp sáng, phát âm thanh kim loại va đập mạnh và văng tia lửa & mảnh vụn thép.
# - Khi phá hủy đủ 3 hit: Cửa nổ tung toang với hiệu ứng mảnh vỡ kim loại văng khắp nơi,
#   phát âm thanh "gate_open" cực kỳ ấn tượng và cho phép Sam qua R02.

func _ready() -> void:
	super._ready()
	z_index = 3
	set_process(true)
	# Ẩn fill và border đơn giản của prefab gốc để vẽ cửa thật chi tiết
	if has_node("Visuals/Fill"):
		$Visuals/Fill.visible = false
	if has_node("Visuals/Border"):
		$Visuals/Border.visible = false
	if has_node("GateLabel"):
		$GateLabel.visible = not broken
		$GateLabel.position = Vector2(-160, -size.y * 0.5 - 28)
		$GateLabel.text = "CỬA PHÒNG THÍ NGHIỆM [NỨT VỠ: %d/3]" % hits_left

	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get_meta("r01_exit_door_broken", false)):
		broken = true
		hide()
		for shape in find_children("*", "CollisionShape2D", true, false):
			shape.set_deferred("disabled", true)

	queue_redraw()

func receive_hit(_damage: int, _direction: Vector2, _point: Vector2) -> bool:
	if broken:
		return false
	
	hits_left = maxi(0, hits_left - 1)
	flash_timer = 0.20
	set_process(true)
	_update_gate_label()

	var gm := get_node_or_null("/root/GameManager")
	var cam := get_tree().get_first_node_in_group("camera_rig")

	if not Engine.is_editor_hint() and get_parent() != null:
		var spark_dir := Vector2(-_direction.x if absf(_direction.x) > 0.1 else 1.0, -0.45).normalized()
		VFX_ART.spawn_spark_burst(get_parent(), _point, spark_dir, 8, Color(1.0, 0.79, 0.51), 0.8)

	if hits_left > 0:
		if gm != null and gm.has_method("play_sfx"):
			gm.call("play_sfx", "boss_hit", 0.04)
			gm.call("play_sfx", "elevator_thud", 0.02)
		if cam != null and cam.has_method("trigger_impulse"):
			cam.call("trigger_impulse", 6.5, 0.18)
		return true

	# Phá hủy hoàn toàn cánh cửa
	broken = true
	if get_parent() != null:
		HATCH_ART.burst(get_parent(), global_position, size, _direction, false)
	if gm != null:
		gm.set_meta("r01_exit_door_broken", true)
		if gm.has_method("play_sfx"):
			gm.call("play_sfx", "gate_open", 0.02)
			gm.call("play_sfx", "secret_glass_shatter", 0.03)
			gm.call("play_sfx", "boss_explosion", 0.04)
		if gm.has_signal("notice"):
			gm.emit_signal("notice", "💥 CỬA PHÒNG THÍ NGHIỆM ĐÃ BỊ PHÁ! LỐI RA PHÍA TRÁI ĐÃ MỞ!")

	if cam != null and cam.has_method("trigger_impulse"):
		cam.call("trigger_impulse", 14.0, 0.4)

	for shape in find_children("*", "CollisionShape2D", true, false):
		shape.set_deferred("disabled", true)

	if has_node("GateLabel"):
		$GateLabel.visible = false

	return true

func _update_gate_label() -> void:
	if not has_node("GateLabel"):
		return
	$GateLabel.visible = not broken
	$GateLabel.text = "CỬA PHÒNG THÍ NGHIỆM [NỨT VỠ: %d/3]" % [hits_left]

func _process(dt: float) -> void:
	var had_flash := flash_timer > 0.0
	flash_timer = maxf(0.0, flash_timer - dt)
	if broken and flash_timer <= 0.0:
		hide()
		set_process(false)
		queue_redraw()
		return
	if had_flash:
		queue_redraw()

func _draw() -> void:
	if broken:
		return
	var shake := Vector2(sin(flash_timer * 80.0) * 3.2, 0.0)
	var fracture := 1.0 - float(hits_left) / float(hits_required)
	HATCH_ART.draw_armor(self, Rect2(shake - size * 0.5, size),
		fracture, smoothstep(0.0, 0.2, flash_timer))

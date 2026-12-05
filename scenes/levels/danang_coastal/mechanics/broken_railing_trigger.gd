@tool
extends Area2D
class_name BrokenRailingTrigger

## Sự kiện kịch bản Cầu Sập lệch phải Trụ 3 gần Đầu Rồng (Room 10, x ≈ 7456..7548):
## - Sam chạy qua Trụ 3 đến đoạn sàn mục trước Đầu Rồng (x ≈ 7456..7548):
##   + Sàn cầu rung chuyển, rạn nứt: RẮC! RẮC! RẦM!!
##   + Sàn mục vỡ tung kèm mảnh vỡ rơi xuống, đưa Sam rơi thẳng xuống dầm cầu sập bên dưới (y = 540) giữa Trụ 3 và Trụ 4!
##   + Sam (vọng lên): "CẬU NGẮM TIẾP ĐI!"
##   + Neo (gọi từ trên cầu xuống): "Sam! Bám vào các vách trụ công nghệ để nhảy lên! Dùng Găng Ma Sát bám tường!"
##   + Neo đứng trên mặt cầu (y = 372) bắn yểm trợ trong khi Sam bám tường leo lên.

const DIALOGUE_BOX_SCRIPT = preload("res://scenes/actors/npc_kien/npc_dialogue_box.gd")
const TEX_NEO: Texture2D = preload("res://assets/characters/boss_neo/boss_neo.png")

@export var brittle_floor_path: NodePath
@export var bridge_cover_trigger_min_x: float = 6900.0

var _triggered := false
var _cracking := false
var _sam: Node2D = null
var _climb_finished := false

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var gm := get_node_or_null("/root/GameManager")
	var already_completed: bool = gm != null and bool(gm.get_meta("r10_pillar3_climb_completed", false))
	if already_completed:
		_triggered = true
		_climb_finished = true
		monitoring = false
		for prop in get_tree().get_nodes_in_group("r10_bridge_props"):
			if prop.has_method("set_brittle_broken"):
				prop.call("set_brittle_broken", true)
		if not brittle_floor_path.is_empty():
			var floor_node := get_node_or_null(brittle_floor_path)
			if is_instance_valid(floor_node):
				floor_node.queue_free()
	else:
		if gm:
			if not gm.has_meta("r10_railing_broken"):
				gm.set_meta("r10_railing_broken", false)
			if not gm.has_meta("r10_pillar3_climb_completed"):
				gm.set_meta("r10_pillar3_climb_completed", false)
		for prop in get_tree().get_nodes_in_group("r10_bridge_props"):
			if prop.has_method("set_brittle_broken"):
				prop.call("set_brittle_broken", gm != null and bool(gm.get_meta("r10_railing_broken", false)))
	body_entered.connect(_on_body_entered)

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or not _triggered or _climb_finished or not is_instance_valid(_sam):
		return
	# Kiểm tra khi Sam bám tường leo thành công lên lại mặt cầu bên phải Trụ 4 (x >= 7540, y <= 385)
	var parent_2d: Node2D = (get_parent() as Node2D) if (get_parent() is Node2D) else self
	var finish_pos: Vector2 = parent_2d.to_global(Vector2(7540.0, 385.0))
	if _sam.global_position.x >= finish_pos.x and _sam.global_position.y <= finish_pos.y:
		_climb_finished = true
		_on_climb_success_reached()

func _on_climb_success_reached() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var neos := get_tree().get_nodes_in_group("neo_companion")
	var neo_node: Node2D = neos[0] if neos.size() > 0 and is_instance_valid(neos[0]) else null

	# Hiện hội thoại chúc mừng từ Neo làm mốc chứng nhận Sam đã vượt qua
	var lines := PackedStringArray([
		"Neo: \"Hay quá, cuối cùng thì cậu cũng đã lên được!\"",
		"Sam: \"May mà bám được vào vách trụ công nghệ... Coi kìa, Đầu Rồng đã ngừng phun lửa và quay đầu về trước rồi!\""
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "TIẾP TỤC HÀNH TRÌNH ✓"
	get_tree().root.add_child(box)
	box.open_dialogue("NEO — CHỨNG NHẬN BÁM TRỤ", lines, TEX_NEO, _sam)

	box.closed.connect(func():
		if gm:
			gm.set_meta("r10_pillar3_climb_completed", true)
			gm.notice.emit("🎉 CHỨNG NHẬN VƯỢT THỬ THÁCH! Đầu Rồng đã quay đầu & Lối Bí Ẩn cùng Cổng Exit xuất hiện!")
		if is_instance_valid(neo_node):
			neo_node.set("bridge_cover_locked", false)
			if neo_node.has_method("say_short"):
				neo_node.say_short(Loc.t("Đi thôi Sam! Đích đến đang ở rất gần!"), 3.0)
	)

func _on_body_entered(body: Node2D) -> void:
	if Engine.is_editor_hint() or _triggered or _cracking or not body.is_in_group("player"):
		return
	var gm := get_node_or_null("/root/GameManager")
	# Chỉ sập sau khi Sam & Neo đã tiêu diệt quái chặn đường trên cầu và hoàn thành đoạn đối thoại!
	if gm != null and not bool(gm.get_meta("r10_bridge_dialogue_done", false)):
		return
	_triggered = true
	_sam = body
	_start_collapse_cutscene()

func _start_collapse_cutscene() -> void:
	var gm := get_node_or_null("/root/GameManager")
	var neos := get_tree().get_nodes_in_group("neo_companion")
	var neo: Node2D = neos[0] if neos.size() > 0 else null

	var p_node: Node2D = (get_parent() as Node2D) if (get_parent() is Node2D) else self
	var g_safe: Vector2 = p_node.to_global(Vector2(7420.0, 372.0))
	var g_min: float = p_node.to_global(Vector2(6900.0, 372.0)).x
	var g_max: float = p_node.to_global(Vector2(7430.0, 372.0)).x

	# Khóa Neo ngay lập tức trên mặt cầu an toàn (y = 372, x = 7420 sát mép vỡ), luôn hiển thị yểm trợ
	if is_instance_valid(neo):
		if neo.has_method("revive"):
			neo.call("revive")
		neo.set("bridge_cover_locked", true)
		neo.set("bridge_cover_x_min", minf(g_min, g_max))
		neo.set("bridge_cover_x_max", maxf(g_min, g_max))
		neo.set("bridge_cover_y", g_safe.y)
		neo.global_position = g_safe
		neo.set("facing", 1.0)
		neo.z_index = 10
		if neo is CharacterBody2D:
			(neo as CharacterBody2D).velocity = Vector2.ZERO

	# Giữ Sam đứng ngay giữa tâm đoạn sàn mục để rơi thẳng xuống phần sàn bên dưới
	if is_instance_valid(_sam):
		_sam.global_position.x = clampf(_sam.global_position.x, global_position.x - 16.0, global_position.x + 16.0)
		if _sam is CharacterBody2D:
			(_sam as CharacterBody2D).velocity = Vector2.ZERO

	# 1. Rung chấn và hiệu ứng nứt sàn khi Sam bước lên
	_cracking = true
	queue_redraw()
	for prop in get_tree().get_nodes_in_group("r10_bridge_props"):
		if prop.has_method("set_brittle_cracking"):
			prop.call("set_brittle_cracking", true)
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("shake"):
		cam.call("shake", 8.0, 0.25)
	if gm:
		gm.notice.emit("⚠️ *RẮC... RẮC!!* Sàn cầu dưới chân nứt toác dữ dội!")

	var tree := get_tree()
	if tree == null:
		return

	await tree.create_timer(0.20, false).timeout
	if not is_inside_tree():
		return

	# 2. SÀN CẦU SẬP! BrittleRailingFloor vỡ tan & cập nhật đồ họa mặt cầu
	_cracking = false
	queue_redraw()
	if not brittle_floor_path.is_empty():
		var floor_node := get_node_or_null(brittle_floor_path)
		if is_instance_valid(floor_node):
			if floor_node is CollisionObject2D:
				(floor_node as CollisionObject2D).collision_layer = 0
				(floor_node as CollisionObject2D).collision_mask = 0
			floor_node.queue_free()

	if gm:
		gm.set_meta("r10_railing_broken", true)
		gm.notice.emit("💥 *RẦM!!* CẦU SẬP! Lan can & mặt sàn gãy toác đưa Sam rơi xuống!")

	for prop in get_tree().get_nodes_in_group("r10_bridge_props"):
		if prop.has_method("set_brittle_broken"):
			prop.call("set_brittle_broken", true)

	_spawn_collapse_debris()

	# Đưa Sam rơi thẳng qua khe sập xuống tận đáy sâu dưới chân Trụ 3 (y ≈ 804)
	if is_instance_valid(_sam):
		_sam.global_position.x = global_position.x
		_sam.global_position.y += 12.0
		if _sam is CharacterBody2D:
			(_sam as CharacterBody2D).velocity = Vector2(0.0, 360.0)

	# Đảm bảo Neo đứng trên mặt cầu an toàn (mép Trụ 3, y = 372, x = 7420)
	if is_instance_valid(neo):
		if neo.has_method("revive"):
			neo.call("revive")
		neo.global_position = g_safe
		neo.set("bridge_cover_x_min", minf(g_min, g_max))
		neo.set("bridge_cover_x_max", maxf(g_min, g_max))
		neo.set("bridge_cover_y", g_safe.y)
		neo.set("facing", 1.0)
		neo.z_index = 10

	# 3. Sau 0.85s khi Sam rơi xuống tận đáy sông dưới chân Trụ 3 (y = 804): mở hội thoại Sam & Neo
	await tree.create_timer(0.85, false).timeout
	if not is_inside_tree():
		return

	if gm:
		gm.notice.emit("Sam (vọng lên): \"CẬU NGẮM TIẾP ĐI!\"")
	if is_instance_valid(neo) and neo.has_method("say_short"):
		neo.say_short(Loc.t("Sam! Bám vào các vách trụ công nghệ để nhảy lên! Dùng Găng Ma Sát bám tường!"), 6.0)

	var lines := PackedStringArray([
		"Sam (vọng từ dưới lên): \"CẬU NGẮM TIẾP ĐI!\"",
		"Neo (trên cầu gọi xuống): \"Sam! Bám vào các vách trụ công nghệ để nhảy lên! Dùng Găng Ma Sát bám tường!\"",
	])
	var box := DIALOGUE_BOX_SCRIPT.new()
	box.custom_final_button_text = "BÁM TƯỜNG LEO LÊN (J / Space) ✓"
	get_tree().root.add_child(box)
	box.open_dialogue("CẦU RỒNG SẬP — BÁM TRỤ LEO LÊN", lines, TEX_NEO, _sam)

func _spawn_collapse_debris() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	for i in range(7):
		var chunk := Polygon2D.new()
		chunk.polygon = PackedVector2Array([
			Vector2(-10, -4), Vector2(10, -4), Vector2(8, 4), Vector2(-8, 4)
		])
		chunk.color = Color(0.45, 0.34, 0.22, 0.95) if i % 2 == 0 else Color(0.24, 0.26, 0.36, 0.95)
		chunk.global_position = global_position + Vector2(float(i - 3) * 12.0, 6.0)
		chunk.rotation = float(i) * 0.35
		parent_node.add_child(chunk)
		var tw := chunk.create_tween()
		var target_pos := chunk.global_position + Vector2(float(i - 3) * 18.0, 165.0 + float(i % 3) * 18.0)
		tw.tween_property(chunk, "global_position", target_pos, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(chunk, "rotation", chunk.rotation + (2.4 if i % 2 == 0 else -2.4), 0.55)
		tw.tween_property(chunk, "modulate:a", 0.0, 0.25)
		tw.tween_callback(chunk.queue_free)

func _draw() -> void:
	if _triggered and not _cracking:
		return
	var col := Color(1.0, 0.35, 0.15) if _cracking else Color(0.55, 0.38, 0.22)
	draw_line(Vector2(-44, -2), Vector2(44, -2), col, 5.0)
	draw_line(Vector2(-24, -2), Vector2(-10, 12), Color(0.15, 0.08, 0.05), 2.5)
	draw_line(Vector2(8, -2), Vector2(26, 11), Color(0.15, 0.08, 0.05), 2.5)
	if _cracking:
		draw_line(Vector2(-40, 2), Vector2(-15, 22), Color(1.0, 0.65, 0.2), 2.2)
		draw_line(Vector2(12, 2), Vector2(35, 20), Color(1.0, 0.65, 0.2), 2.2)

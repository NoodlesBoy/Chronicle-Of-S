extends Node
## Ghi nhận boss đã bị hạ vào GameManager.defeated_bosses.
## Nếu boss đã bị hạ từ trước (quay lại phòng), boss được xoá ngay khi vào phòng.

@export var boss_path: NodePath
@export var boss_id := ""

func _ready() -> void:
	call_deferred("_bind")

func _bind() -> void:
	var boss := get_node_or_null(boss_path)
	var gm := get_node_or_null("/root/GameManager")
	if boss == null or gm == null or boss_id.is_empty():
		return
	var defeated: Dictionary = gm.get("defeated_bosses")
	if bool(defeated.get(boss_id, false)):
		boss.queue_free()
		return
	if boss.has_signal("defeated"):
		boss.connect("defeated", func() -> void:
			var d: Dictionary = gm.get("defeated_bosses")
			d[boss_id] = true)

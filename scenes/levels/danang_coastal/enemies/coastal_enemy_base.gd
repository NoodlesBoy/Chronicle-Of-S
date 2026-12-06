extends CharacterBody2D
class_name CoastalEnemyBase

## Shared base for Map 2 (Đà Nẵng) coastal enemies: HP, hit flash, cached player lookup, contact damage & death tween.
signal defeated

@export var max_hp: float = 22.0

var current_hp: float = 22.0
var _player_ref: Node2D = null
var _redraw_accum: float = 0.0

@onready var hurtbox: Area2D = get_node_or_null("Hurtbox") as Area2D
@onready var hitbox: Area2D = get_node_or_null("Hitbox") as Area2D

func _init_coastal_enemy(connect_hitbox: bool = true) -> void:
	add_to_group("enemies")
	current_hp = max_hp
	if connect_hitbox and hitbox != null:
		hitbox.body_entered.connect(_on_hitbox_body_entered)

func _get_player() -> Node2D:
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	return _player_ref

func _tick_redraw(delta: float, interval: float = 0.05) -> void:
	_redraw_accum += delta
	if _redraw_accum >= interval:
		_redraw_accum = 0.0
		queue_redraw()

func _flash_hit(flash_color: Color = Color(2.0, 2.0, 2.0, 1.0), peak_dur: float = 0.06, fade_dur: float = 0.1) -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate", flash_color, peak_dur)
	tw.tween_property(self, "modulate", Color.WHITE, fade_dur)

func _deal_player_contact(body: Node2D, dir: Vector2) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("take_hit"):
		body.take_hit(1.0, dir)
	elif body.has_method("take_damage"):
		body.take_damage(1)

func _finish_die(target_scale: Vector2 = Vector2(0.2, 0.2), scale_dur: float = 0.15, fade_dur: float = 0.18) -> void:
	if hurtbox != null:
		hurtbox.set_deferred("monitorable", false)
	if hitbox != null:
		hitbox.set_deferred("monitoring", false)
	defeated.emit()
	var tw := create_tween()
	tw.tween_property(self, "scale", target_scale, scale_dur)
	tw.parallel().tween_property(self, "modulate:a", 0.0, fade_dur)
	tw.tween_callback(queue_free)

func take_damage(dmg: float) -> void:
	take_hit(dmg, Vector2.ZERO)

func take_hit(_damage: float, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	pass

func _on_hitbox_body_entered(_body: Node2D) -> void:
	pass

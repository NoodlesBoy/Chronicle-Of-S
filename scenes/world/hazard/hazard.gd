extends Area2D

@export var instant_kill := false

func _feedback_kind() -> StringName:
	return &"trap"

func _ready() -> void:
	add_to_group(&"stance_hazard")
	body_entered.connect(func(body):
		if body.is_in_group("player"):
			if body.has_method("on_enter_hazard_zone"):
				if body.has_signal("impact_feedback"):
					body.call_deferred("on_enter_hazard_zone", instant_kill, _feedback_kind(), global_position)
				else:
					body.call_deferred("on_enter_hazard_zone", instant_kill)
			elif not instant_kill and body.has_method("take_hazard_damage"):
				body.call_deferred("take_hazard_damage", 1)
			else:
				body.call_deferred("die"))

extends Area2D

@export var instant_kill := false

func _ready() -> void:
	body_entered.connect(func(body):
		if body.is_in_group("player"):
			if body.has_method("on_enter_hazard_zone"):
				body.call_deferred("on_enter_hazard_zone", instant_kill)
			elif not instant_kill and body.has_method("take_hazard_damage"):
				body.call_deferred("take_hazard_damage", 1)
			else:
				body.call_deferred("die"))

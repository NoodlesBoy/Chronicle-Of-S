@tool
extends Node2D

@export var speed_scale: float = 1.0:
	set(v):
		speed_scale = v
		if has_node("AnimationPlayer"):
			$AnimationPlayer.speed_scale = v

func _ready() -> void:
	if has_node("AnimationPlayer"):
		var anim: AnimationPlayer = $AnimationPlayer
		anim.speed_scale = speed_scale
		if anim.has_animation("Attack2"):
			anim.play("Attack2")

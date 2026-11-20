extends RefCounted

const DURATION := 0.16
const TIMER_KEY := &"_enemy_hit_cooldown"

static func try_start(enemy: Node) -> bool:
	if enemy.has_meta(TIMER_KEY):
		var timer: SceneTreeTimer = enemy.get_meta(TIMER_KEY)
		if timer.time_left > 0.0:
			return false
	enemy.set_meta(TIMER_KEY, enemy.get_tree().create_timer(DURATION, false, true))
	return true

static func clear(enemy: Node) -> void:
	enemy.remove_meta(TIMER_KEY)

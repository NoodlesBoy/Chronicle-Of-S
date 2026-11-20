extends Area2D
class_name DamageableHurtbox

## Hurtbox dùng chung để nhận đòn đánh từ query_hits() của Sam (layer 4).
## Chuyển tiếp đòn đánh tới node cha thông qua hàm `receive_slash(damage, direction, hit_pos)`,
## `receive_hit(damage, direction, hit_pos)`, hoặc `take_hit(damage, direction)`.

@export var pogo_enabled: bool = true

func get_combat_id() -> int:
	var p := get_parent()
	return p.get_instance_id() if is_instance_valid(p) else get_instance_id()

func receive_sbeam_wave(dmg: int, dir: Vector2, hit_pos: Vector2) -> bool:
	var p := get_parent()
	if not is_instance_valid(p):
		return false
	if p.has_method("receive_sbeam_wave"):
		var res: Variant = p.call("receive_sbeam_wave", dmg, dir, hit_pos)
		return true if res == null else bool(res)
	return receive_hit(dmg, dir, hit_pos)

func receive_hit(dmg: int, dir: Vector2, hit_pos: Vector2) -> bool:
	var p := get_parent()
	if not is_instance_valid(p):
		return false
	if p.has_method("is_dead") and p.call("is_dead"):
		return false
	var prop_is_dead: Variant = p.get("is_dead")
	if prop_is_dead is bool and prop_is_dead:
		return false
	var prop_dead: Variant = p.get("dead")
	if prop_dead is bool and prop_dead:
		return false
	if p is EnemyCrabClaw or p is EnemyDroneJellyfish:
		if int(p.get("state")) == 3:
			return false
	elif p is EnemyFishLeaper:
		if int(p.get("state")) != 1:
			return false
	if p.has_method("receive_slash"):
		var res: Variant = p.call("receive_slash", dmg, dir, hit_pos)
		return true if res == null else bool(res)
	if p.has_method("receive_hit"):
		var res2: Variant = p.call("receive_hit", dmg, dir, hit_pos)
		return true if res2 == null else bool(res2)
	if p.has_method("take_hit"):
		p.call("take_hit", float(dmg), dir)
		return true
	return false

extends Node2D
## Finite cosmetic receipt. Rewards and acceptance stay owned by research_data.gd.
const DEFAULT_STYLE := preload("res://assets/vfx/world/polished_world.tres")
@export var style: Resource = DEFAULT_STYLE
var source_position := Vector2.ZERO
var reward_kind := "research_data"
var age := 0.0
var _actor: Node2D
var _last_target := Vector2.ZERO

func _ready() -> void:
	name = "PickupReceipt"
	add_to_group("world_vfx_transients")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	top_level = true
	z_index = 2
	_actor = get_parent() as Node2D
	if not is_instance_valid(_actor): queue_free(); return
	_last_target = _actor.global_position
	global_position = source_position
	if _actor.has_signal("respawned"): _actor.connect("respawned",queue_free)

func _process(dt: float) -> void:
	if get_tree().paused: return
	if not is_instance_valid(_actor) or style.pickup_gain <= 0.0:
		queue_free(); return
	if _actor.global_position.distance_squared_to(_last_target) > 250.0*250.0 or ("is_dead" in _actor and _actor.get("is_dead") == true):
		queue_free(); return
	_last_target = _actor.global_position
	age += dt
	if age >= maxf(style.pickup_duration,0.2): queue_free(); return
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(_actor): return
	var duration: float = maxf(style.pickup_duration,0.2)
	var u := clampf(age/duration,0.0,1.0)
	var gain: float = clampf(style.pickup_gain,0.0,1.0)
	var scale_gain: float = clampf(style.pickup_size,0.5,1.5)
	var tint := Color(0.48,0.88,1.0)
	if reward_kind == "experimental_gloves": tint = Color(0.40,1.0,0.78)
	elif reward_kind in ["ultimate_core","gold_chest"]: tint = Color(1.0,0.86,0.48)
	var dest := to_local(_actor.global_position+Vector2(0,-20))
	# Staggered thin fragments gather, leaving the character silhouette readable.
	for i in 7:
		var delay := float(i)*0.045
		var t := clampf((u-delay)/(1.0-delay),0.0,1.0)
		if t <= 0.0 or t >= 1.0: continue
		var offset := Vector2(sin(float(i)*2.4)*22.0,-8.0-float(i%3)*9.0)*scale_gain
		var control := dest*0.42+Vector2(sin(float(i)*1.7)*20.0,-42.0)*scale_gain
		var p := _curve(offset,control,dest,t)
		var tail := _curve(offset,control,dest,maxf(0.0,t-0.08))
		var alpha := sin(t*PI)*gain
		draw_line(tail,p,Color(tint,alpha*0.12),4.0*scale_gain,true)
		draw_line(tail,p,Color(tint,alpha*0.8),0.9*scale_gain,true)
		var tip := (p-tail).normalized()*3.0*scale_gain
		var cross := tip.orthogonal()*0.3
		draw_colored_polygon(PackedVector2Array([p+tip,p+cross,p-tip,p-cross]),Color(0.9,1.0,1.0,alpha*0.8))
	# A short vertical confirmation glint, no expanding ring or radial flare.
	var finish := sin(clampf((u-0.68)/0.32,0.0,1.0)*PI)*gain
	if finish > 0.0:
		draw_line(dest+Vector2(0,7),dest-Vector2(0,12),Color(tint,finish*0.12),5.0,true)
		draw_line(dest+Vector2(0,4),dest-Vector2(0,9),Color(0.85,1.0,1.0,finish*0.6),1.0,true)

func _curve(a: Vector2,b: Vector2,c: Vector2,t: float) -> Vector2:
	return a.lerp(b,t).lerp(b.lerp(c,t),t)

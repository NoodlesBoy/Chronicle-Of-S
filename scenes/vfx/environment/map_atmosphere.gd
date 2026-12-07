extends Node2D
## Art-aligned visual children only; all original maps/materials remain read-only.
const SURFACE := preload("res://scenes/vfx/environment/map_surface_activity.gdshader")
@export var style: Resource = preload("res://assets/vfx/world/polished_world.tres")
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready(): _apply_visibility()
var leak_clip: Resource = preload("res://assets/vfx/environment/user_lightning_preview/user_cyber_soft.tres")
var clock := 0.0
var layer: ColorRect
var room_kind := ""
var _room: WeakRef
var _backdrop: WeakRef
var _source: WeakRef
var _podium: WeakRef
var _back: Node2D
var _had_podium_draw := false

func _ready() -> void:
	# Alignment must follow an intro camera during pause; animation uses our clock.
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10
	_back = Node2D.new();_back.name = "SmallBackgroundLeak";_back.z_index = -14
	var ink := CanvasItemMaterial.new();ink.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD;ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_back.material = ink;_back.draw.connect(_draw_leak);add_child(_back)
	_apply_visibility()

func bind_room(room: Node2D, id: String) -> void:
	_dispose_layer()
	_room = weakref(room);room_kind = id.trim_prefix("Hanoi_")
	var bg := room.find_child(room_kind+"_CustomBackdrop",true,false)
	_backdrop = weakref(bg) if bg != null else null
	var podium := room.find_child("R01_Reactor_CapacitorPodium",true,false)
	_podium = weakref(podium) if podium != null else null
	_ensure_layer();_update_surface();_apply_visibility()

func _bg() -> Node2D:
	return _backdrop.get_ref() if _backdrop != null else null

func _running() -> bool:
	var room = _room.get_ref() if _room != null else null
	return enabled and style.atmosphere_enabled and is_instance_valid(room) and room.is_inside_tree() and not room.is_queued_for_deletion()

func _supported() -> bool:
	var bg := _bg()
	if not is_instance_valid(bg) or not bg.is_visible_in_tree() or not bg.use_new_concept_bg: return false
	var source = _source.get_ref() if _source != null else null
	if not is_instance_valid(source) or not source.is_visible_in_tree(): return false
	if room_kind == "R01":
		if not source.material is ShaderMaterial: return false
		if not source.material.get_shader_parameter("layer_texture") is Texture2D: return false
	return true

func _ensure_layer() -> void:
	var bg := _bg()
	if not is_instance_valid(bg) or not bg.visible or not bg.use_new_concept_bg:
		_dispose_layer()
		return
	var source: Node = bg.get_node_or_null("Near_Laboratory") if room_kind == "R01" else bg
	var old_source = _source.get_ref() if _source != null else null
	if is_instance_valid(layer) and old_source == source: return
	_dispose_layer()
	if source == null or not room_kind in ["R01","R02","R03"]: return
	_source = weakref(source)
	layer = ColorRect.new();layer.name = "MapSurfaceActivity";layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := ShaderMaterial.new();ink.shader = SURFACE;ink.resource_local_to_scene = true;layer.material = ink
	source.add_child(layer)
	ink.set_shader_parameter("mode",0 if room_kind == "R01" else (1 if room_kind == "R02" else 2))
	if room_kind != "R01":
		ink.set_shader_parameter("source_art",load("res://assets/Background/SquareSet/"+room_kind+"_square.png"))

func _update_surface() -> void:
	if not is_instance_valid(layer): return
	var bg := _bg()
	var source = _source.get_ref() if _source != null else null
	if not is_instance_valid(source): return
	var ink: ShaderMaterial = layer.material
	if room_kind == "R01":
		layer.position = Vector2.ZERO;layer.size = source.size
		if source.material is ShaderMaterial:
			ink.set_shader_parameter("source_art",source.material.get_shader_parameter("layer_texture"))
			for key in ["uv_scale","camera_shift","vertical_origin"]:
				ink.set_shader_parameter(key,source.material.get_shader_parameter(key))
	else:
		layer.position = bg.zone_rect.position;layer.size = bg.zone_rect.size
	ink.set_shader_parameter("clock",clock)
	ink.set_shader_parameter("cold_gain",style.cryo_cold_gain)
	ink.set_shader_parameter("frost_gain",style.condensation_gain)
	ink.set_shader_parameter("scan_gain",style.analysis_scan_gain)
	ink.set_shader_parameter("server_gain",style.server_activity_gain)

func _apply_visibility() -> void:
	var vis_now := _running()
	var art_active := vis_now and _supported()
	var changed := vis_now != visible
	visible = vis_now
	if is_instance_valid(layer): layer.visible = art_active
	if is_instance_valid(_back): _back.visible = art_active
	var podium_active: bool = vis_now and room_kind == "R01" and float(style.podium_pulse_gain) > 0.0 and _podium != null and is_instance_valid(_podium.get_ref())
	if changed or podium_active or _had_podium_draw:
		_had_podium_draw = podium_active
		queue_redraw()

func _process(dt: float) -> void:
	_ensure_layer()
	if _running() and not get_tree().paused: clock += dt*style.atmosphere_speed
	var sup := _supported()
	if sup:
		_update_surface()
	_apply_visibility()
	if sup and is_instance_valid(_back):
		_back.queue_redraw()

func _dispose_layer() -> void:
	if is_instance_valid(layer):
		if layer.get_parent() != null: layer.get_parent().remove_child(layer)
		if not layer.is_queued_for_deletion(): layer.queue_free()
	layer = null;_source = null

func _exit_tree() -> void: _dispose_layer()

func _draw() -> void:
	if not _running() or room_kind != "R01" or style.podium_pulse_gain <= 0.0: return
	var podium = _podium.get_ref() if _podium != null else null
	if not is_instance_valid(podium) or not podium.is_visible_in_tree(): return
	var polygon: PackedVector2Array = podium.polygon
	var best_y := INF
	var a := Vector2.ZERO;var b := Vector2.ZERO
	for i in polygon.size():
		var start := polygon[i];var end := polygon[(i+1)%polygon.size()]
		if absf(start.y-end.y) < 1.0 and absf(end.x-start.x) > 60.0 and start.y < best_y:
			best_y = start.y;a = to_local(podium.to_global(start));b = to_local(podium.to_global(end))
	var phase := fposmod(clock,8.0)/1.4
	if best_y == INF or phase >= 1.0: return
	var head := a.lerp(b,phase)-Vector2(0,0.8)
	var tail := a.lerp(b,maxf(0.0,phase-38.0/maxf(a.distance_to(b),1.0)))-Vector2(0,0.8)
	var power: float = sin(phase*PI)*style.podium_pulse_gain
	draw_line(tail,head,Color(0.45,0.92,1.0,power*0.12),5.0,true)
	draw_line(tail,head,Color(0.72,0.98,1.0,power),1.0,true)

func sample_leak(at: float, view: Rect2) -> Dictionary:
	if not _running() or not _supported() or room_kind != "R03" or style.background_arc_gain <= 0.0: return {}
	var period: float = maxf(8.0,style.background_arc_period)
	var phase := fposmod(at,period)-1.0
	if phase < 0.0 or phase >= 0.9: return {}
	var side := floori(at/period)%2
	var uv := Vector2(0.115,0.49) if side == 0 else Vector2(0.90,0.55)
	var bg := _bg()
	var at_world: Vector2 = bg.to_global(bg.zone_rect.position+bg.zone_rect.size*uv)
	var region := Rect2(at_world-Vector2(52,29),Vector2(104,58))
	if not view.intersects(region): return {}
	return {"at":at_world,"phase":phase,"angle":-0.48 if side == 0 else 0.55}

func _draw_leak() -> void:
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	var screen := get_viewport_rect()
	var p1 := inverse*screen.position;var p2 := inverse*screen.end
	var sample := sample_leak(clock,Rect2(p1,p2-p1).abs())
	if sample.is_empty(): return
	_back.draw_set_transform(_back.to_local(sample.at),sample.angle)
	leak_clip.draw_additive(_back,Rect2(-44,-21,88,42),sample.phase,0.9,style.background_arc_gain,false)
	_back.draw_set_transform(Vector2.ZERO)

extends Node2D
## Light-only coverage on existing surfaces. Never mutates map/actor/physics state.
const Style := preload("res://scenes/vfx/environment/electrical_field_style.gd")
@export var style: Style = preload("res://assets/vfx/world/balanced_electrical_field.tres")
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready(): _apply_enabled()
var led_sites: Array[Dictionary] = []
var spark_sites: Array[Dictionary] = []
var bolt_sites: Array[Dictionary] = []
var clock := 0.0
var _room_ref: WeakRef
var _back: Node2D
var _poll := 0.0
var _signature := 0
var _active := {"sparks":[],"bolts":[]}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("room_electrical_fields")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ink := CanvasItemMaterial.new()
	ink.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ink.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = ink
	_back = Node2D.new()
	_back.name = "BackgroundDischarges"
	_back.z_index = -1
	_back.material = ink
	_back.draw.connect(_draw_background)
	add_child(_back)
	_apply_enabled()

func bind_room(room: Node2D, _regions: Array) -> void:
	_room_ref = weakref(room)
	refresh()

func _running() -> bool:
	if not enabled or style == null or not style.enabled or _room_ref == null: return false
	var room = _room_ref.get_ref()
	return is_instance_valid(room) and room.is_inside_tree() and not room.is_queued_for_deletion()

func _apply_enabled() -> void:
	visible = _running()
	if not visible: _active = {"sparks":[],"bolts":[]}
	queue_redraw()
	if is_instance_valid(_back): _back.queue_redraw()

func refresh() -> void:
	if style == null: style = preload("res://assets/vfx/world/balanced_electrical_field.tres")
	led_sites.clear(); spark_sites.clear(); bolt_sites.clear()
	_active = {"sparks":[],"bolts":[]}
	if _room_ref != null and is_instance_valid(_room_ref.get_ref()):
		var room: Node2D = _room_ref.get_ref()
		var bodies := room.find_children("*","StaticBody2D",true,false)
		# Give thin/moving platforms coverage before adding long floor/wall strips.
		for body in bodies:
			if body.has_method("can_drop_through") and "size" in body:
				var half: Vector2 = body.size*0.5
				_add_edge(body,Vector2(-half.x+12,-half.y+2),Vector2(half.x-12,-half.y+2))
				_add_path_edge(body,Vector2(-half.x+12,-half.y+2),Vector2(half.x-12,-half.y+2),true)
		for body in bodies:
			var source_script: Script = body.get_script()
			if source_script == null or not source_script.resource_path.ends_with("/terrain_polygon.gd"): continue
			var polygon: PackedVector2Array = body.get("polygon")
			for i in polygon.size():
				var a := polygon[i]
				var b := polygon[(i+1)%polygon.size()]
				var delta := b-a
				if absf(delta.y) < 0.5 and delta.x >= 160.0:
					_add_edge(body,a+Vector2(0,2),b+Vector2(0,2))
					var label := String(body.name).to_lower()
					if not label.contains("ceiling") and not label.contains("spike") and not label.contains("pit"):
						_add_path_edge(body,a+Vector2(0,2),b+Vector2(0,2),false)
				elif absf(delta.x) < 0.5 and absf(delta.y) >= 200.0:
					_add_edge(body,a,b)
		for i in led_sites.size():
			if i%3 == 1: spark_sites.append(led_sites[i])
	_signature = style.signature()
	_apply_enabled()

func _add_path_edge(source: Node2D, a: Vector2, b: Vector2, platform: bool) -> void:
	var distance := a.distance_to(b)
	if distance < 48.0: return
	var count := clampi(ceili(distance/maxf(style.bolt_spacing,200.0)),1,2 if platform else 32)
	for i in count:
		if bolt_sites.size() >= 96: return
		var surface := a.lerp(b,(float(i)+0.5)/float(count))
		bolt_sites.append({"owner":weakref(source),"surface_at":surface,
			"at":surface+Vector2(0,-26),"axis":(b-a).normalized(),
			"length":clampf(minf(style.bolt_length,distance/float(count)*0.85),55.0,145.0),
			"platform":platform,"index":bolt_sites.size()})

func _add_edge(source: Node2D, a: Vector2, b: Vector2) -> void:
	var distance := a.distance_to(b)
	if distance < 48.0: return
	var count := clampi(ceili(distance/maxf(style.led_spacing,250.0)),1,8)
	for i in count:
		if led_sites.size() >= 72: return
		led_sites.append({"owner":weakref(source),"at":a.lerp(b,(float(i)+0.5)/float(count)),
			"axis":(b-a).normalized(),"length":minf(style.led_length,distance/float(count)*0.52),
			"index":led_sites.size()})

func _site_valid(site: Dictionary) -> bool:
	var source = site.owner.get_ref()
	return is_instance_valid(source) and source.is_inside_tree() and not source.is_queued_for_deletion() and source.is_visible_in_tree()

func site_transform(site: Dictionary) -> Transform2D:
	var source: Node2D = site.owner.get_ref()
	return global_transform.affine_inverse()*source.global_transform*Transform2D(Vector2(site.axis).angle(),site.at)

func bolt_pose(site: Dictionary, cycle: int) -> Dictionary:
	var variant := posmod(int(site.index)+cycle*2,maxi(style.bolt_angles.size(),1))
	var degrees: float = clampf(style.bolt_angles[variant],-85.0,85.0) if not style.bolt_angles.is_empty() else 0.0
	var factor := 0.78 if absf(degrees) > 70.0 else (0.9 if absf(degrees) > 45.0 else 1.0)
	var length: float = maxf(45.0,site.length*factor)
	var height: float = length*style.bolt_clip.content_size.y/style.bolt_clip.content_size.x
	var mirrored := style.bolt_mirror and posmod(int(site.index)+cycle,2) == 1
	var rotation := Transform2D(deg_to_rad(degrees),Vector2.ZERO)
	if mirrored: rotation *= Transform2D(Vector2(-1,0),Vector2(0,1),Vector2.ZERO)
	var top: float = -height*style.bolt_clip.pivot_y
	var down := -INF
	for corner in [Vector2(-length*0.5,top),Vector2(length*0.5,top),Vector2(length*0.5,top+height),Vector2(-length*0.5,top+height)]:
		down = maxf(down,(rotation*corner).y)
	var origin: Vector2 = site.surface_at+Vector2(0,-8.0-down)
	var source: Node2D = site.owner.get_ref()
	var transform := global_transform.affine_inverse()*source.global_transform*Transform2D(0,origin)*rotation
	return {"transform":transform,"length":length,"height":height,"angle_degrees":degrees,"mirrored":mirrored}

func view_bounds() -> Rect2:
	return get_global_transform_with_canvas().affine_inverse()*get_viewport_rect()

func sample_activity(at_time: float, view: Rect2) -> Dictionary:
	var sparks: Array[Dictionary] = []
	var bolts: Array[Dictionary] = []
	var nearby := view.grow(80)
	if style.spark_gain > 0.0:
		for i in spark_sites.size():
			var site := spark_sites[i]
			if not _site_valid(site): continue
			var center := site_transform(site).origin
			if not nearby.has_point(center): continue
			var period := maxf(4.0,style.spark_period)*(0.88+fposmod(float(i)*0.618,1.0)*0.3)
			var phase := fposmod(at_time+float(i)*1.739,period)
			if phase < style.spark_lifetime:
				sparks.append({"site":site,"phase":phase,"distance":center.distance_squared_to(view.get_center())})
	if style.bolt_gain > 0.0 and style.bolt_clip != null:
		for site in bolt_sites:
			if not _site_valid(site): continue
			var period := maxf(style.bolt_period,3.5)+float(site.index%3)*0.65
			var time := at_time+float(site.index)*4.71
			var phase := fposmod(time,period)
			if phase < style.bolt_lifetime:
				var pose := bolt_pose(site,int(floorf(time/period)))
				var center: Vector2 = pose.transform.origin
				if nearby.has_point(center):
					bolts.append({"site":site,"phase":phase,"pose":pose,"distance":center.distance_squared_to(view.get_center())})
	sparks.sort_custom(func(a,b): return a.distance < b.distance)
	bolts.sort_custom(func(a,b): return a.distance < b.distance)
	var spaced: Array[Dictionary] = []
	for pulse in bolts:
		if spaced.size() >= clampi(style.bolt_cap,0,3): break
		var separate := true
		for previous in spaced:
			if Vector2(pulse.pose.transform.origin).distance_to(previous.pose.transform.origin) < maxf(style.bolt_min_distance,100.0):
				separate = false
				break
		if separate: spaced.append(pulse)
	return {"sparks":sparks.slice(0,clampi(style.spark_cap,0,2)),"bolts":spaced}

func _process(dt: float) -> void:
	if style == null: refresh()
	_poll += dt
	if _poll >= 0.2:
		_poll = 0.0
		if _signature != style.signature(): refresh()
	_apply_enabled()
	if not _running(): return
	clock += dt
	_active = sample_activity(clock,view_bounds())
	queue_redraw()
	_back.queue_redraw()

func _draw() -> void:
	if not _running(): return
	var view := view_bounds().grow(100)
	for site in led_sites:
		if not _site_valid(site): continue
		var transform := site_transform(site)
		if not view.has_point(transform.origin): continue
		draw_set_transform_matrix(transform)
		var gain: float = style.led_gain*(0.84+sin(clock*0.9+float(site.index)*1.9)*0.16)
		var length: float = site.length
		if style.led_clip != null:
			var height: float = length*style.led_clip.content_size.y/style.led_clip.content_size.x
			style.led_clip.draw_additive(self,Rect2(-length*0.5,-height*style.led_clip.pivot_y,length,height),clock+float(site.index)*0.61,style.led_clip.duration,gain)
		else:
			draw_line(Vector2(-length*0.5,0),Vector2(length*0.5,0),Color(0.25,0.9,1,gain*0.12),5.0,true)
			draw_line(Vector2(-length*0.5,0),Vector2(length*0.5,0),Color(0.7,0.97,1,gain),1.0,true)
	for pulse in _active.sparks:
		var site: Dictionary = pulse.site
		if not _site_valid(site): continue
		draw_set_transform_matrix(site_transform(site))
		var length: float = minf(site.length*0.8,58.0)
		if style.spark_clip != null:
			var height: float = length*style.spark_clip.content_size.y/style.spark_clip.content_size.x
			style.spark_clip.draw_additive(self,Rect2(-length*0.5,-height*style.spark_clip.pivot_y,length,height),pulse.phase,style.spark_lifetime,style.spark_gain,false)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_background() -> void:
	if not _running() or style.bolt_clip == null: return
	for pulse in _active.bolts:
		var site: Dictionary = pulse.site
		if not _site_valid(site): continue
		var pose: Dictionary = pulse.pose
		_back.draw_set_transform_matrix(pose.transform)
		var clip = style.bolt_clip
		var length: float = pose.length
		var height: float = pose.height
		clip.draw_additive(_back,Rect2(-length*0.5,-height*clip.pivot_y,length,height),pulse.phase,style.bolt_lifetime,style.bolt_gain,false)
	_back.draw_set_transform_matrix(Transform2D.IDENTITY)

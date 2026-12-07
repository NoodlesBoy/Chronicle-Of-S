@tool
extends Node2D
## Render-only accents. No fixture art, fan, hardware, collision or actor state writes.
const Style := preload("res://scenes/vfx/environment/environment_overlay_style.gd")
const FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")
const MIST := preload("res://scenes/vfx/environment/lab_mist.gdshader")
@export var style: Style = preload("res://assets/vfx/world/default_environment_overlay.tres")
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready(): _apply_enabled()
@export_flags("LED accent","Small arc","Falling dust","Air drift") var layers := 15
@export var area := Rect2(-10,-500,900,500)
@export var floor_mist_enabled := true
@export var phase_offset := 0.0
@export var light_origin := Vector2(60,8)
@export var arc_origin := Vector2(500,8)
@export var arc_endpoint := Vector2(34,0)
@export var dust_source := Vector2(400,-740)
var clock := 0.0
var _poll := 0.0
var _cull_poll := 0.15
var _web_redraw_accum := 0.0
var _in_view := true
var _had_overlay_draw := false
var _signature := 0
var _owned_inks: Dictionary = {}
var _bound_clips: Array = []
var _is_headless := false
@onready var _light_accent: Node2D = $LightAccent
@onready var _ceiling_dust: GPUParticles2D = $CeilingDust
@onready var _air_draft: GPUParticles2D = $AirDraft
@onready var _distant_haze: MeshInstance2D = $DistantHaze
@onready var _floor_mist: MeshInstance2D = $FloorMist
static var _shared_add_mat: CanvasItemMaterial
static var _grit_pm_cache: Dictionary = {}
static var _air_pm_cache: Dictionary = {}

func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if _shared_add_mat == null:
		_shared_add_mat = CanvasItemMaterial.new()
		_shared_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_shared_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _shared_add_mat
	clock = phase_offset
	$CeilingDust.draw.connect(_draw_flow_dust)
	refresh()

func _apply_enabled() -> void:
	var active: bool = enabled and style != null and style.enabled
	visible = active
	for child in get_children(): child.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	$LightAccent.visible = (layers & 1) != 0
	$CeilingDust.emitting = active and (layers & 4) != 0 and style.approved_dust_clip == null and style.dust_gain > 0.0 and _dust_active()
	$AirDraft.emitting = active and (layers & 8) != 0 and style.draft_gain > 0.0

func refresh() -> void:
	if not is_node_ready(): return
	if style == null: style = preload("res://assets/vfx/world/default_environment_overlay.tres")
	$LightAccent.position = light_origin
	$LightAccent.length = style.light_length
	$LightAccent.tint = style.tint
	$LightAccent.intensity = 0.0 if style.approved_led_clip != null else style.light_gain*light_level(clock)
	$LightAccent.thickness = 0.8+style.effect_scale*0.4
	$LightAccent.halo_width = 10.0+style.effect_scale*7.0
	var dust := $CeilingDust as GPUParticles2D
	dust.position = dust_source
	dust.amount = clampi(style.dust_count,1,24)
	dust.lifetime = 6.0
	dust.preprocess = 0.0
	dust.texture = FACTORY.glint_texture()
	dust.material = FACTORY._canvas_material(false)
	var grit_key := hash([style.dust_gain, style.dust_size])
	var grit: ParticleProcessMaterial = _grit_pm_cache.get(grit_key)
	if grit == null:
		grit = FACTORY._build_process_material(Color(0.85,0.93,0.94,style.dust_gain))
		grit.direction = Vector3(0,1,0)
		grit.spread = 20.0
		grit.gravity = Vector3(2,58,0)
		grit.initial_velocity_min = 5.0
		grit.initial_velocity_max = 13.0
		grit.scale_min = style.dust_size*0.5
		grit.scale_max = style.dust_size
		grit.scale_3d_min = Vector3(1,0.45,1)
		grit.scale_3d_max = Vector3(1.5,0.7,1)
		grit.angle_min = -110.0
		grit.angle_max = 110.0
		grit.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		grit.emission_box_extents = Vector3(65,2,0)
		_grit_pm_cache[grit_key] = grit
	dust.process_material = grit
	dust.visibility_rect = Rect2(-140,-20,280,1300)
	var draft := $AirDraft as GPUParticles2D
	draft.position = Vector2(area.get_center().x,-150)
	draft.amount = clampi(style.draft_count,1,24)
	draft.lifetime = 2.7
	draft.preprocess = 0.0
	draft.texture = FACTORY.glint_texture()
	draft.material = FACTORY._canvas_material(false)
	var air_key := hash([style.draft_gain, style.draft_speed, style.draft_size, roundi(area.size.x)])
	var air: ParticleProcessMaterial = _air_pm_cache.get(air_key)
	if air == null:
		air = FACTORY._build_process_material(Color(0.82,0.94,1.0,style.draft_gain))
		air.direction = Vector3(1,0.04,0)
		air.spread = 7.0
		air.particle_flag_align_y = true
		air.initial_velocity_min = 65.0*style.draft_speed
		air.initial_velocity_max = 110.0*style.draft_speed
		air.scale_min = style.draft_size*0.6
		air.scale_max = style.draft_size
		air.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		air.emission_box_extents = Vector3(area.size.x*0.25,45,0)
		_air_pm_cache[air_key] = air
	draft.process_material = air
	draft.visibility_rect = Rect2(-area.size.x*0.5,-140,area.size.x+600,300)
	var haze := _quad($DistantHaze,area,false)
	haze.set_shader_parameter("opacity",style.haze_opacity)
	var floor_height: float = 64.0*style.floor_height_scale
	var low := _quad($FloorMist,Rect2(area.position.x,4.0-floor_height,area.size.x,floor_height),true)
	low.set_shader_parameter("opacity",style.floor_opacity if floor_mist_enabled else 0.0)
	if style.approved_dust_clip != null:
		var dust_ink := ShaderMaterial.new()
		style.approved_dust_clip.configure(dust_ink)
		dust.material = dust_ink
		dust.visibility_rect = _flow_dust_rect()
	if style.approved_mist_clip != null:
		style.approved_mist_clip.configure(low,true)
	_bound_clips = _clip_bindings()
	_update_flow_clips()
	_signature = style.signature()
	_apply_enabled()

func _quad(node: MeshInstance2D, region: Rect2, floor_mist: bool) -> ShaderMaterial:
	var mesh := QuadMesh.new()
	mesh.size = region.size
	node.mesh = mesh
	node.position = region.get_center()
	if node.material == null or _owned_inks.get(node.get_instance_id()) != node.material:
		var own: ShaderMaterial = node.material.duplicate() if node.material is ShaderMaterial else ShaderMaterial.new()
		own.resource_local_to_scene = true
		node.material = own
		_owned_inks[node.get_instance_id()] = own
	var ink := node.material as ShaderMaterial
	ink.shader = MIST
	ink.set_shader_parameter("tint",Color(0.5,0.72,0.78))
	ink.set_shader_parameter("floor_mist",floor_mist)
	ink.set_shader_parameter("speed",style.mist_speed)
	return ink

func _dust_active() -> bool:
	return fposmod(clock+1.6,maxf(style.dust_period,3.0)) < minf(style.dust_burst,style.dust_period*0.75)

func light_level(at_time: float) -> float:
	var t := fposmod(at_time+2.5,maxf(style.flicker_period,4.0))/maxf(style.flicker_period,4.0)
	if t < 0.77: return 0.96+0.04*sin(at_time*0.7)
	if t < 0.79: return 0.25
	if t < 0.815: return 0.82
	if t < 0.835: return 0.38
	if t < 0.86: return 0.95
	if t < 0.885: return 0.22
	return 0.88+(t-0.885)/0.115*0.12

func arc_active() -> bool:
	return arc_strength() > 0.05

func arc_strength() -> float:
	var phase := fposmod(clock*style.clip_speed if style.approved_arc_clip != null else clock,maxf(style.arc_period,2.0))
	if style.approved_arc_clip != null: return 1.0 if phase < 0.9 else 0.0
	if phase < 0.16: return 1.0-phase/0.16*0.4
	if phase >= 0.23 and phase < 0.36: return 0.85*(1.0-smoothstep(0.23,0.36,phase))
	return 0.0

func _is_near_camera() -> bool:
	if Engine.is_editor_hint() or not is_inside_tree():
		return true
	var vp := get_viewport()
	if vp == null:
		return true
	var inv := get_global_transform_with_canvas().affine_inverse()
	var vr := vp.get_visible_rect()
	var p0 := inv * vr.position
	var p1 := inv * (vr.position + vr.size)
	var local_view := Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), Vector2(absf(p1.x - p0.x), absf(p1.y - p0.y))).grow(640.0)
	return local_view.intersects(area.grow(180.0))

func _clips_changed() -> bool:
	return (
		_bound_clips.size() != 4
		or _bound_clips[0] != style.approved_arc_clip
		or _bound_clips[1] != style.approved_led_clip
		or _bound_clips[2] != style.approved_dust_clip
		or _bound_clips[3] != style.approved_mist_clip
	)

func _process(dt: float) -> void:
	if style == null: refresh()
	# Zero-allocation clip check so runtime assignments take effect immediately without Array churn.
	if _clips_changed(): refresh()
	_poll += dt
	if _poll >= 0.2:
		_poll = 0.0
		if _signature != style.signature(): refresh()
	if not enabled or not style.enabled: return
	clock += dt
	if not Engine.is_editor_hint() and not _is_headless:
		_cull_poll += dt
		if _cull_poll >= 0.12:
			_cull_poll = 0.0
			var now_in_view := _is_near_camera()
			if now_in_view != _in_view:
				_in_view = now_in_view
				_distant_haze.visible = _in_view
				_floor_mist.visible = _in_view and floor_mist_enabled
				_light_accent.visible = _in_view and (layers & 1) != 0
				if _light_accent.has_method("_refresh_light"):
					_light_accent.call("_refresh_light")
				if not _in_view:
					_ceiling_dust.emitting = false
					_air_draft.emitting = false
		if not _in_view:
			return
	_light_accent.intensity = 0.0 if style.approved_led_clip != null else style.light_gain*light_level(clock)
	_ceiling_dust.emitting = (layers & 4) != 0 and style.approved_dust_clip == null and style.dust_gain > 0.0 and _dust_active()
	var gust := sin(clock*1.5)*0.65+sin(clock*0.61+1.7)*0.35
	_air_draft.speed_scale = 1.0+gust*style.gust_strength
	_air_draft.amount_ratio = 1.0-style.gust_strength*0.5+gust*style.gust_strength*0.5
	if _distant_haze.material != null:
		(_distant_haze.material as ShaderMaterial).set_shader_parameter("clock",clock)
	if _floor_mist.material != null:
		var fm := _floor_mist.material as ShaderMaterial
		fm.set_shader_parameter("clock",clock)
		fm.set_shader_parameter("opacity",style.floor_opacity*(0.9+0.1*sin(clock*0.8)) if floor_mist_enabled else 0.0)
	_update_flow_clips()
	var wants_draw: bool = (style.approved_led_clip != null and (layers & 1) != 0) or ((layers & 2) != 0 and arc_active())
	if wants_draw:
		_had_overlay_draw = true
		if OS.has_feature("web") and not ((layers & 2) != 0 and arc_active()):
			_web_redraw_accum += dt
			if _web_redraw_accum >= 0.066:
				_web_redraw_accum = 0.0
				queue_redraw()
		else:
			queue_redraw()
	elif _had_overlay_draw:
		_had_overlay_draw = false
		queue_redraw()

func _draw() -> void:
	if style == null or not enabled or not style.enabled: return
	if style.approved_led_clip != null and (layers & 1) != 0:
		var clip = style.approved_led_clip
		var extent := Vector2(style.light_length,style.light_length*clip.content_size.y/clip.content_size.x)
		clip.draw_additive(self,Rect2(light_origin-Vector2(0,extent.y*clip.pivot_y),extent),clock*style.clip_speed,style.flicker_period,style.light_gain)
	if (layers & 2) == 0 or not arc_active(): return
	if style.approved_arc_clip != null:
		var clip = style.approved_arc_clip
		var extent := Vector2(arc_endpoint.length()*style.effect_scale,arc_endpoint.length()*style.effect_scale*clip.content_size.y/clip.content_size.x)
		draw_set_transform(arc_origin,arc_endpoint.angle())
		clip.draw_additive(self,Rect2(Vector2(0,-extent.y*clip.pivot_y),extent),fposmod(clock*style.clip_speed,maxf(style.arc_period,2.0)),0.9,style.arc_gain,false)
		draw_set_transform(Vector2.ZERO)
		return
	var end := arc_endpoint*style.effect_scale
	var axis := end.normalized().orthogonal()
	var power := arc_strength()*style.arc_gain
	var points := PackedVector2Array()
	for i in 13:
		var t := float(i)/12.0
		var wobble := sin(float(i)*7.3+floorf(clock*35.0)*2.1)*sin(t*PI)*(1.0+style.effect_scale)
		points.append(arc_origin+end*t+axis*wobble)
	var glow_size := Vector2(end.length()*1.4,18.0*style.effect_scale)
	draw_texture_rect(FACTORY.soft_texture(),Rect2(arc_origin+end*0.5-glow_size*0.5,glow_size),false,Color(style.tint,style.glow_gain*power))
	draw_polyline(points,Color(style.tint,power*0.15),3.0+style.effect_scale*2.0,true)
	draw_polyline(points,Color(0.85,1,1,power*0.95),0.65+style.effect_scale*0.22,true)
	for i in [4,8]:
		var sign_y := 1.0 if i == 4 else -1.0
		var branch := PackedVector2Array([points[i],points[i]+end*0.05+axis*sign_y*4.0*style.effect_scale,points[i]+end*0.14+axis*sign_y*7.0*style.effect_scale])
		draw_polyline(branch,Color(style.tint,power*0.65),0.8,true)

func _update_flow_clips() -> void:
	if style.approved_mist_clip != null:
		style.approved_mist_clip.update(_floor_mist.material,clock*style.clip_speed,style.approved_mist_clip.duration,style.floor_opacity/0.26 if floor_mist_enabled else 0.0)
	if style.approved_dust_clip != null:
		style.approved_dust_clip.update(_ceiling_dust.material,clock*style.clip_speed,style.approved_dust_clip.duration,style.dust_gain if (layers & 4) != 0 else 0.0)
		_ceiling_dust.queue_redraw()

func _draw_flow_dust() -> void:
	if style == null or style.approved_dust_clip == null or not enabled or not style.enabled or (layers & 4) == 0: return
	if _bound_clips != _clip_bindings() or not $CeilingDust.material is ShaderMaterial: return
	var clip = style.approved_dust_clip
	$CeilingDust.draw_texture_rect(clip.atlas,_flow_dust_rect(),false)

func _flow_dust_rect() -> Rect2:
	var clip = style.approved_dust_clip
	var height := maxf(100.0,-dust_source.y)
	var width := minf(area.size.x,height*clip.content_size.x/clip.content_size.y*style.video_dust_scale)
	return Rect2(-width*0.5,0,width,height)

func _clip_bindings() -> Array:
	return [style.approved_arc_clip,style.approved_led_clip,style.approved_dust_clip,style.approved_mist_clip]

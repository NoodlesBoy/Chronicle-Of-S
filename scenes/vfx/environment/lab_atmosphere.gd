@tool
extends Node2D
## Native, local R02 atmosphere. All new effects can be removed with one toggle.
const Style := preload("res://scenes/vfx/environment/lab_atmosphere_style.gd")
const FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")
const MIST := preload("res://scenes/vfx/environment/lab_mist.gdshader")
const SHAFTS := preload("res://scenes/vfx/environment/lab_shafts.gdshader")
const SPILL := preload("res://scenes/vfx/environment/lab_spill.gdshader")
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready(): _apply_enabled()
@export var style: Style = preload("res://assets/vfx/world/r02_lab_atmosphere.tres")
@export_group("Placement - relative to floor origin")
@export var haze_rect := Rect2(-230,-440,610,440)
@export var floor_rect := Rect2(8,-26,346,30)
@export var shaft_a_start := Vector2(-180,-380)
@export var shaft_a_end := Vector2(100,-20)
@export var shaft_b_start := Vector2(80,-430)
@export var shaft_b_end := Vector2(260,-50)
@export var led_position := Vector2(60,12)
@export var led_length := 150.0
@export var vent_position := Vector2(224,-10)
@export var puddle_position := Vector2(280,-2)
var clock := 0.0
var _poll := 0.0
var _web_led_accum := 0.0
var _signature := 0
var _quad_materials: Dictionary = {}
var _bound_clips: Array = []
static var _point_tex_cache: Dictionary = {}
static var _dust_pm_cache: Dictionary = {}
static var _vapor_pm_cache: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	$LED.draw.connect(_draw_flow_led)
	refresh()

func _apply_enabled() -> void:
	if style == null: style = preload("res://assets/vfx/world/r02_lab_atmosphere.tres")
	visible = enabled
	$BeamDust.emitting = enabled and style.dust_gain > 0.0 and style.approved_shafts_clip == null
	$VentSteam.emitting = enabled and style.steam_gain > 0.0 and fmod(clock,maxf(style.steam_period,2.5)) < 0.7
	$Water.enabled = enabled
	if not enabled: $Water.reset_water()

func _quad(node: MeshInstance2D, rect: Rect2, shader: Shader) -> ShaderMaterial:
	var quad := QuadMesh.new()
	quad.size = rect.size
	node.mesh = quad
	node.position = rect.get_center()
	# @tool children may have serialized materials after an artist saves the scene.
	# Own one copy per node, including preassigned materials and live replacements.
	if node.material == null or _quad_materials.get(node.get_instance_id()) != node.material:
		var own: ShaderMaterial = node.material.duplicate() if node.material is ShaderMaterial else ShaderMaterial.new()
		own.resource_local_to_scene = true
		node.material = own
		_quad_materials[node.get_instance_id()] = own
	var ink := node.material as ShaderMaterial
	ink.shader = shader
	return ink

func refresh() -> void:
	if not is_node_ready(): return
	if style == null: style = preload("res://assets/vfx/world/r02_lab_atmosphere.tres")
	var haze := _quad($DistantHaze,haze_rect,MIST)
	haze.set_shader_parameter("tint",style.haze_tint)
	haze.set_shader_parameter("opacity",style.haze_opacity)
	haze.set_shader_parameter("speed",style.drift_speed)
	# Grow up from the floor rather than lowering the walking edge into the mist.
	var floor_size := Vector2(floor_rect.size.x,floor_rect.size.y*style.floor_height_scale)
	var floor_region := Rect2(Vector2(floor_rect.position.x,floor_rect.end.y-floor_size.y),floor_size)
	var floor_mist := _quad($FloorMist,floor_region,MIST)
	floor_mist.set_shader_parameter("tint",style.haze_tint.lightened(0.15))
	floor_mist.set_shader_parameter("opacity",style.floor_opacity)
	floor_mist.set_shader_parameter("speed",style.drift_speed)
	floor_mist.set_shader_parameter("floor_mist",true)
	var shafts := _quad($LightShafts,haze_rect,SHAFTS)
	shafts.set_shader_parameter("tint",style.light_tint)
	shafts.set_shader_parameter("gain",style.shaft_gain)
	shafts.set_shader_parameter("width_scale",style.shaft_width)
	shafts.set_shader_parameter("origin",haze_rect.position)
	shafts.set_shader_parameter("extent",haze_rect.size)
	shafts.set_shader_parameter("start_a",shaft_a_start)
	shafts.set_shader_parameter("end_a",shaft_a_end)
	shafts.set_shader_parameter("start_b",shaft_b_start)
	shafts.set_shader_parameter("end_b",shaft_b_end)
	$LED.position = led_position
	$LED.length = led_length
	$LED.tint = style.light_tint
	$LED.intensity = 0.0 if style.approved_led_clip != null else style.led_gain
	var spill_extent := Vector2(led_length+70.0,52.0)*style.spill_size
	var spill_center := led_position+Vector2(led_length*0.5,12)
	var spill := _quad($LEDSpill,Rect2(spill_center-spill_extent*0.5,spill_extent),SPILL)
	spill.set_shader_parameter("tint",style.light_tint)
	spill.set_shader_parameter("gain",style.spill_gain)
	$VentSteam.position = vent_position
	$Water.position = puddle_position
	$Water.drips_enabled = style.drips_enabled
	$Water.drip_period = style.drip_period
	$Water.water_gain = style.water_gain
	$Water.ripple_gain = style.ripple_gain
	$Water.puddle_width = style.puddle_width
	$Water.detail_size = style.water_detail_size
	if style.approved_mist_clip != null: style.approved_mist_clip.configure(floor_mist,true)
	if style.approved_shafts_clip != null: style.approved_shafts_clip.configure(shafts,true)
	$LEDSpill.visible = style.approved_led_clip == null
	_configure_particles()
	_bound_clips = _clip_bindings()
	_update_flow_clips()
	_signature = _current_signature()
	_apply_enabled()
	queue_redraw()

func _current_signature() -> int:
	return hash([style.signature(),haze_rect,floor_rect,shaft_a_start,shaft_a_end,
		shaft_b_start,shaft_b_end,led_position,led_length,vent_position,puddle_position])

func _configure_particles() -> void:
	var dust := $BeamDust as GPUParticles2D
	dust.amount = clampi(style.dust_count,1,32)
	dust.lifetime = 6.0
	dust.preprocess = 0.0
	dust.texture = FACTORY.soft_texture()
	dust.material = FACTORY._canvas_material(true)
	var pt_key := "%s|%s|%s|%s" % [shaft_a_start, shaft_a_end, shaft_b_start, shaft_b_end]
	var dust_key := hash([style.light_tint, style.dust_gain, style.dust_size, pt_key])
	var pm: ParticleProcessMaterial = _dust_pm_cache.get(dust_key)
	if pm == null:
		pm = FACTORY._build_process_material(Color(style.light_tint,style.dust_gain))
		pm.initial_velocity_min = 1.0
		pm.initial_velocity_max = 3.0
		pm.direction = Vector3(-0.3,-1,0)
		pm.spread = 20.0
		pm.scale_min = style.dust_size*0.6
		pm.scale_max = style.dust_size
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
		var pt_tex: ImageTexture = _point_tex_cache.get(pt_key)
		if pt_tex == null:
			var points := Image.create(64,1,false,Image.FORMAT_RGBAF)
			for i in 64:
				var t := 0.15+float(i%32)/31.0*0.65
				var a := shaft_a_start if i < 32 else shaft_b_start
				var b := shaft_a_end if i < 32 else shaft_b_end
				var offset := sin(float(i)*12.3)*lerpf(4.0,32.0,t)
				var point := a.lerp(b,t)+(b-a).normalized().orthogonal()*offset
				points.set_pixel(i,0,Color(point.x,point.y,0,1))
			pt_tex = ImageTexture.create_from_image(points)
			_point_tex_cache[pt_key] = pt_tex
		pm.emission_point_texture = pt_tex
		pm.emission_point_count = 64
		_dust_pm_cache[dust_key] = pm
	dust.process_material = pm
	dust.visibility_rect = haze_rect.grow(60)
	var steam := $VentSteam as GPUParticles2D
	steam.amount = 8
	steam.lifetime = 2.3
	steam.texture = FACTORY.wisp_texture()
	steam.material = FACTORY._wisp_material(false)
	steam.self_modulate = Color(style.haze_tint.lightened(0.3),style.steam_gain)
	var vapor_key := hash([style.steam_rise, style.steam_size])
	var vapor: ParticleProcessMaterial = _vapor_pm_cache.get(vapor_key)
	if vapor == null:
		vapor = FACTORY._build_process_material(Color(1,1,1,0.8))
		vapor.initial_velocity_min = 18.0*style.steam_rise
		vapor.initial_velocity_max = 30.0*style.steam_rise
		vapor.spread = 12.0
		vapor.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		vapor.emission_box_extents = Vector3(7,1,0)
		vapor.scale_min = 0.45*style.steam_size
		vapor.scale_max = 0.65*style.steam_size
		vapor.scale_3d_min = Vector3(0.65,1.8,1)
		vapor.scale_3d_max = Vector3(0.9,2.4,1)
		vapor.scale_curve = FACTORY._curve([Vector2(0,0.5),Vector2(1,1.3)])
		_vapor_pm_cache[vapor_key] = vapor
	steam.process_material = vapor
	var steam_bounds_scale: float = maxf(1.0,maxf(style.steam_size,style.steam_rise))
	steam.visibility_rect = Rect2(-70,-160,140,190).grow(100.0*(steam_bounds_scale-1.0))

func _process(dt: float) -> void:
	if style == null: refresh()
	if _bound_clips != _clip_bindings(): refresh()
	_poll += dt
	if _poll >= 0.2:
		_poll = 0.0
		if _signature != _current_signature(): refresh()
	if not enabled: return
	clock += dt
	for label in ["DistantHaze","FloorMist","LightShafts"]:
		get_node(label).material.set_shader_parameter("clock",clock)
	_update_flow_clips()
	$VentSteam.emitting = style.steam_gain > 0.0 and fmod(clock,maxf(style.steam_period,2.5)) < 0.7

func _draw() -> void:
	if not enabled: return
	# A recessed floor grille gives the steam a physical source.
	draw_rect(Rect2(vent_position-Vector2(13,-4),Vector2(26,5)),Color(0.035,0.07,0.08))
	for i in 7:
		var x := vent_position.x-11.0+float(i)*3.5
		draw_line(Vector2(x,vent_position.y+4),Vector2(x+1,vent_position.y+8),Color(0.22,0.37,0.4,0.7),0.7,true)

func _update_flow_clips() -> void:
	if style.approved_mist_clip != null:
		style.approved_mist_clip.update($FloorMist.material,clock*style.clip_speed,style.approved_mist_clip.duration,style.floor_opacity/0.44)
	if style.approved_shafts_clip != null:
		style.approved_shafts_clip.update($LightShafts.material,clock*style.clip_speed,style.approved_shafts_clip.duration,style.shaft_gain/0.24)
	if OS.has_feature("web"):
		_web_led_accum += 0.016
		if _web_led_accum >= 0.066:
			_web_led_accum = 0.0
			$LED.queue_redraw()
	else:
		$LED.queue_redraw()

func _draw_flow_led() -> void:
	if not enabled or style == null or style.approved_led_clip == null: return
	var clip = style.approved_led_clip
	var extent := Vector2(led_length,led_length*clip.content_size.y/clip.content_size.x)
	clip.draw_additive($LED,Rect2(Vector2(0,-extent.y*clip.pivot_y),extent),clock*style.clip_speed,clip.duration,style.led_gain)

func _clip_bindings() -> Array:
	return [style.approved_shafts_clip,style.approved_led_clip,style.approved_mist_clip]

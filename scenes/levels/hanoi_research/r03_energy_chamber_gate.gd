@tool
extends "res://scenes/world/breakable_gate.gd"

const SURFACE_ART := preload("res://scenes/world/map_material_art.gd")

## Cổng Năng Lượng Buồng Nghiên Cứu (R03 Plasma Energy Chamber Gate)
## Nâng cấp: Shader màng chắn plasma nhiễu đa tầng + hồ quang sét 48 frame vẽ tay + tia lửa GPUParticles2D khi chém phá.

const VFX_ART := preload("res://scenes/vfx/map1_ultra/map1_vfx_art.gd")
const SHIELD_SHADER := preload("res://scenes/vfx/map1_ultra/shaders/plasma_barrier_shield.gdshader")

var _anim_time: float = 0.0
var _shield_rect: ColorRect
var _shield_mat: ShaderMaterial
var _fx_overlay: Node2D


func _ready() -> void:
	super._ready()
	set_process(true)
	if not Engine.is_editor_hint():
		if has_node("Visuals/Fill"):
			$Visuals/Fill.color = Color(0, 0, 0, 0)
		if has_node("Visuals/Border"):
			$Visuals/Border.visible = false
		_setup_plasma_shader()


func _setup_plasma_shader() -> void:
	var half := size * 0.5
	var frame_w: float = 7.0
	var term_h: float = 14.0
	_shield_rect = ColorRect.new()
	_shield_rect.name = "PlasmaShieldFX"
	_shield_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_rect.position = Vector2(-half.x + frame_w, -half.y + term_h)
	_shield_rect.size = Vector2(maxf(8.0, size.x - frame_w * 2.0), maxf(16.0, size.y - term_h * 2.0))
	_shield_rect.z_index = 2
	_shield_mat = ShaderMaterial.new()
	_shield_mat.shader = SHIELD_SHADER
	_shield_mat.set_shader_parameter("noise_tex", VFX_ART.noise_multi())
	_shield_mat.set_shader_parameter("shield_color", Color(0.24, 0.96, 1.0, 1.0))
	_shield_mat.set_shader_parameter("core_color", Color(0.75, 1.0, 0.92, 1.0))
	_shield_mat.set_shader_parameter("damage_ratio", 0.0)
	_shield_mat.set_shader_parameter("gain", 1.15)
	_shield_rect.material = _shield_mat
	add_child(_shield_rect)

	_fx_overlay = Node2D.new()
	_fx_overlay.name = "PlasmaArcOverlay"
	_fx_overlay.z_index = 3
	_fx_overlay.material = VFX_ART.additive_material()
	_fx_overlay.draw.connect(_draw_additive_arcs)
	add_child(_fx_overlay)


func _process(dt: float) -> void:
	super._process(dt)
	_anim_time += dt
	if is_instance_valid(_shield_rect):
		_shield_rect.visible = not broken
		if _shield_mat != null:
			var dmg := clampf(float(hits_required - hits_left) / maxf(1.0, float(hits_required)), 0.0, 1.0)
			_shield_mat.set_shader_parameter("damage_ratio", dmg)
			_shield_mat.set_shader_parameter("gain", 1.15 + dmg * 0.45)
	if is_instance_valid(_fx_overlay):
		_fx_overlay.visible = not broken
		_fx_overlay.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if broken:
		return

	var half := size * 0.5
	var pulse: float = 0.65 + 0.35 * sin(_anim_time * 5.0)
	var cyan := Color(0.25, 0.95, 1.0, 0.95)
	var plasma := Color(0.35, 1.0, 0.78, 0.95)

	# 1. Khung thép cơ khí chịu tải (Left & Right Reinforced Frame)
	var frame_w: float = 7.0
	SURFACE_ART.plate(self, Rect2(-half.x, -half.y, frame_w, size.y), Color(0.08, 0.14, 0.22, 0.98))
	draw_rect(Rect2(-half.x, -half.y, frame_w, size.y), cyan, false, 1.5)
	SURFACE_ART.plate(self, Rect2(half.x - frame_w, -half.y, frame_w, size.y), Color(0.08, 0.14, 0.22, 0.98))
	draw_rect(Rect2(half.x - frame_w, -half.y, frame_w, size.y), cyan, false, 1.5)

	# 2. Hai cực phát năng lượng Đỉnh và Chân (Top & Bottom High-Voltage Electrodes)
	var term_h: float = 14.0
	SURFACE_ART.plate(self, Rect2(-half.x - 2.0, -half.y, size.x + 4.0, term_h), Color(0.06, 0.11, 0.18, 0.98))
	draw_rect(Rect2(-half.x - 2.0, -half.y, size.x + 4.0, term_h), plasma, false, 1.8)
	SURFACE_ART.plate(self, Rect2(-half.x - 2.0, half.y - term_h, size.x + 4.0, term_h), Color(0.06, 0.11, 0.18, 0.98))
	draw_rect(Rect2(-half.x - 2.0, half.y - term_h, size.x + 4.0, term_h), plasma, false, 1.8)

	if Engine.is_editor_hint():
		draw_rect(Rect2(-half.x + frame_w, -half.y + term_h, size.x - frame_w * 2.0, size.y - term_h * 2.0), Color(0.24, 0.92, 1.0, 0.28 * pulse), true)


func _draw_additive_arcs() -> void:
	if broken:
		return
	var half := size * 0.5
	var term_h: float = 14.0
	var top_pt := Vector2(0.0, -half.y + term_h)
	var bot_pt := Vector2(0.0, half.y - term_h)
	var frame := int(_anim_time * 24.0)
	var dmg := clampf(float(hits_required - hits_left) / maxf(1.0, float(hits_required)), 0.0, 1.0)
	var arc_col := Color(0.45, 0.98, 1.0).lerp(Color(1.0, 0.65, 0.30), dmg)

	# Vertical crackling 48-frame lightning between top & bottom electrodes + painted bolt
	VFX_ART.draw_lightning_arc(_fx_overlay, top_pt, bot_pt, maxf(26.0, size.x * 1.15), arc_col, 0.85, frame * 2)
	VFX_ART.draw_painted_bolt(_fx_overlay, top_pt, bot_pt, maxf(22.0, size.x * 0.95), Color(0.84, 1.0, 1.0), 0.55 + dmg * 0.35, frame % 2 == 0)

	# Optical electrode emitter flares at top and bottom caps
	var pulse := 0.84 + 0.16 * sin(_anim_time * 7.5)
	VFX_ART.draw_optical_flare(_fx_overlay, top_pt, Vector2(size.x * 2.6, 32.0) * pulse, 0.0, arc_col, 0.88)
	VFX_ART.draw_optical_flare(_fx_overlay, bot_pt, Vector2(size.x * 2.6, 32.0) * pulse, 0.0, arc_col, 0.88)

	# Damage overload hotspot in the center when damaged
	if dmg > 0.05:
		VFX_ART.draw_parry_star(_fx_overlay, Vector2.ZERO, 48.0 + dmg * 34.0, _anim_time * 3.5, Color(1.0, 0.78, 0.38), 0.52 + dmg * 0.38)


func receive_hit(damage: int, direction: Vector2, point: Vector2) -> bool:
	var ok := super.receive_hit(damage, direction, point)
	if ok:
		var hit_pt := point if point.is_finite() and point != Vector2.ZERO else global_position
		var out_dir := (-direction if direction.length_squared() > 0.01 else Vector2.LEFT).normalized()
		if get_parent() != null:
			VFX_ART.spawn_spark_burst(get_parent(), hit_pt, out_dir, 22 if broken else 14, Color(0.45, 0.98, 1.0, 1.0), 1.3 if broken else 0.95)
		if broken:
			load("res://scenes/vfx/event_vfx.gd").spawn(get_parent(), global_position, "door", size)
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and gm.has_method("play_sfx"):
			if broken:
				gm.call("play_sfx", "parry_crit", 0.05)
				gm.call("play_sfx", "boss_phase_start", 0.05)
			else:
				gm.call("play_sfx", "strike_flesh", 0.05)
				gm.call("play_sfx", "laser_fire", 0.03)
	return ok

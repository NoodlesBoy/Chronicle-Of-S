@tool
extends MeshInstance2D
## Unequal contact streaks start at the enemy hurtbox, with fine electrical detail.

const SHADER := preload("res://scenes/combat/nail/flow_impact.gdshader")
const STYLE := preload("res://assets/vfx/sam/hollow_knight_style.tres")
var effect_kind := "contact_rays"
var ray_count := 1
var ray_angles := Vector3.ZERO
var compact_hit := false
var pooled := false
var _lifetime := 0.30
var _age := 0.0
var _ink: ShaderMaterial

func init_resources() -> void:
	if mesh == null:
		mesh = QuadMesh.new()
	if _ink == null:
		_ink = ShaderMaterial.new()
		_ink.shader = SHADER
		material = _ink

func setup(direction: Vector2, length: float, rays: int, charged: bool, variation: int, preset: Resource = STYLE, metal_hit: bool = false) -> void:
	init_resources()
	_age = 0.0
	visible = true
	set_process(true)
	z_index = 60
	ray_count = clampi(rays, 0, 3)
	compact_hit = ray_count > 0 and ray_count < 3
	_lifetime = preset.ray_lifetime + (0.04 if charged else (0.02 if ray_count == 3 else 0.0))
	if compact_hit:
		_lifetime = preset.normal_lifetime
	rotation = direction.angle()
	scale = Vector2(1.0, -1.0 if direction.x < 0.0 else 1.0)
	var jitter: float = [0.09, -0.075, 0.12, -0.11][variation % 4]
	ray_angles = Vector3(jitter, 0.64 + jitter * 0.4, 0.0)
	if ray_count == 3:
		ray_angles = Vector3(jitter, -0.48 + jitter * 0.3, 1.12 + jitter * 0.3)
	elif compact_hit:
		var glance := (-0.28 if variation % 2 == 0 else 0.23) + jitter * 0.5
		ray_angles = Vector3(glance, -glance + 0.16, 0.0)
	var quad := mesh as QuadMesh
	var largest_ray: float = maxf(preset.ray_lengths.x, maxf(preset.ray_lengths.y, preset.ray_lengths.z))
	largest_ray = maxf(largest_ray, maxf(preset.normal_ray_lengths.x, preset.normal_ray_lengths.y))
	var extent: float = maxf(largest_ray * 1.10 + 48.0, preset.aura_radius * 4.0)
	quad.size = Vector2.ONE * extent
	_ink.set_shader_parameter("ray_count", ray_count)
	_ink.set_shader_parameter("compact_hit", compact_hit)
	_ink.set_shader_parameter("ray_angles", ray_angles)
	_ink.set_shader_parameter("ray_spans", preset.ray_lengths * (1.10 if charged else 1.0))
	_ink.set_shader_parameter("ray_weight", preset.ray_thickness * (1.12 if ray_count == 3 else 1.0))
	_ink.set_shader_parameter("ray_glow", preset.ray_glow)
	_ink.set_shader_parameter("spark_count", preset.spark_count if rays > 0 else 0)
	_ink.set_shader_parameter("spark_reach", preset.spark_reach)
	_ink.set_shader_parameter("electric_gain", preset.electric_gain)
	_ink.set_shader_parameter("electric_size", minf(length * 0.95, preset.electric_max_size))
	_ink.set_shader_parameter("aura_radius", preset.aura_radius)
	_ink.set_shader_parameter("aura_gain", preset.aura_gain if ray_count == 3 else 0.0)
	_ink.set_shader_parameter("aura_tint", preset.aura_tint)
	if compact_hit:
		_ink.set_shader_parameter("ray_spans", Vector3(preset.normal_ray_lengths.x, preset.normal_ray_lengths.y, 0.0))
		_ink.set_shader_parameter("ray_weight", preset.ray_thickness * preset.normal_thickness)
		_ink.set_shader_parameter("ray_glow", preset.normal_glow)
		_ink.set_shader_parameter("spark_count", mini(preset.spark_count, 2))
		_ink.set_shader_parameter("spark_reach", preset.spark_reach * 0.55)
		_ink.set_shader_parameter("electric_gain", preset.electric_gain * 0.40)
		_ink.set_shader_parameter("electric_size", minf(length * 0.70, preset.electric_max_size * 0.65))
	if metal_hit:
		var spans: Vector3 = _ink.get_shader_parameter("ray_spans")
		_ink.set_shader_parameter("ray_spans", spans * 0.38)
		_ink.set_shader_parameter("ray_weight", preset.ray_thickness * 1.18)
		_ink.set_shader_parameter("spark_count", 3 if compact_hit else 5)
		_ink.set_shader_parameter("spark_reach", preset.spark_reach * 0.66)
		_ink.set_shader_parameter("electric_gain", 0.0)
		_ink.set_shader_parameter("aura_gain", 0.0)
	_ink.set_shader_parameter("metal_hit", metal_hit)
	_ink.set_shader_parameter("variation", float(variation))
	_ink.set_shader_parameter("phase", 0.0)

func cancel() -> void:
	_age = _lifetime
	visible = false
	set_process(false)

func _process(dt: float) -> void:
	_age += dt
	if _age >= _lifetime:
		if pooled:
			visible = false
			set_process(false)
		else:
			queue_free()
		return
	_ink.set_shader_parameter("phase", _age / _lifetime)

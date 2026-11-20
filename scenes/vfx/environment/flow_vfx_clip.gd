@tool
extends Resource
## Shared texture data; the owning effect supplies its own clock and material.
const SHADER := preload("res://scenes/vfx/environment/flow_vfx_flipbook.gdshader")
@export var atlas: Texture2D
@export var content_size := Vector2(256,128)
@export var columns := 8
@export var rows := 6
@export var frame_count := 48
@export var duration := 3.84
@export var pivot_y := 0.5
const PADDING := 2.0

func frame_position(time: float, period: float, loop := true) -> float:
	var phase := fposmod(time,maxf(period,0.01))/maxf(period,0.01) if loop else clampf(time/maxf(period,0.01),0.0,1.0)
	return phase*float(frame_count) if loop else phase*float(frame_count-1)

func frame_rect(index: int) -> Rect2:
	index = clampi(index,0,frame_count-1)
	var cell := content_size+Vector2.ONE*PADDING*2.0
	return Rect2(Vector2(index%columns,floori(float(index)/float(columns)))*cell+Vector2.ONE*PADDING,content_size)

func configure(ink: ShaderMaterial, flip_y := false) -> void:
	ink.shader = SHADER
	ink.set_shader_parameter("atlas",atlas)
	ink.set_shader_parameter("grid",Vector2(columns,rows))
	ink.set_shader_parameter("content_size",content_size)
	ink.set_shader_parameter("frame_count",float(frame_count))
	ink.set_shader_parameter("flip_y",flip_y)

func update(ink: ShaderMaterial, time: float, period: float, gain: float) -> void:
	ink.set_shader_parameter("frame_position",frame_position(time,period))
	ink.set_shader_parameter("gain",gain)

func draw_additive(canvas: CanvasItem, region: Rect2, time: float, period: float, gain: float, loop := true) -> void:
	if atlas == null or gain <= 0.0: return
	var frame := frame_position(time,period,loop)
	var first := int(floorf(frame))
	var next := (first+1)%frame_count if loop else mini(first+1,frame_count-1)
	var weight := frame-float(first)
	canvas.draw_texture_rect_region(atlas,region,frame_rect(first),Color(1,1,1,gain*(1.0-weight)))
	if weight > 0.001:
		canvas.draw_texture_rect_region(atlas,region,frame_rect(next),Color(1,1,1,gain*weight))

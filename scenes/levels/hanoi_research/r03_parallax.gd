@tool
extends "res://scenes/levels/hanoi_research/zone_backdrop_art.gd"

const ATLAS_PATH := "res://assets/Background/R03/R03_Parallax_Atlas.png"
const FAR_PATH := "res://assets/Background/R03/R03_Lab_Corridor_Pixel.png"
const PARALLAX_SHADER = preload("res://scenes/levels/hanoi_research/r03_parallax.gdshader")
const SPEEDS := [0.075, 0.20, 0.35]
const BRIGHTNESS := [0.72, 0.60, 0.48]
var _layers: Array[ColorRect] = []
var _last_bounds := Rect2()
var _last_offset_x := INF

func _ready() -> void:
 process_priority = 20
 _build_layers()

func _build_layers() -> void:
 for layer in _layers:
  layer.free()
 _layers.clear()
 _last_bounds = zone_rect
 var atlas := load(ATLAS_PATH) as Texture2D
 var far_texture := load(FAR_PATH) as Texture2D
 for i in range(3):
  var layer := ColorRect.new()
  layer.name = ["Far_LabWindows", "Mid_SupportRibs", "Near_CablesAndVents"][i]
  layer.position = zone_rect.position
  layer.size = zone_rect.size
  layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
  layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
  var mat := ShaderMaterial.new()
  mat.shader = PARALLAX_SHADER
  mat.set_shader_parameter("atlas_texture", far_texture if i == 0 else atlas)
  mat.set_shader_parameter("atlas_rows", 1.0 if i == 0 else 3.0)
  mat.set_shader_parameter("layer_index", 0.0 if i == 0 else float(i))
  # The far layer is drawn crisp at source; no sharpening halo is needed.
  mat.set_shader_parameter("sharpness", 0.0 if i == 0 else 1.0)
  mat.set_shader_parameter("brightness", BRIGHTNESS[i])
  layer.material = mat
  add_child(layer)
  _layers.append(layer)
 queue_redraw()

func _process(_delta: float) -> void:
 if not visible and not Engine.is_editor_hint():
  return
 if zone_rect != _last_bounds:
  _build_layers()
  _last_offset_x = INF
 var offset := Vector2.ZERO
 var camera := get_viewport().get_camera_2d()
 if camera != null and not Engine.is_editor_hint():
  offset = to_local(camera.get_screen_center_position()) - zone_rect.get_center()
 if is_equal_approx(offset.x, _last_offset_x):
  return
 _last_offset_x = offset.x
 for i in range(_layers.size()):
  _layers[i].visible = use_new_concept_bg
  # Horizontal parallax keeps ceiling and floor trim aligned to room geometry without quantized judder.
  var shift := Vector2((-offset.x * (1.0 - SPEEDS[i])) / maxf(zone_rect.size.x, 1.0), 0.0)
  (_layers[i].material as ShaderMaterial).set_shader_parameter("camera_shift", shift)

func _draw() -> void:
 if not use_new_concept_bg:
  super._draw()
 else:
  draw_rect(zone_rect, Color("10121e"))

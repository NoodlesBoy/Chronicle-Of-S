@tool
extends Node2D
## Open slash_vfx_preview.tscn in 2D. Edit Style while the flash is held still.

const IMPACT := preload("res://scenes/combat/nail/flow_impact.gd")
const SAM_TEX := preload("res://assets/characters/sam/idle/Sam_sprite_transparent.png")
const ROBOT := preload("res://resources/characters/robot_frames.tres")

@export var style: Resource = preload("res://assets/vfx/sam/hollow_knight_style.tres")
@export_enum("Normal 1", "Normal 2", "Third - Aura", "Charged") var attack := 0
@export var autoplay := false
@export_range(0.0, 1.0, 0.01) var preview_phase := 0.18
@export_range(0.1, 2.0, 0.05) var playback_speed := 0.50
@export var face_left := false

var _fx: MeshInstance2D
var _sam: Sprite2D
var _elapsed := 0.0
var _refresh := 1.0
var _title: Label

func _ready() -> void:
	_sam = Sprite2D.new()
	_sam.texture = SAM_TEX
	_sam.scale = Vector2(0.064, 0.064)
	_sam.position = Vector2(540.0, 350.0)
	_sam.scale = Vector2.ONE * 0.9616
	_sam.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sam)
	var robot := Sprite2D.new()
	robot.texture = ROBOT.get_frame_texture(&"Idle", 0)
	robot.position = Vector2(624.0, 380.0)
	robot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(robot)
	_fx = MeshInstance2D.new()
	_fx.set_script(IMPACT)
	add_child(_fx)
	_fx.set_process(false)
	_title = Label.new()
	_title.position = Vector2(260.0, 150.0)
	_title.add_theme_font_size_override("font_size", 24)
	add_child(_title)
	var help := Label.new()
	help.position = Vector2(260.0, 510.0)
	help.text = "Select SlashVFXPreview > expand Style in Inspector.\nAutoplay: loop / Preview Phase: scrub and hold.\nSave the Style resource to apply it to the game."
	help.add_theme_font_size_override("font_size", 17)
	add_child(help)
	queue_redraw()

func _process(dt: float) -> void:
	if not is_instance_valid(_fx) or style == null:
		return
	_elapsed += dt * playback_speed
	_refresh += dt
	if _refresh >= 0.10:
		_refresh = 0.0
		var direction := Vector2.LEFT if face_left else Vector2.RIGHT
		_fx.scale = Vector2.ONE
		_fx.setup(direction, 88.0, mini(attack + 1, 3), attack == 3, 0, style)
		_fx.position = Vector2(624.0, 372.0)
		_fx.set_process(false)
		_title.text = ["Normal 1 - detached streaks", "Normal 2 - parallel streaks", "Third hit - cross + soft aura", "Charged hit"][attack]
		_sam.flip_h = face_left
	if _fx.material is ShaderMaterial:
		var phase := fmod(_elapsed, 1.25) if autoplay else preview_phase
		_fx.visible = phase < 1.0
		_fx.material.set_shader_parameter("phase", minf(phase, 1.0))

func _draw() -> void:
	draw_rect(Rect2(80.0, 110.0, 1120.0, 500.0), Color("0a1422"))
	for x in range(100, 1201, 50):
		draw_line(Vector2(x, 230), Vector2(x, 470), Color(0.18, 0.28, 0.36, 0.24))
	draw_line(Vector2(100, 410), Vector2(1180, 410), Color("527682"), 2.0)

@tool
extends Area2D

const PickupShowcase = preload("res://scenes/ui/hud/item_pickup_showcase.gd")
const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const LOCATOR := preload("res://scenes/vfx/environment/crowbar_locator.gdshader")
const STEEL_GLINT := preload("res://scenes/vfx/environment/crowbar_steel_glint.gdshader")
const CROWBAR_TEX: Texture2D = preload("res://assets/items/crowbar.png")
const KIEN_PORTRAIT: Texture2D = preload("res://assets/characters/npc_kien/kien_portrait.png")

@export_group("💬 Textbox Nhặt Đồ (Chỉnh trong Inspector)")
@export var pickup_title := "ĐÃ NHẶT XÀ BENG"
@export var speaker_name := "Kiên Cún Con"
@export var speaker_portrait: Texture2D = KIEN_PORTRAIT
@export_multiline var pickup_lines := PackedStringArray([
	"Ngon lành! Cậu tìm thấy cây Xà Beng huyền thoại của phòng bảo trì rồi đấy Sam!",
	"Có món hàng nóng này trong tay, cậu chỉ cần bấm [J] hoặc [C] là lũ robot tuần tra nát bét ngay!"
])
@export_multiline var quick_pickup_text: String = ""
@export var pickup_accent_color := Color("#efaa63")

# Lưới 32x32 Pixel Art trích xuất chính xác 100% từ ảnh mẫu Xà Beng
const CROWBAR_PIXEL_GRID: Array[String] = [
	".......................000000...",
	"......................01111110..",
	".....................0123331110.",
	"....................0123...3110.",
	"...................0123....32110",
	"..................41123.....0210",
	"..................4123......3110",
	".................4563.......3210",
	".................4557......32120",
	".................457.......32313",
	"................4567.......33.30",
	"................457........33.03",
	"...............4567.........3.0.",
	"...............467..........3.0.",
	"..............4567..............",
	"..............467...............",
	".............4567...............",
	".............467................",
	"............4567................",
	"...........4567.................",
	"...........457..................",
	"..........4567..................",
	".........4567...................",
	"........4557....................",
	"........4567....................",
	".......4567.....................",
	"......4567......................",
	".....05657......................",
	"...302157.......................",
	"30302227........................",
	"..02233.........................",
	"33333...........................",
]

static var _baked_grid_tex: ImageTexture
var _time := 0.0
var _viewer: Node2D
var _tool: Sprite2D
var _tool_material: ShaderMaterial
var _beam_material: ShaderMaterial
var _attention := 0.0
var _glint_progress := 1.0
var _nearby := false


static func _get_baked_crowbar_texture() -> ImageTexture:
	if _baked_grid_tex != null:
		return _baked_grid_tex
	var h := CROWBAR_PIXEL_GRID.size()
	var w := CROWBAR_PIXEL_GRID[0].length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for ry in range(h):
		var row_str: String = CROWBAR_PIXEL_GRID[ry]
		for rx in range(row_str.length()):
			var ch: String = row_str[rx]
			if ch == ".":
				continue
			var col: Color
			match ch:
				"0": col = Color("#404040")
				"1": col = Color("#808080")
				"2": col = Color("#606060")
				"3": col = Color("#202020")
				"4": col = Color("#a00000")
				"5": col = Color("#e02020")
				"6": col = Color("#c00000")
				"7": col = Color("#800000")
				_: continue
			img.set_pixel(rx, ry, col)
	_baked_grid_tex = ImageTexture.create_from_image(img)
	return _baked_grid_tex


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_pickup_visuals()
	if Engine.is_editor_hint():
		set_process(false)
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get("has_crowbar")):
		queue_free()
		return
	set_process(true)
	body_entered.connect(_collect)

func _build_pickup_visuals() -> void:
	var beam := Sprite2D.new()
	beam.name = "ToolVaultSpotlight"
	beam.texture = PARTICLES.soft_texture()
	beam.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# The existing vault lamp is 242 px above the pickup; the pool reaches the platform.
	beam.position = Vector2(0.0, -101.0)
	beam.scale = Vector2(270.0, 282.0) / beam.texture.get_size()
	beam.z_index = -5
	_beam_material = ShaderMaterial.new()
	_beam_material.shader = LOCATOR
	_beam_material.set_shader_parameter("tint", pickup_accent_color.lightened(0.31))
	beam.material = _beam_material
	add_child(beam)

	_tool = Sprite2D.new()
	_tool.name = "CrowbarDisplay"
	_tool.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tool.texture = _get_baked_crowbar_texture()
	_tool.scale = Vector2.ONE * 1.9
	_tool.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tool_material = ShaderMaterial.new()
	_tool_material.shader = STEEL_GLINT
	_tool_material.set_shader_parameter("tint", pickup_accent_color.lightened(0.32))
	_tool.material = _tool_material
	add_child(_tool)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_time += dt
	if not is_instance_valid(_viewer):
		_viewer = get_tree().get_first_node_in_group("player") as Node2D
	var target := 0.0
	if is_instance_valid(_viewer) and _viewer.get("is_dead") != true:
		var offset := (_viewer.global_position - global_position) / Vector2(650.0, 380.0)
		var len_sq := offset.length_squared()
		if len_sq > 2.25 and _attention <= 0.002 and _glint_progress >= 1.0:
			return
		target = 1.0 - smoothstep(0.26, 1.0, sqrt(len_sq))
	_attention = lerpf(_attention, target, 1.0 - exp(-dt * 7.0))
	if not _nearby and _attention >= 0.26:
		_glint_progress = 0.0
		_nearby = true
	elif _nearby and _attention < 0.10:
		_nearby = false
	_glint_progress = minf(1.0, _glint_progress + dt / 0.78)
	_tool.position.y = sin(_time * 2.6) * 2.0
	_beam_material.set_shader_parameter("energy", 0.23 + _attention * 0.73)
	_tool_material.set_shader_parameter("attention", _attention)
	_tool_material.set_shader_parameter("sweep", _glint_progress)


func _collect(body: Node2D) -> void:
	var gm := get_node_or_null("/root/GameManager")
	if not body.is_in_group("player") or (gm != null and bool(gm.get("has_crowbar"))):
		return
	if gm != null:
		gm.set("has_crowbar", true)
	hide()
	set_deferred("monitoring", false)
	_show_tutorial.call_deferred(body)

func _show_tutorial(_player: Node2D) -> void:
	var lines := pickup_lines
	if not quick_pickup_text.strip_edges().is_empty():
		lines = PackedStringArray()
		for raw in quick_pickup_text.split("\n"):
			if not raw.strip_edges().is_empty():
				lines.append(raw.strip_edges())
	PickupShowcase.show_pickup(
		get_tree(),
		"crowbar",
		pickup_title,
		lines,
		global_position,
		pickup_accent_color,
		CROWBAR_TEX,
		queue_free,
		speaker_portrait,
		speaker_name
	)

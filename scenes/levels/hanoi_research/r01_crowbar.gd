@tool
extends Area2D

const PickupShowcase = preload("res://scenes/ui/hud/item_pickup_showcase.gd")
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
@export var pickup_accent_color := Color("#e02020")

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
var _redraw_accum := 0.0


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
	queue_redraw()
	if Engine.is_editor_hint():
		set_process(true)
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get("has_crowbar")):
		queue_free()
		return
	set_process(true)
	body_entered.connect(_collect)

func _process(dt: float) -> void:
	_time += dt
	_redraw_accum += dt
	if _redraw_accum >= 0.05:
		_redraw_accum = 0.0
		queue_redraw()

func _draw() -> void:
	var pulse: float = 0.80 + 0.20 * sin(_time * 4.2)
	var bob_y: float = sin(_time * 3.4) * 3.5 if not Engine.is_editor_hint() else 0.0
	var center := Vector2(0.0, bob_y)
	var p: float = 1.9

	# 1. Hào quang nền xung quanh Xà Beng
	draw_circle(center, 34.0 * pulse, Color(0.95, 0.22, 0.18, 0.14))
	draw_circle(center, 22.0 * pulse, Color(1.0, 0.55, 0.25, 0.18))

	# 2. Vẽ bằng 1 texture 32x32 đã bake sẵn (thay ~250 draw_rect mỗi frame)
	var tex := _get_baked_crowbar_texture()
	if tex != null:
		var draw_size := Vector2(32.0 * p, 32.0 * p)
		draw_texture_rect(tex, Rect2(center - draw_size * 0.5, draw_size), false)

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

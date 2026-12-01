extends Node2D
## Animated light over existing Hanoi surfaces. The room owns all geometry and gameplay.
const PARTICLES := preload("res://scenes/vfx/particles/particle_factory.gd")
const GRADE := preload("res://scenes/levels/htc_boss/foundry_grade.gdshader")
const STYLE := preload("res://assets/vfx/world/polished_world.tres")
const CYAN := Color("#6ccbe9")
const MINT := Color("#63e1c8")
const VIOLET := Color("#b0a1ff")
const GOLD := Color("#edb97e")
const PINK := Color("#df88b9")
const MAX_VISIBLE := 9
enum Detail { BUS, CANOPY, DECK, PANEL, STRIP, SHAFT }

# Each room assigns a palette and effect anchors to its existing geometry.
const ROOMS := {
	"Hanoi_R01": {
		"color": CYAN,
		"floor": ["R01_Floor", "R01_Floor_East"],
		"ceiling": ["R01_CeilingLeft", "R01_CeilingVault", "R01_CeilingMid", "R01_CeilingRight", "R01_CeilingFarRight"],
		"deck": ["R01_BioLab_MidEast", "R01_BioLab_MidEast2", "R01_BioLab_MovingBridge", "R01_BioLab_MidWest", "R01_Reactor_LowerEast", "R01_Reactor_MidWest", "R01_Reactor_MidCenter"],
		"points": [
			["R01_LabPlaygroundProps", Detail.CANOPY, Vector2(4200, 740), Vector2(270, 165), MINT],
			["R01_LabPlaygroundProps", Detail.STRIP, Vector2(-3540, 1020), Vector2(100, 33), GOLD],
			["R01_LabPlaygroundProps", Detail.STRIP, Vector2(4930, 1027), Vector2(92, 34), CYAN],
		],
	},
	"Hanoi_R02": {
		"color": MINT,
		"floor": ["R02_FloorMid", "R02_FloorRight", "R02_FloorLeft_LadderBase"],
		"ceiling": ["R02_CeilingWestLeft", "R02_CeilingWest", "R02_CeilingRight"],
		"deck": ["R02_WestPlatform_Far", "R02_MovingPlatform_Horiz", "R02_UpperDeck_West", "R02_UpperDeck_East", "R02_UpperExitDeck"],
		"points": [
			["R02_Checkpoint_HanhLang", Detail.STRIP, Vector2(0, -76), Vector2(72, 22), MINT],
			["R02_SecretWell", Detail.CANOPY, Vector2(0, -50), Vector2(185, 96), VIOLET],
		],
	},
	"Hanoi_R02_Secret": {
		"color": VIOLET,
		"floor": ["Secret_TunnelFloor"],
		"ceiling": ["Secret_FullCeiling", "Secret_TunnelCeilingLeft", "Secret_TunnelCeilingRight"],
		"deck": ["Secret_MidStep_ForDoubleJump", "Secret_HighPlatform_Chest", "Secret_MidStep_ForDoubleJump2"],
		"points": [["Secret_MemoryChip", Detail.STRIP, Vector2(0, 23), Vector2(80, 27), GOLD]],
	},
	"Hanoi_R03": {
		"color": VIOLET,
		"floor": ["R03_FloorLeft", "R03_FloorRight", "R03_FloorFarRight", "R03_UpperFloorLeft_ToR05"],
		"ceiling": ["R03_CeilingLeft", "R03_CeilingRight"],
		"deck": ["R03_Platform_Term1_HighLeft", "R03_MovingPlatform_Mid", "R03_Platform_Term3_HighRight", "R03_Platform_GateToR04"],
		"points": [
			["R03_DataTerminal_1", Detail.PANEL, Vector2(0, -4), Vector2(60, 43), PINK],
			["R03_DataTerminal_2", Detail.PANEL, Vector2(0, -4), Vector2(60, 43), CYAN],
			["R03_DataTerminal_3", Detail.PANEL, Vector2(0, -4), Vector2(60, 43), GOLD],
			["R03_Checkpoint_FirstSave", Detail.STRIP, Vector2(0, -76), Vector2(72, 22), MINT],
			["R03_ElevatorReception", Detail.SHAFT, Vector2(0, -104), Vector2(155, 178), CYAN],
			["R03_StorageSign", Detail.STRIP, Vector2(0, 5), Vector2(105, 31), GOLD],
		],
	},
	"Hanoi_R04": {
		"color": CYAN,
		"floor": ["R04_Floor"],
		"ceiling": ["R04_Ceiling"],
		"points": [
			["R04_ElevatorReception", Detail.SHAFT, Vector2(0, -130), Vector2(148, 232), CYAN],
			["R04_SkillStation_DOUBLE_JUMP", Detail.PANEL, Vector2(0, -91), Vector2(101, 94), MINT],
			["R04_Ladder_ToR01", Detail.SHAFT, Vector2(0, -80), Vector2(150, 144), VIOLET],
		],
	},
	"Hanoi_R05": {
		"color": PINK,
		"floor": ["R05_Floor"],
		"ceiling": ["R05_Ceiling"],
		"points": [
			["Portal_To_R03", Detail.STRIP, Vector2(72, -113), Vector2(100, 32), VIOLET],
			["Portal_To_City", Detail.STRIP, Vector2(-72, -113), Vector2(100, 32), GOLD],
		],
	},
	"Hanoi_R06": {
		"color": CYAN,
		"points": [
			["MainLadder", Detail.SHAFT, Vector2(0, -452), Vector2(437, 348), CYAN],
			["MainLadder", Detail.SHAFT, Vector2(0, -17), Vector2(437, 366), VIOLET],
			["MainLadder", Detail.SHAFT, Vector2(0, 432), Vector2(437, 346), CYAN],
			["UpToR04", Detail.STRIP, Vector2(0, 59), Vector2(144, 38), MINT],
			["DownToR01", Detail.STRIP, Vector2(0, -68), Vector2(144, 40), GOLD],
		],
	},
	"Hanoi_R03_HTC": {
		"color": GOLD,
		"points": [
			["Platform_1", Detail.DECK, Vector2(0, -13), Vector2(185, 24), GOLD],
			["Platform_2", Detail.DECK, Vector2(0, -13), Vector2(195, 24), CYAN],
			["Platform_3", Detail.DECK, Vector2(0, -13), Vector2(185, 24), GOLD],
			["Portal_To_R03", Detail.STRIP, Vector2(80, -103), Vector2(112, 34), GOLD],
		],
	},
	"Hanoi_MiniBoss1": {
		"color": VIOLET,
		"points": [
			["LeftDoor", Detail.SHAFT, Vector2(25, 38), Vector2(45, 142), CYAN],
			["RightDoor", Detail.SHAFT, Vector2(-25, 38), Vector2(45, 142), GOLD],
			["Deck", Detail.BUS, Vector2(-370, -55), Vector2(145, 24), VIOLET],
			["Deck", Detail.BUS, Vector2(370, -55), Vector2(145, 24), VIOLET],
		],
	},
}

static var _shared_add_mat: CanvasItemMaterial = null

var clock := 0.0
var entries: Array[Dictionary] = []
var rendered_count := 0
var _budget_clock := 0.0
var _glow: Texture2D
var _painting: ShaderMaterial
var _is_web := OS.has_feature("web")

static func room_key(id: String) -> String:
	match id:
		"Mini_Boss_1", "MiniBoss1": return "Hanoi_MiniBoss1"
		"R03_HTC", "M7_Boss": return "Hanoi_R03_HTC"
	return id


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = -1
	texture_filter = TEXTURE_FILTER_LINEAR
	_glow = PARTICLES.soft_texture()
	if _shared_add_mat == null:
		_shared_add_mat = CanvasItemMaterial.new()
		_shared_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_shared_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = _shared_add_mat


func bind_room(room: Node, id: String) -> void:
	entries.clear()
	var data: Dictionary = ROOMS.get(room_key(id), {})
	if data.is_empty():
		return
	var plate := room.get_node_or_null("LabPanorama/FoundryPainting") as Sprite2D
	if plate != null and plate.material is ShaderMaterial and plate.material.shader == GRADE:
		_painting = plate.material
		_update_painting()
	var tint: Color = data.color
	for key in ["floor", "ceiling"]:
		for node_name in data.get(key, []):
			var node := room.find_child(node_name, true, false) as Node2D
			if is_instance_valid(node):
				_add_surface_bands(node, key == "ceiling", tint)
	for node_name in data.get("deck", []):
		var node := room.find_child(node_name, true, false) as Node2D
		if is_instance_valid(node) and "size" in node:
			var size: Vector2 = node.get("size")
			_add_detail(node, Detail.DECK, Vector2(0, -size.y * 0.5 - 2), Vector2(size.x * 0.79, 26), tint)
	for point in data.get("points", []):
		var node := room.find_child(point[0], true, false) as Node2D
		if is_instance_valid(node):
			_add_detail(node, point[1], point[2], point[3], point[4])
	queue_redraw()


func _add_surface_bands(node: Node2D, overhead: bool, tint: Color) -> void:
	if not "polygon" in node:
		return
	var polygon: PackedVector2Array = node.get("polygon")
	var first := Vector2.ZERO
	var last := Vector2.ZERO
	var best := -INF if overhead else INF
	for index in polygon.size():
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		var leveled := absf(a.y - b.y) < 1.0 and absf(a.x - b.x) >= 112.0
		var better := a.y > best if overhead else a.y < best
		if leveled and better:
			first = a if a.x < b.x else b
			last = b if a.x < b.x else a
			best = a.y
	var distance := first.distance_to(last)
	if distance < 112.0:
		return
	var count := clampi(roundi(distance / (690.0 if overhead else 560.0)), 1, 12)
	for index in count:
		var at := first.lerp(last, (float(index) + 0.5) / float(count))
		var kind := Detail.CANOPY if overhead else Detail.BUS
		var extent := Vector2(minf(288.0, distance * 0.73), 130.0) if overhead else Vector2(minf(171.0, distance * 0.63), 25.0)
		var accent := tint.lerp(GOLD, 0.58) if index % 4 == 0 else tint
		_add_detail(node, kind, at + Vector2(0, 9.0 if overhead else -4.5), extent, accent)


func _add_detail(node: Node2D, kind: int, offset: Vector2, size: Vector2, tint: Color) -> void:
	var seed := int(String(node.name).hash() % 170) + entries.size() * 19
	entries.append({"source": weakref(node), "kind": kind, "offset": offset, "size": size, "tint": tint,
		"seed": float(seed) * 0.173})


func _process(dt: float) -> void:
	clock += dt * STYLE.atmosphere_speed
	_budget_clock += dt
	if _budget_clock >= (0.10 if _is_web else 0.033):
		_budget_clock = 0.0
		_update_painting()
		queue_redraw()


func _update_painting() -> void:
	if _painting != null:
		_painting.set_shader_parameter("lab_activity", STYLE.cyber_detail_gain if STYLE.atmosphere_enabled else 0.0)
		_painting.set_shader_parameter("lab_clock", clock)


func _exit_tree() -> void:
	if _painting != null:
		_painting.set_shader_parameter("lab_activity", 0.0)


func _draw() -> void:
	rendered_count = 0
	if not STYLE.atmosphere_enabled or STYLE.cyber_detail_gain <= 0.0:
		return
	var view := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var view_center := view.get_center()
	var cap := 5 if _is_web else MAX_VISIBLE
	var top_items: Array[Dictionary] = []
	for cue in entries:
		var anchor := cue.source.get_ref() as Node2D
		if not is_instance_valid(anchor) or not anchor.is_visible_in_tree():
			continue
		if cue.kind == Detail.STRIP and anchor is Area2D and not anchor.monitoring:
			continue
		if cue.kind == Detail.PANEL and "_activated" in anchor and bool(anchor.get("_activated")):
			continue
		var origin := to_local(anchor.to_global(cue.offset))
		var size: Vector2 = cue.size
		if view.intersects(Rect2(origin - size, size * 2.0)):
			var d := origin.distance_squared_to(view_center)
			var inserted := false
			for j in range(top_items.size()):
				if d < top_items[j].distance:
					top_items.insert(j, {"cue": cue, "at": origin, "distance": d})
					inserted = true
					break
			if not inserted and top_items.size() < cap:
				top_items.append({"cue": cue, "at": origin, "distance": d})
			elif top_items.size() > cap:
				top_items.pop_back()
	for item in top_items:
		_draw_detail(item.cue, item.at)
		rendered_count += 1


func _draw_detail(cue: Dictionary, at: Vector2) -> void:
	var tint: Color = cue.tint
	var span: Vector2 = cue.size
	var time: float = clock + cue.seed
	var gain: float = STYLE.cyber_detail_gain
	match cue.kind:
		Detail.BUS, Detail.DECK:
			_draw_conduit(at, span, tint, time, gain, cue.kind == Detail.DECK)
		Detail.CANOPY:
			_draw_canopy(at, span, tint, time, gain)
		Detail.PANEL:
			_draw_panel(at, span, tint, time, gain)
		Detail.STRIP:
			_draw_strip(at, span, tint, time, gain)
		Detail.SHAFT:
			_draw_shaft(at, span, tint, time, gain)


func _spill(at: Vector2, span: Vector2, tint: Color, power: float) -> void:
	draw_texture_rect(_glow, Rect2(at - span * 0.5, span), false, Color(tint, power))


func _draw_conduit(at: Vector2, span: Vector2, tint: Color, time: float, gain: float, on_deck: bool) -> void:
	# Only short packets illuminate the existing edge. The lane is blank between packets.
	var cycle := fposmod(time, 5.8) / 2.25
	var power := gain * sin(PI * clampf(cycle, 0.0, 1.0))
	_spill(at, Vector2(span.x * 1.21, span.y), tint, gain * (0.23 + power * 0.42))
	var samples := 3 if on_deck else 6
	for index in samples:
		var stop := (float(index) + 0.5) / float(samples)
		var position := at + Vector2((stop - 0.5) * span.x, 0.0)
		var chase := exp(-pow((stop - cycle) * 7.6, 2.0))
		var width := 7.0 + chase * 8.0
		draw_line(position - Vector2(width, 0), position + Vector2(width, 0), Color(tint, gain * (0.24 + chase * power * 0.61)), 1.65, true)


func _draw_canopy(at: Vector2, span: Vector2, tint: Color, time: float, gain: float) -> void:
	var breathing := 0.82 + 0.18 * sin(time * 0.67)
	var pool := at + Vector2(0, span.y * 0.28)
	_spill(pool, span, tint, gain * breathing * 0.54)
	_spill(at + Vector2(0, 5), Vector2(span.x * 0.8, 31), tint, gain * breathing * 0.73)
	draw_polyline_colors(PackedVector2Array([at - Vector2(span.x * 0.22, 0), at, at + Vector2(span.x * 0.22, 0)]),
		PackedColorArray([Color(tint, 0), Color(tint.lightened(0.33), gain * 0.78), Color(tint, 0)]), 1.6, true)
	var drip := fposmod(time, 7.7) / 0.62
	if drip < 1.0:
		var offset := Vector2(span.x * 0.14, 11.0 + drip * drip * 46.0)
		draw_line(at + offset, at + offset + Vector2(0.0, 3.0 + drip * 5.0),
			Color(tint.lightened(0.37), gain * sin(PI * drip) * 0.58), 1.1, true)


func _draw_panel(at: Vector2, span: Vector2, tint: Color, time: float, gain: float) -> void:
	_spill(at, span * 1.37, tint, gain * 0.21)
	var scan := fposmod(time, 4.9) / 1.14
	if scan >= 1.0:
		return
	var cursor := at + Vector2(0.0, lerpf(-span.y * 0.37, span.y * 0.37, scan))
	var power := gain * sin(PI * scan)
	_spill(cursor, Vector2(span.x * 0.91, 17.0), tint, power * 0.61)
	draw_line(cursor - Vector2(span.x * 0.4, 0), cursor + Vector2(span.x * 0.4, 0),
		Color(tint.lightened(0.31), power * 0.68), 1.05, true)
	for index in 3:
		var bit := cursor + Vector2(float(index - 1) * span.x * 0.30, float(index - 1) * 4.0)
		draw_rect(Rect2(bit, Vector2(2.0 + index, 2.0)), Color(tint, power * 0.64))


func _draw_strip(at: Vector2, span: Vector2, tint: Color, time: float, gain: float) -> void:
	var beat := smoothstep(0.21, 0.88, 0.5 + 0.5 * sin(time * 1.4))
	_spill(at, span * Vector2(1.22, 1.54), tint, gain * (0.20 + beat * 0.29))
	for i in range(4):
		var point := at + Vector2(float(i - 2) * span.x * 0.17, 0.0)
		var relay := 0.40 + 0.54 * exp(-pow((fposmod(time, 4.0) - i * 0.19) * 3.5, 2.0))
		draw_line(point, point + Vector2(span.x * 0.075, 0), Color(tint, gain * relay), 2.5, true)


func _draw_shaft(at: Vector2, span: Vector2, tint: Color, time: float, gain: float) -> void:
	for side in [-1.0, 1.0]:
		var seam := at + Vector2(side * span.x * 0.49, 0.0)
		_spill(seam, Vector2(57.0, span.y * 1.28), tint, gain * 0.35)
		var phase := fposmod(time + side * 0.69, 5.3) / 2.1
		for index in 5:
			var stop := float(index) / 4.0
			var light := gain * (0.32 + 0.64 * exp(-pow((stop - phase) * 7.5, 2.0)))
			var point := seam + Vector2(0.0, (stop - 0.5) * span.y)
			_spill(point, Vector2(33.0, 31.0), tint, light * 0.62)
			draw_line(point - Vector2(0.0, 5.0), point + Vector2(0.0, 6.0), Color(tint, light), 2.1, true)


extends RefCounted
## Painted atlas. Jets and discharges share the same convention: their emitter is at the right edge.

const ATLAS := preload("res://assets/vfx/world/medusam_approved_vfx.png")
const CELL := Vector2i(384, 192)
const MOTION := preload("res://assets/vfx/world/medusam_motion_frames.png")
const MOVEMENT := preload("res://assets/vfx/world/medusam_movement_poses.png")
const IMPULSE := preload("res://assets/vfx/world/medusam_impulse_poses.png")
const AIR_IMPULSE_ENDS := [0.021, 0.051, 0.084, 0.116, 0.166]
const AIR_IMPULSE_TRACK := 1
const THRUST_ENDS := [0.020, 0.047, 0.082, 0.113, 0.155]
const THRUST_TRACK := 3
const CHARGE_TRACK := 2
const CONTACT := 5

static func region(art: int) -> Rect2:
	return Rect2(Vector2i(art % 3, floori(float(art) / 3.0)) * CELL, CELL)

static func animation_frame(age: float, ends: Array) -> int:
	for i in ends.size():
		if age < ends[i]:
			return i
	return ends.size()

static func frame_region(track: int, frame: int) -> Rect2:
	return Rect2(Vector2i(frame, track) * CELL, CELL)

static func thrust(canvas: CanvasItem, anchor: Vector2, travel: Vector2, reach: float,
		width: float, tint: Color, gain: float, age: float) -> void:
	var frame := animation_frame(age, THRUST_ENDS)
	_paint(canvas, anchor, travel, reach, width * 2.0, tint, gain,
		MOVEMENT, frame_region(THRUST_TRACK, frame))

static func jump_impulse(canvas: CanvasItem, anchor: Vector2, travel: Vector2,
		reach: float, width: float, gain: float, age: float) -> void:
	var frame := animation_frame(age, AIR_IMPULSE_ENDS)
	_paint(canvas, anchor, travel, reach, width * 2.0, Color.WHITE, gain,
		IMPULSE, frame_region(AIR_IMPULSE_TRACK, frame))

static func charge_arc(canvas: CanvasItem, anchor: Vector2, outward: Vector2, reach: float,
		height: float, tint: Color, gain: float, frame: int) -> void:
	_paint(canvas, anchor, outward, reach, height, tint, gain,
		MOTION, frame_region(CHARGE_TRACK, frame))

static func flare(canvas: CanvasItem, anchor: Vector2, outward: Vector2, reach: float,
		height: float, tint: Color, gain: float) -> void:
	_paint(canvas, anchor, outward, reach, height, tint, gain, ATLAS, region(CONTACT))

static func _paint(canvas: CanvasItem, anchor: Vector2, travel: Vector2, reach: float,
		height: float, tint: Color, gain: float, atlas: Texture2D, source: Rect2) -> void:
	if gain <= 0.002 or reach <= 0.0 or height <= 0.0:
		return
	canvas.draw_set_transform(anchor, travel.angle())
	var area := Rect2(-reach, -height * 0.5, reach + 1.0, height)
	canvas.draw_texture_rect_region(atlas, area, source,
		Color(Color.WHITE.lerp(tint, 0.06), minf(gain, 1.0)))
	canvas.draw_set_transform(Vector2.ZERO)

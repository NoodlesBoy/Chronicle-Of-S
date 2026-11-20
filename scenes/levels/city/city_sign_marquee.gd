extends Control

@export_range(20.0, 300.0) var scroll_speed := 145.0
@export_range(0.0, 10.0) var center_hold := 2.0

func _ready() -> void:
	var title: Label = $BuildingName
	var center_x := (size.x - title.size.x) * 0.5
	var left_x := -title.size.x
	title.position.x = center_x

	var scroll := create_tween().set_loops()
	scroll.tween_interval(center_hold)
	scroll.tween_property(title, "position:x", left_x, (center_x - left_x) / scroll_speed)
	scroll.tween_property(title, "position:x", size.x, 0.0)
	scroll.tween_property(title, "position:x", center_x, (size.x - center_x) / scroll_speed)

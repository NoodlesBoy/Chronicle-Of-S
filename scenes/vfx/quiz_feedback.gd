extends Control
## Draws only frame/answer edges. Gameplay, text, input and rewards stay in QuizPanel.
var age := 0.0
var last_result := ""
var _profile: Resource
var _panel: WeakRef
var _focused: WeakRef
var _answer: WeakRef
var _focus_age := 1.0
var _result_age := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile = load("res://assets/vfx/world/polished_world.tres")
	z_index = 100

func setup(panel: Control) -> void:
	_panel = weakref(panel)
	reset_question()

func reset_question() -> void:
	age = 0.0
	last_result = ""
	_answer = null
	_focused = null
	_result_age = 1.0
	queue_redraw()

func focus(control: Control) -> void:
	_focused = weakref(control)
	_focus_age = 0.0
	queue_redraw()

func result(control: Control, correct: bool) -> void:
	_answer = weakref(control)
	last_result = "correct" if correct else "wrong"
	_result_age = 0.0
	queue_redraw()

func _process(dt: float) -> void:
	age += dt
	_focus_age += dt
	_result_age += dt
	queue_redraw()

func result_alpha() -> float:
	if last_result.is_empty(): return 0.0
	var phase := clampf(_result_age/maxf(float(_profile.quiz_feedback_duration),0.05),0,1)
	# Settle to a readable status instead of losing the correct/wrong symbol after its pulse.
	return 0.65+0.35*(1.0-smoothstep(0.15,1.0,phase))

func _control(reference: WeakRef) -> Control:
	if reference == null: return null
	var control := reference.get_ref() as Control
	return control if control != null and control.is_inside_tree() else null

func focused_answer() -> Control:
	var control := _control(_focused)
	if control == null or not control.has_focus(): return null
	if control is BaseButton and control.disabled: return null
	return control

func _corners(rect: Rect2, tint: Color, length: float, alpha: float) -> void:
	var color := Color(tint,alpha*float(_profile.quiz_gain))
	for x in [0.0,1.0]:
		for y in [0.0,1.0]:
			var at := rect.position+rect.size*Vector2(x,y)
			draw_line(at,at+Vector2(length*(1.0-2.0*x),0),color,1.25,true)
			draw_line(at,at+Vector2(0,length*(1.0-2.0*y)),color,1.25,true)

func _draw() -> void:
	if _profile == null or _profile.quiz_gain <= 0.0: return
	var panel := _control(_panel)
	if panel == null: return
	var rect := panel.get_global_rect().grow(4.0)
	var reveal := 1.0-smoothstep(0.08,0.32,age)
	_corners(rect,Color(0.5,0.9,1.0),lerpf(8,26,clampf(age/0.16,0,1)),reveal*0.8)
	var focused := focused_answer()
	if focused != null:
		var pulse := 0.22+(1.0-smoothstep(0.0,0.24,_focus_age))*0.48
		var focus_bounds := focused.get_global_rect().grow(2.0)
		_corners(focus_bounds,Color(0.5,0.9,1.0),9.0,pulse)
		var length := lerpf(12.0,minf(46.0,focus_bounds.size.x*0.3),smoothstep(0.0,0.16,_focus_age))
		var at := Vector2(focus_bounds.position.x+7.0,focus_bounds.end.y)
		draw_line(at,at+Vector2(length,0),Color(0.5,0.9,1.0,0.5*float(_profile.quiz_gain)),1.1,true)
	var answer := _control(_answer)
	if answer == null or last_result.is_empty(): return
	var fade := result_alpha()
	var tint := Color(0.48,1.0,0.73) if last_result == "correct" else Color(1.0,0.48,0.47)
	var ink := Color(tint,fade*float(_profile.quiz_gain))
	_draw_result_sweep(rect, tint)
	var bounds := answer.get_global_rect().grow(2.0)
	draw_rect(bounds,Color(tint,ink.a*0.18),false,4.0,true)
	draw_rect(bounds,ink,false,1.0,true)
	# The mark lives outside the panel, never over the answer or question text.
	var mark := Vector2(minf(rect.end.x+15.0,get_viewport_rect().size.x-17.0),rect.position.y+23.0)
	var reveal_mark := smoothstep(0.0,maxf(float(_profile.quiz_feedback_duration)*0.4,0.05),_result_age)
	if last_result == "correct":
		_trace_mark(PackedVector2Array([mark+Vector2(-6,0),mark+Vector2(-1,5),mark+Vector2(8,-7)]),ink,reveal_mark,1.8)
	else:
		_trace_mark(PackedVector2Array([mark-Vector2(5,5),mark+Vector2(5,5)]),ink,clampf(reveal_mark*2.0,0,1),1.6)
		_trace_mark(PackedVector2Array([mark+Vector2(-5,5),mark+Vector2(5,-5)]),ink,clampf(reveal_mark*2.0-1.0,0,1),1.6)

func _draw_result_sweep(rect: Rect2, tint: Color) -> void:
	var duration := maxf(float(_profile.quiz_feedback_duration) * 1.35, 0.30)
	var progress := _result_age / duration
	if progress >= 1.0 or not rect.has_area():
		return
	# Run once around the outside, then let the tail catch up and clear.
	var path := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y), rect.position])
	var perimeter := (rect.size.x + rect.size.y) * 2.0
	var head := perimeter * progress * 1.18
	var gain := float(_profile.quiz_gain) * (1.0 - smoothstep(0.90, 1.0, progress))
	var tail_length := perimeter * 0.18
	var offset := 0.0
	for edge in 4:
		var start := path[edge]
		var end := path[edge + 1]
		var length := start.distance_to(end)
		for band in 5:
			var stop := head - tail_length * float(band) / 5.0
			var from := maxf(stop - tail_length / 5.0, offset)
			var to := minf(stop, offset + length)
			if from >= to:
				continue
			var a := start.lerp(end, (from - offset) / length)
			var b := start.lerp(end, (to - offset) / length)
			var alpha := gain * pow(1.0 - float(band) / 5.0, 1.6)
			draw_line(a, b, Color(tint, alpha * 0.23), 5.0, true)
			draw_line(a, b, Color(tint.lerp(Color.WHITE, 0.38 if band == 0 else 0.0), alpha), 1.65, true)
		offset += length

func _trace_mark(points: PackedVector2Array, tint: Color, progress: float, width: float) -> void:
	var remaining := 0.0
	for i in range(1,points.size()): remaining += points[i-1].distance_to(points[i])
	remaining *= progress
	for i in range(1,points.size()):
		var length := points[i-1].distance_to(points[i])
		if remaining <= 0.0: break
		draw_line(points[i-1],points[i-1].lerp(points[i],minf(remaining/maxf(length,0.001),1.0)),tint,width,true)
		remaining -= length

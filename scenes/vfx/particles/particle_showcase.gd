extends Node2D

const FACTORY := preload("res://scenes/vfx/particles/particle_factory.gd")
var _dash: GPUParticles2D
var _age := 0.0
var _burst_clock := 1.8

func _ready() -> void:
	_label("MESAMAN · native GPU particles", Vector2(50,30), 26)
	_label("P1 · Hạt map / vàng kim", Vector2(70,115))
	_label("P2 · Checkpoint / hạt vàng đi lên", Vector2(670,115))
	_label("P3 · Khói mềm", Vector2(70,405))
	_label("P4 · Bụi chân", Vector2(450,405))
	_label("P5 · Dash cyan", Vector2(830,405))
	_label("1 / 2 / 3: phát lại tương tác, khói, bụi · hiệu ứng cũng tự phát lặp", Vector2(50,665), 17)
	FACTORY.spawn(self, FACTORY.ambient_motes(Vector2(510,190)), Vector2(330,250))
	_dash = FACTORY.spawn(self, FACTORY.dash_trail(), Vector2(900,540))
	queue_redraw()

func _label(text: String, at: Vector2, size := 20) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", size)
	add_child(label)

func _process(dt: float) -> void:
	_age += dt
	_burst_clock += dt
	var dash_phase := fmod(_age, 1.2) / 1.2
	_dash.position = Vector2(850 + dash_phase * 320, 540)
	_dash.emitting = dash_phase < 0.80
	if _burst_clock > 2.0:
		_burst_clock = 0.0
		_bursts()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: FACTORY.spawn(self, FACTORY.interact_sparkle(), Vector2(930,260))
			KEY_2: FACTORY.spawn(self, FACTORY.smoke_puff(), Vector2(235,555))
			KEY_3: FACTORY.spawn(self, FACTORY.dust_burst(), Vector2(615,555))

func _bursts() -> void:
	FACTORY.spawn(self, FACTORY.interact_sparkle(), Vector2(930,260))
	FACTORY.spawn(self, FACTORY.smoke_puff(), Vector2(235,555))
	FACTORY.spawn(self, FACTORY.dust_burst(), Vector2(615,555))

func _draw() -> void:
	for rect in [Rect2(50,100,550,260),Rect2(650,100,550,260),Rect2(50,390,350,245),Rect2(430,390,350,245),Rect2(810,390,390,245)]:
		draw_rect(rect, Color("101e2e"))
		draw_line(rect.position + Vector2(15,rect.size.y - 55), rect.end - Vector2(15,55), Color("38505d"), 1.0)

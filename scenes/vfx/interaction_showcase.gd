extends Node2D
## F6 visual workbench. Quiz buttons here demonstrate VFX without granting rewards.
const FX := preload("res://scenes/vfx/event_vfx.gd")
@export var world_style: Resource = preload("res://assets/vfx/world/polished_world.tres")
@export var autoplay := true
var _sam: CharacterBody2D
var _adapter: Node
var _boss: Node2D
var _door_age := 2.0
var _dash_age := 2.0
var _clock := 0.0
var _boss_mode := 0
var _quiz_fx: Control
var _quiz_buttons: Array[Button] = []
var _quiz_feedback: Label

func _ready() -> void:
	_label("INTERACTION VFX · CỬA / DASH / BOSS / CÂU HỎI",Vector2(30,18),26)
	_label("1 cửa · 2 dash · 3 boss · 4 đúng · 5 sai · Space phát lại · chỉnh World Style ở Local",Vector2(30,56),17)
	_label("CỬA · VIỀN MỞ KHÓA",Vector2(45,108),20)
	_label("BOSS · TRÚNG / CHUYỂN PHA / BỊ HẠ",Vector2(655,108),20)
	_label("DASH · DƯ ẢNH DÀI, TAN MỀM",Vector2(45,386),20)
	_label("CÂU HỎI · VIỀN PHẢN HỒI",Vector2(655,386),20)
	_label("F5 dùng sự kiện thật trong game · Cảnh này chỉ xem visual, không trao thưởng hay mở khóa.",Vector2(30,672),17)
	_sam = load("res://scenes/actors/sam/sam.tscn").instantiate()
	_sam.name = "PreviewSam"
	_sam.position = Vector2(110,550)
	_sam.z_index = 2
	add_child(_sam)
	_sam.set_physics_process(false)
	_sam.combat.set_physics_process(false)
	_adapter = Node.new()
	_adapter.set_script(load("res://scenes/vfx/particles/movement_particles.gd"))
	_adapter.actor_path = _sam.get_path()
	_adapter.ambient_enabled = false
	_adapter.dust_enabled = false
	add_child(_adapter)
	_adapter.set_physics_process(false)
	_boss = load("res://scenes/actors/m8/m8.tscn").instantiate()
	_boss.name = "PreviewBoss"
	_boss.boss_id = "vfx_preview_only"
	_boss.ai_enabled = false
	_boss.use_arena_bounds = false
	_boss.contact_damage = 0
	_boss.position = Vector2(940,319)
	_boss.scale = Vector2.ONE*0.75
	add_child(_boss)
	_boss.set_physics_process(false)
	_boss.set_process(false)
	_quiz_card()
	replay()

func _label(text: String, at: Vector2, size: int) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size",size)
	add_child(label)

func _quiz_card() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(662,428)
	panel.size = Vector2(566,192)
	var ink := StyleBoxFlat.new()
	ink.bg_color = Color("12283b")
	ink.border_color = Color("35798b")
	ink.set_border_width_all(1)
	ink.content_margin_left = 16
	ink.content_margin_right = 16
	ink.content_margin_top = 14
	ink.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel",ink)
	layer.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",8)
	panel.add_child(content)
	var question := Label.new()
	question.text = "Thiết bị nào lưu được tiến trình?"
	question.add_theme_font_size_override("font_size",20)
	content.add_child(question)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation",12)
	content.add_child(answers)
	_quiz_fx = Control.new()
	_quiz_fx.set_script(load("res://scenes/vfx/quiz_feedback.gd"))
	layer.add_child(_quiz_fx)
	_quiz_fx.setup(panel)
	for i in 2:
		var button := Button.new()
		button.text = "A. Trạm lưu" if i == 0 else "B. Cửa khóa"
		button.custom_minimum_size = Vector2(245,40)
		button.add_theme_font_size_override("font_size",19)
		button.pressed.connect(show_quiz_result.bind(i == 0))
		button.focus_entered.connect(_quiz_fx.focus.bind(button))
		answers.add_child(button)
		_quiz_buttons.append(button)
	_quiz_feedback = Label.new()
	_quiz_feedback.text = "Bấm đáp án để xem phản hồi."
	_quiz_feedback.add_theme_font_size_override("font_size",17)
	content.add_child(_quiz_feedback)

func show_quiz_result(correct: bool) -> void:
	var button := _quiz_buttons[0 if correct else 1]
	_quiz_fx.result(button,correct)
	_quiz_feedback.text = "Chính xác · viền xanh dịu" if correct else "Chưa đúng · vẫn có thể chọn lại"

func play_door() -> void:
	_door_age = 0.0
	FX.spawn(self,Vector2(310,233),"door",Vector2(50,156))

func play_dash() -> void:
	_sam.position = Vector2(110,550)
	_sam.dash_left = 0.0
	_adapter._physics_process(0.0)
	_dash_age = 0.0

func play_boss(mode := -1) -> void:
	var kind: String = ["boss_hit","boss_phase","boss_defeat"][_boss_mode if mode < 0 else mode]
	_boss.get_node("BossVFX")._emit(kind)
	_boss_mode = (_boss_mode+1)%3

func replay() -> void:
	_clock = 0.0
	play_door()
	play_dash()
	play_boss()

func _process(dt: float) -> void:
	_clock += dt
	_door_age += dt
	_dash_age += dt
	var active := _dash_age < 0.24
	_sam.position.x = lerpf(110,500,clampf(_dash_age/0.24,0,1))
	_sam.dash_left = maxf(0.0,0.24-_dash_age)
	_sam.velocity = Vector2(1500 if active else 0,0)
	_sam.visuals.set_pose(1.0,active)
	_adapter._physics_process(dt)
	# The workbench paints its opaque cards at z=0; put snapshots above them.
	for ghost in _adapter._ghost_pool: ghost.z_index = 1
	if autoplay and _clock >= 2.2: replay()
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_1: play_door()
		KEY_2: play_dash()
		KEY_3: play_boss()
		KEY_4: show_quiz_result(true)
		KEY_5: show_quiz_result(false)
		KEY_SPACE: replay()

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("09131f"))
	for rect in [Rect2(28,92,590,252),Rect2(640,92,612,252),Rect2(28,370,590,274),Rect2(640,370,612,274)]:
		draw_rect(rect,Color("102333"))
		draw_line(rect.position+Vector2(14,rect.size.y-28),rect.end-Vector2(14,28),Color("375867"),1.0)
	var frame := Rect2(275,147,70,180)
	draw_rect(frame,Color("294958"),false,3.0)
	var height := 156.0*(1.0-smoothstep(0.10,0.72,_door_age))
	if height > 0:
		var door := Rect2(285,155,50,height)
		draw_rect(door,Color("29495c"))
		draw_rect(door,Color("73b8c4"),false,1.0)

extends Camera2D
## Camera rung theo "trauma" (bình phương -> rung nhỏ thì rất nhẹ).
## Có trần trauma do người gọi truyền vào -> đỡ đạn liên tục không bị rung chồng chất.
## Đếm theo thời gian thật nên vẫn tắt dần đúng khi đang hit stop.

@export_range(0.0, 40.0, 0.5, "suffix:px") var max_offset := 7.0
@export_range(0.1, 10.0, 0.1) var decay_per_sec := 2.6
@export_range(1.0, 80.0, 1.0) var frequency := 28.0
## Làm tròn offset về pixel nguyên (giữ nét pixel art).
@export var pixel_snap := true

var trauma := 0.0
var _noise := FastNoiseLite.new()
var _last_us := 0
var _time := 0.0


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 1.0
	_last_us = Time.get_ticks_usec()


func add_trauma(amount: float, cap := 1.0) -> void:
	trauma = minf(maxf(trauma, minf(trauma + amount, cap)), 1.0)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_us) / 1_000_000.0, 0.1)
	_last_us = now
	_time += dt
	trauma = maxf(0.0, trauma - decay_per_sec * dt)
	var s := trauma * trauma
	var o := Vector2(_noise.get_noise_2d(_time * frequency, 0.0), _noise.get_noise_2d(0.0, _time * frequency)) * max_offset * s
	offset = o.round() if pixel_snap else o

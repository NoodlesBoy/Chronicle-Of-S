extends Node
## One zone music player, one ambience layer, ten reusable one-shot voices.
const MIX := preload("res://assets/audio/gameplay/mix.tres")
const BASE := "res://assets/audio/"
const CUES := {
	"jump":"gameplay/jump.ogg",
	"double_jump":"gameplay/double_jump.ogg",
	"land":"gameplay/land.ogg",
	"dash":"gameplay/dash.ogg",
	"slash_1":"gameplay/slash_1.ogg", "slash_2":"gameplay/slash_2.ogg", "slash_3":"gameplay/slash_3.ogg",
	"slash":"gameplay/slash_1.ogg",
	"charged_slash":"gameplay/charged_slash.mp3",
	"step_1":"gameplay/step_1.ogg", "step_2":"gameplay/step_2.ogg", "step_3":"gameplay/step_3.ogg",
	"pickup_item":"gameplay/pickup_item.ogg",
	"heal":"gameplay/heal.ogg",
	"door_break":"gameplay/door_break.ogg",
	"laser_gate":"gameplay/laser_gate.ogg",
	"laser_zap":"gameplay/laser_gate.ogg",
	"map_reveal_lab":"gameplay/map_reveal_lab.mp3",
	"monster_step":"gameplay/monster_step.ogg",
	"monster_laser":"gameplay/monster_laser.ogg",
	"monster_small_laser":"gameplay/monster_small_laser.ogg",
	"monster_small_death":"gameplay/monster_small_death.ogg",
	"monster_death":"gameplay/monster_death.ogg",
	"boss_warning":"gameplay/boss_warning.ogg",
	"boss_stomp":"gameplay/boss_stomp.mp3",
	"boss_laser":"gameplay/boss_laser.mp3",
	"boss_clone_attack":"gameplay/boss_clone_attack.mp3",
	"boss_clone_fly":"gameplay/boss_clone_fly.mp3",
}
const CORE_PRELOAD_CUES: PackedStringArray = [
	"jump", "double_jump", "land", "dash",
	"slash_1", "slash_2", "slash_3",
	"step_1", "step_2", "step_3", "heal",
]
@export var mix: Resource = MIX
var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var last_played: Dictionary = {}
var events := 0
var last_key := ""
var zone := ""
var _room_key := ""
var _gm: Node
var _cache: Dictionary = {}
var _cached_player: Node2D = null
var _last_muted: int = -1
var _last_duck: float = 999.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gm = get_parent()
	music = _gm._bgm_player
	ambience = AudioStreamPlayer.new(); ambience.name = "ZoneAmbience"; add_child(ambience)
	for i in 10:
		var voice := AudioStreamPlayer.new()
		voice.name = "Cue%d"%i
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(voice); voices.append(voice)
	_rng.randomize()
	call_deferred("_preload_core_cues")

func _preload_core_cues() -> void:
	for cue in CORE_PRELOAD_CUES:
		preload_cue(cue)

func preload_cue(key: String) -> void:
	if CUES.has(key):
		_stream(BASE + str(CUES[key]), false)

func preload_track(rel_path: String, looped: bool = true) -> void:
	_stream(BASE + rel_path, looped)

func _stream(path: String, looped: bool = false) -> AudioStream:
	if _cache.has(path): return _cache[path]
	var stream: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if stream == null and FileAccess.file_exists(path):
		stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path)) if path.ends_with(".ogg") else AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
	if stream is AudioStreamWAV:
		stream = stream.duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
		if looped: stream.loop_begin = 0; stream.loop_end = roundi(stream.get_length()*float(stream.mix_rate))
	elif stream is AudioStreamOggVorbis:
		stream = stream.duplicate()
		stream.loop = looped
	elif stream is AudioStreamMP3:
		stream = stream.duplicate()
		stream.loop = looped
	_cache[path] = stream
	return stream

func set_room(id: String, scene_path: String = "") -> void:
	var key := id+scene_path
	if key != _room_key: stop_cues(); _room_key = key
	if id.begins_with("Trial_"): return
	var next := ""
	if id == "BOSS": next = "boss"
	elif _gm.is_hanoi_r01_r06_room(id,scene_path): next = "lab"
	elif id == "Town" or "/city/" in scene_path: next = "city"
	if next == zone: return
	zone = next
	stop_cues()
	if zone.is_empty():
		music.stop(); music.stream = null; ambience.stop(); ambience.stream = null
		_gm._current_bgm_key = ""; return
	var music_path := "gameplay/music_boss.ogg" if zone == "boss" else ("gameplay/music_lab.mp3" if zone == "lab" else "gameplay/music_city.ogg")
	var amb_path := "gameplay/ambient_lab.ogg" if (zone == "lab" or zone == "boss") else "gameplay/ambient_city.ogg"
	music.stream = _stream(BASE+music_path,true)
	ambience.stream = _stream(BASE+amb_path,true)
	_gm._current_bgm_key = zone
	music.play(); ambience.play(); _process(0.0)

func play_cue(key: String, variation: float = 0.0, origin: Vector2 = Vector2.INF) -> void:
	if not _gm.audio_enabled or not CUES.has(key): return
	var ui := key == "pickup_item"
	if get_tree().paused and not ui: return
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	var actor := _cached_player
	var distance_gain := 1.0
	if origin.is_finite() and actor != null:
		var distance := origin.distance_to(actor.global_position)
		if distance > 1000.0: return
		distance_gain = clampf(1.0-distance/1100.0,0.1,1.0)
	var now := Time.get_ticks_msec()
	var token := "elevator" if key.begins_with("elevator_") else key
	var gap := 1800 if token == "elevator" else 100
	if now-int(last_played.get(token,-10000)) < gap: return
	var voice: AudioStreamPlayer
	for candidate in voices:
		if not candidate.playing: voice = candidate; break
	if voice == null: return # Never steal important feedback or grow the voice pool.
	var stream := _stream(BASE+str(CUES[key]))
	if stream == null: return
	voice.process_mode = Node.PROCESS_MODE_ALWAYS if ui else Node.PROCESS_MODE_PAUSABLE
	voice.stream = stream
	var db: float = mix.sfx_db
	if key.begins_with("step_"): db = mix.footsteps_db
	elif key.begins_with("monster_"): db = mix.monster_db
	elif key in ["jump", "double_jump", "land"]: db += linear_to_db(0.60)
	voice.volume_db = db+linear_to_db(distance_gain)
	voice.pitch_scale = 1.0+_rng.randf_range(-minf(absf(variation),0.08),minf(absf(variation),0.08))
	voice.play()
	last_played[token] = now; last_key = key; events += 1

func _process(_dt: float) -> void:
	if not is_instance_valid(music): return
	var muted: bool = not _gm.audio_enabled
	var duck: float = mix.menu_duck_db if get_tree().paused else 0.0
	var muted_int := 1 if muted else 0
	if muted_int != _last_muted or not is_equal_approx(duck, _last_duck):
		_last_muted = muted_int
		_last_duck = duck
		music.volume_db = mix.music_db + duck
		ambience.volume_db = mix.ambience_db + duck
		music.stream_paused = muted
		ambience.stream_paused = muted
		if muted:
			stop_cues()

func stop_cues() -> void:
	for voice in voices: voice.stop(); voice.stream = null
	last_played.clear()

func shutdown() -> void:
	stop_cues()
	if is_instance_valid(music): music.stop(); music.stream = null
	if is_instance_valid(ambience): ambience.stop(); ambience.stream = null
	_cache.clear(); zone = ""; _room_key = ""

func _exit_tree() -> void: shutdown()

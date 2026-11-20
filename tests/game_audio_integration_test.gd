extends SceneTree
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, text: String) -> void:
	if not ok: failures += 1; push_error(text)
func run() -> void:
	var gm = root.get_node("GameManager")
	if not gm.has_method("play_sfx"):
		push_error("Need supplied audio integrated into real events with bounded mixing"); quit(1); return
	gm.update_room_bgm("Hanoi_R01")
	var audio = gm.get_node("GameAudio")
	check(audio.music.playing and audio.ambience.playing,"Lab starts new music and ambience")
	check(audio.music.stream.loop and audio.ambience.stream.loop,"Both zone layers loop using supplied converted recordings")
	for key in audio.CUES:
		var source = audio._stream(audio.BASE+str(audio.CUES[key]))
		check(source != null and source.get_length() > 0.0 and source.get_length() < 8.0,"Each mapped gameplay cue loads as short valid audio: "+key)
	var track = audio.music.stream
	gm.update_room_bgm("Hanoi_R02")
	check(audio.music.stream == track,"Same-zone room transitions preserve track, no restart")
	gm.update_room_bgm("Town")
	check(audio.zone == "city" and audio.music.stream != track and audio.ambience.playing,"City selects supplied city music and ambience")
	gm.play_sfx("dash")
	gm.update_room_bgm("Trial_dash")
	check(audio.voices.all(func(v): return not v.playing),"Entering a skill trial clears old room cues while preserving music")
	check(audio.zone == "city","Skill trial preserves the current zone music")
	gm.play_sfx("jump")
	gm.update_room_bgm("Town")
	check(audio.voices.all(func(v): return not v.playing),"Returning from a trial clears its cues even in the same zone")
	gm.update_room_bgm("Opening")
	check(not audio.music.playing and not audio.ambience.playing,"Unassigned scene stops old zone audio")
	gm.audio_enabled = false
	var before: int = audio.events
	gm.play_sfx("slash_1"); audio._process(0.01)
	check(audio.events == before and not audio.music.playing,"Mute prevents new cues")
	gm.audio_enabled = true
	gm.play_sfx("pickup_item"); gm.play_sfx("pickup_item")
	check(audio.events == before+1,"Research hook and popup deduplicate pickup sound")
	paused = true; gm.play_sfx("dash"); check(audio.events == before+1,"Paused gameplay cannot start dash sound")
	paused = false
	for key in audio.CUES:
		audio.last_played.clear(); gm.play_sfx(key)
	check(audio.voices.size() == 10,"Fixed voice pool caps simultaneous sound nodes")
	var voice_count := audio.get_child_count()
	for i in 100: gm.play_sfx("unknown"); gm.play_sfx("elevator_motor")
	check(audio.get_child_count() == voice_count,"Unknown/repeated cues never grow players")
	gm.has_crowbar = true
	for key in ["s1_color_unlocked","s1_intro_shown","r02_checkpoint_intro_shown","r03_entry_intro_shown"]: gm.set_meta(key,true)
	set_meta("opening_start_room","Hanoi_R01")
	var game = load("res://scenes/main/main.tscn").instantiate(); root.add_child(game); current_scene = game
	for i in 3: await process_frame
	game.player.set_physics_process(false)
	audio.last_played.clear(); before = audio.events
	audio.stop_cues()
	game.player.begin_jump(false)
	check(audio.events == before+1 and audio.last_key == "jump","Actual jump starts single jump cue")
	game.player.begin_jump(true)
	check(audio.events == before+2 and audio.last_key == "double_jump","Actual air jump starts double-jump cue")
	var slash = game.player.get_node("Combat/SlashVisual")
	before = audio.events; audio.last_played.clear(); slash.play_slash(Vector2.RIGHT,false,"THIRD")
	check(audio.events == before+1 and audio.last_key == "slash_3","Actual third-slash presentation chooses stronger short cue")
	game.queue_free(); await process_frame; await process_frame
	audio.shutdown()
	for sfx in root.find_children("*","AudioStreamPlayer",true,false): sfx.stop(); sfx.stream = null
	if failures == 0: print("PASS: supplied tracks/cues, zone continuity, mute, pause, pickup dedup, voice cap, actual jump and third slash")
	await preload("res://tests/vfx_test_cleanup.gd").finish(self,1 if failures else 0)

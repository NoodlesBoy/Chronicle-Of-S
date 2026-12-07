extends RefCounted
## The new Demo starts looping BGM. Release its playback before fast headless exit.
static func finish(tree: SceneTree, code: int = 0) -> void:
	var wu := load("res://systems/web/web_warmup.gd") as Script
	if wu != null and wu.has_method("clear_room_cache"):
		wu.call("clear_room_cache")
	for voice in tree.root.find_children("*","AudioStreamPlayer",true,false):
		voice.stop(); voice.stream = null
	var gm = tree.root.get_node_or_null("GameManager")
	if gm != null and gm.has_node("GameAudio"): gm.get_node("GameAudio").shutdown()
	if gm != null and is_instance_valid(gm._bgm_player):
		gm._current_bgm_key = ""
		gm._bgm_player.stop()
		gm._bgm_player.stream = null
		gm._hanoi_bgm_stream = null
	# Wait for the real audio mixing thread, independently of test simulation speed.
	var release_at := Time.get_ticks_msec()+300
	while Time.get_ticks_msec() < release_at: await tree.process_frame
	tree.quit(code)

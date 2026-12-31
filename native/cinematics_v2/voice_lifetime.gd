extends RefCounted
## stop() schedules FADE_OUT_TO_DELETION on the audio thread in 4.7.2.
## A scene can leave between the last mix and AudioServer::finish(). Only the
## root window (application shutdown) may wait for that final audio quantum.
## There is no wait on pause, stream-out, vehicle removal or scene replacement.
static var pending_usec := 0

static func track(tree:SceneTree):
	if not tree.root.tree_exiting.is_connected(_finish_mix):
		tree.root.tree_exiting.connect(_finish_mix, CONNECT_ONE_SHOT)

static func release(player:Node):
	if not is_instance_valid(player): return
	var active:bool = player.playing or player.has_stream_playback()
	player.stop()
	player.stream = null
	if active: pending_usec = Time.get_ticks_usec()

static func _finish_mix():
	if pending_usec == 0: return
	var deadline := pending_usec + 85000
	while Time.get_ticks_usec() < deadline:
		var last_mix := Time.get_ticks_usec() - int(AudioServer.get_time_since_last_mix() * 1000000.)
		if last_mix > pending_usec: break
		OS.delay_usec(500)
	pending_usec = 0

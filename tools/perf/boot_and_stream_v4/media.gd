extends SceneTree
const Credits = preload("res://native/core/boot/credits.gd")
func _initialize():
	run.call_deferred()

func run():
	var notice := Credits.notices()
	assert("Permission is hereby granted" in notice.engine and "OPEN FONT LICENSE" in notice.font)
	print("NOTICE components=",notice.components.size()," licenses=",notice.licenses.size())
	var font := Credits.signage_font()
	for code in "negrWinter — Морозов Аурелия Ноктис Синьхай Ёё 0123456789 /".to_utf32_buffer().to_int32_array():
		assert(font.base_font.has_char(code))
	for code in "山川水江船厂茶新海".to_utf32_buffer().to_int32_array():
		assert(font.fallbacks[0].has_char(code))
	print("FONT ",font.get_string_size("Синьхай · 新海 船厂 茶山",HORIZONTAL_ALIGNMENT_LEFT,-1,18))
	for id in ["rain","wind","roof"]:
		var used := OS.get_static_memory_usage()
		var start := Time.get_ticks_usec()
		var clip := load("res://assets/environment_sfx/"+id+".ogg") as AudioStreamOggVorbis
		var load_us := Time.get_ticks_usec()-start
		var bytes := OS.get_static_memory_usage()-used
		assert(clip and clip.get_length()>.2)
		var original := clip.loop
		var stream := clip.duplicate() as AudioStreamOggVorbis
		stream.loop = true
		var voice := AudioStreamPlayer.new()
		voice.stream = stream
		root.add_child(voice)
		voice.play(stream.get_length()-.1)
		await create_timer(.42).timeout
		assert(voice.playing and voice.get_playback_position()<stream.get_length()-.1 and clip.loop==original)
		print("OGG ",id," duration=",stream.get_length()," load_us=",load_us," static_delta=",bytes,
			" after_loop=",voice.get_playback_position())
		voice.stop()
		voice.queue_free()
	await create_timer(.15).timeout
	print("PASS font coverage and three soundscape loop boundaries")
	quit()

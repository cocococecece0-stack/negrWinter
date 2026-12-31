extends SceneTree
## Two shell launches per process. Long walks to the selector are shortened.
## No photos, exports or production profiles.
func _initialize():
	if not OS.is_debug_build() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	call_deferred("run")

func wait(n:int):
	for i in n: await process_frame

func run():
	seed(9901)
	var buses:=AudioServer.bus_count
	var rounds:=2 if not OS.get_cmdline_user_args().has("--stress") else 10
	for i in rounds:
		var before:=Time.get_ticks_usec()
		assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
		await scene_changed
		var shell:=current_scene
		await process_frame
		var paint:=Time.get_ticks_usec()-before
		while current_scene==shell:
			assert(Time.get_ticks_usec()-before<120000000)
			await process_frame
		var g:=current_scene
		assert(g.scene_file_path=="res://native/main.tscn" and g.ready_to_play)
		assert(g.get_node("Wave5Media").store.active.is_empty())
		await wait(4)
		var film=g.get_node("CutsceneDirector")
		var a=film.audio
		var pad=g.ui.touch
		print("START ",i," first_tick_us=",paint," entry_4_frames_us=",Time.get_ticks_usec()-before,
			" display=",DisplayServer.get_name()," renderer=",RenderingServer.get_current_rendering_method())
		var weak=weakref(film)
		if rounds==10:
			pad.press(KEY_V)
			await wait(12)
			assert(g.flying)
			pad.press(KEY_V)
			pad.press(KEY_M)
			assert(g.ui.menu=="map")
			g.command(KEY_1)
			await wait(6)
			g.ui.hub.open("phone")
			await wait(2)
			assert(paused and g.ui.hub.visible)
			g.ui.hub.close()
			g.ui.hub.open("pause")
			await wait(2)
			assert(paused)
			g.ui.hub.close()
			for n in 3:
				if g.weather!=2: g.command(KEY_P)
			g.hero.position=g.car.to_global(Vector3(0,.12,4.05))
			assert(g.car.selector(g.hero.position))
			var prior:String=g.car.spec.key
			pad.press(KEY_E)
			assert(g.car.spec.key!=prior)
			g.hero.position=g.car.to_global(Vector3(-1.98,.06,.1))
			await wait(4)
			pad.press(KEY_E)
			await wait(180)
			assert(g.car.occupied and not g.car.swinging)
			if not g.car.cockpit: pad.press(KEY_C)
			a.select_radio(0,false)
			await wait(12)
			var bus:=AudioServer.get_bus_index("Radio")
			var level:=AudioServer.get_bus_volume_db(bus)
			assert(a.begin_link("check","Слышно?",2.))
			a.finish_link("stale")
			await wait(24)
			assert(not paused and AudioServer.get_bus_volume_db(bus)<level-10.)
			a.finish_link("check",true)
			await wait(24)
			assert(absf(AudioServer.get_bus_volume_db(bus)-level)<.1)
			assert(a.field.strokes>0 and g.car.coach.rain.bus==&"SFX")
			assert(g.car.audio.motor==null or g.car.audio.motor.bus==&"SFX")
			print("CABIN ",i," ",prior," -> ",g.car.spec.key," strokes=",a.field.strokes)
			pad.press(KEY_E)
			await wait(180)
			assert(not g.car.occupied and not g.car.swinging)
		unload_current_scene()
		await wait(4)
		assert(not weak.get_ref() and AudioServer.bus_count==buses and get_node_count()==1)
	print("AUDIO_LOOP_PASS ",rounds)
	quit()

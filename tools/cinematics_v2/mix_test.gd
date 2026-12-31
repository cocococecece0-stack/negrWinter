extends SceneTree
const Audio=preload("res://native/cinematics_v2/audio_director.gd")
func _initialize():
	if not OS.is_debug_build() or not OS.get_cmdline_user_args().has("--cine-test") or not OS.get_environment("XDG_DATA_HOME").contains("campaign-"):
		quit(2)
		return
	call_deferred("run")

func run():
	var old:=AudioServer.bus_count
	var cam:=Camera3D.new()
	root.add_child(cam)
	for lap in 3:
		var a:=Audio.new()
		root.add_child(a)
		assert(AudioServer.get_bus_index("Voice")>0 and a.pool.size()==8)
		if lap>0:
			assert(a.station==1)
			a.select_radio(-1)
		a.environment(2,false,.9,.5,.8)
		a.space("cabin")
		a.action_impact("wiper",Vector3.FORWARD,.9,"wiper")
		for tick in 45:
			a.environment(2,false,.9,.5,.8)
			await process_frame
		print("CABIN ",a.stats()," cutoff=",a.lpf.cutoff_hz)
		assert(a.lpf.cutoff_hz<1500 and a.loops.size()==3)
		for tick in 24:
			a.space("cabin",tick/23.)
			await process_frame
		a.space("street")
		assert(a.lpf.cutoff_hz>11000)
		a.environment(0,true,0.,.42,.1)
		for i in 6:
			var s=["snow","asphalt","stone","puddle","wood","metal"][i]
			if i==4: a.space("hall")
			for foot in 3:
				var id: String=s+str(foot)
				cam.rotation.y=.2*foot
				a.footstep(s,"R" if foot%2 else "L",Vector3(-.7 if foot%2 else .7,-.8,-.6),.95,id)
				a.footstep(s,"R",Vector3.ZERO,.5,id)
				for tick in 14: await process_frame
			assert(a.variations[s]==0)
			print("FOOT ",s," ",a.stats())
		a.environment(3,true,.73,.51,.82,.9)
		a.space("tunnel")
		for index in 3:
			a.select_radio(index)
			for tick in 38: await process_frame
		assert(a.lpf.cutoff_hz<2200 and a.mist>.8)
		print("FOG ",a.mist," cutoff=",a.lpf.cutoff_hz)
		a.select_radio(1)
		a.action_impact("rewind",Vector3(-1,0,-2),.95,"turn")
		for tick in 68: await process_frame
		for j in 16: a.action_impact("door",Vector3.FORWARD,.9,"pressure%d"%j)
		a.action_impact("bell",Vector3.FORWARD,1.,"important")
		assert(a.stats().playing<=8 and a.stats().loops<=8)
		assert(a.pool.any(func(p):return p.get_meta("kind","")=="bell"))
		print("MIX ",lap," ",a.stats()," room=",a.room.wet)
		for tick in 30: await process_frame
		a.queue_free()
		for j in 4: await process_frame
		assert(AudioServer.bus_count==old and get_node_count()==2)
	cam.queue_free()
	await process_frame
	# Fixed ticks can outrun the Dummy mixer. Drain outside the measured case.
	OS.delay_msec(220)
	for i in 12: await process_frame
	print("PASS mix")
	quit()

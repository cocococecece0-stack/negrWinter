extends "res://tools/flight/pilot.gd"
## Hold the flight-only thrust finger through fold and take off again
## without touching a thruster. An old contact must not become a new command.
func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-") and "--disposable" in OS.get_cmdline_user_args())
	await prepare()
	assert(scene_id>=0)
	launch()
	await frames(7)
	touch(2,point("RUN"),true)
	await frames(5)
	check(pad.touches.get(2)=="POWER","air power held")
	touch(5,point("WING"),true)
	touch(5,point("WING"),false)
	check(not air(),"manual fold")
	check(not pad.touches.has(2),"retire air roles on fold")
	launch()
	await frames(4)
	check(f.phase!="boost","stale boost must not be replayed")
	touch(2,point("RUN"),false)
	print("AIR_ROLES ",pad.touches," ",f.phase)
	await land()
	await finish()

extends "res://tools/flight/pilot.gd"
## Same real save, flight rig and campaign before and after each takeoff.
func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") and "--disposable" in OS.get_cmdline_user_args())
	await prepare()
	assert(scene_id==0 and not game.world.transient)
	var ticket=game.get_node("Campaign")
	var overlay=pad.overlay
	for lap in 2:
		overlay.sync()
		check(ticket.cached.event=="spool" and overlay.book.action=="OPEN_TICKET","cassette available on foot")
		before=at()
		launch()
		await hold(.15)
		overlay.sync()
		check(air() and ticket.cached.event.is_empty(),"no airborne campaign offer")
		check(overlay.book.action.is_empty() and overlay.book.tip.is_empty(),"no airborne use prompt")
		print("AIR_CONTEXT ",lap," event=",ticket.cached.event," action=",overlay.book.action," tip=",overlay.book.tip)
		if overlay.book.action.is_empty():
			overlay.extra()
			check(ticket.opened.is_empty() and not paused,"stale action ignored")
		await hold(.85)
		await land()
		overlay.sync()
		check(ticket.cached.event=="spool" and overlay.book.action=="OPEN_TICKET","cassette returns after landing")
	await finish()

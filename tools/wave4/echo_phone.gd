extends "res://tools/living_v4/scene.gd"
## Disposable world. Same USE, resident, regional clock, phone and devices as the player.
func _run():
	assert("--disposable" in OS.get_cmdline_user_args() and OS.get_environment("XDG_DATA_HOME").contains("campaign-"))
	Engine.physics_ticks_per_second=30 if "--hz30" in OS.get_cmdline_user_args() else 60
	await launch()
	var core=demo.causal
	manager=core.get_node("Neighborhood")
	if not demo.transit.opened:demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(18)
	await meet("alina",Vector3.FORWARD*1.55)
	assert(not manager.life.event("alina","meet").is_empty())
	demo.world.transient=false
	if manager.life.event("alina","inv").is_empty():assert(perform("alina","invite"))
	var invitation:Dictionary=manager.life.event("alina","inv")
	assert(not invitation.is_empty())
	var id:String=invitation.event_id
	var zone:String=core.current_region()
	var timeline:=str(core.db.generation)
	assert(not core.echo_apply(id,"other",zone,true) and not core.echo_apply(id,timeline,"NOCTIS",true))
	assert(not core.echo_apply(id,timeline,zone,false))
	var hub=touch.overlay.hub
	hub.open("phone")
	hub.surface.choose("app/echo")
	var sheet=hub.surface
	for j in sheet.stream.size():
		if sheet.entry.get("id")==id:break
		sheet.choose("next")
	assert(sheet.entry.id==id)
	sheet.choose("chrono")
	assert(sheet.pending==id and core.db.effective.has(id))
	sheet.choose("cancel")
	assert(core.db.effective.has(id))
	sheet.choose("chrono")
	sheet.choose("confirm")
	assert(not paused and not hub.visible and not core.db.effective.has(id))
	assert(not manager.life.event("alina","meet").is_empty())
	assert(not core.echo_apply(id,timeline,zone,true))
	assert(demo.world.load_world() and not core.db.effective.has(id))
	assert(perform("alina","invite"))
	var again:Dictionary=manager.life.event("alina","inv")
	assert(again.event_id!=id)
	core.db.advance(12.1)
	assert(not core.echo_apply(again.event_id,timeline,zone,true))
	print("SHORT_PASS timeline=",timeline," ticket=",core.world.save_slot)
	var door:="morozov/north/demo/flat01/door"
	p.position=Vector3(-15.,1.,1.6)
	p.velocity=Vector3.ZERO
	await ticks(15)
	core.ghost.clear()
	await ticks(7)
	p.position.x+=.18
	assert(not demo.world.states[door].active and demo.interiors.interact(door))
	await ticks(8)
	assert(demo.world.states[door].active and demo.interiors.interact(door))
	await ticks(9)
	assert(core.can_replay() and not demo.world.states[door].active)
	var seq:int=core.db.seq
	var n:int=demo.world.next_event_id
	hub.open("phone")
	hub.surface.choose("app/echo")
	assert(hub.surface.entry.id=="trace")
	hub.surface.choose("chrono")
	assert(not paused and core._trace and core._traveller)
	await ticks(38)
	assert(not core._trace and demo.world.states[door].active)
	assert(demo.world.next_event_id==n+1 and core.db.seq==seq)
	assert(demo.interiors.interact(door))
	assert(core.replay_path())
	await ticks(52)
	assert(not demo.world.states[door].active and demo.world.next_event_id==n+2)
	print("GHOST_PASS hz=",Engine.physics_ticks_per_second," opens=1 additional_grants=",core.db.seq-seq)
	demo.queue_free()
	await ticks(8)
	quit()

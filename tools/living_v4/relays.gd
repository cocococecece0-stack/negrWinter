extends "res://tools/wave4/play.gd"
## True atlas/field scene owner discovery, radio range and zero signal.
## Travel fixtures are only for positioning, never substitutes for the owner.
func verify(result:bool,tag:String):
	checks+=1
	if not result: miss.append(tag)

func offer(provider,w:String,op:String)->Dictionary:
	var scope:Dictionary=provider.context()
	var model:Dictionary=provider.ui_snapshot(scope)
	for id in model.get("actions",{}):
		var opt:Dictionary=provider.life.offers[id]
		if opt.actor==w and opt.op==op:
			return {"target_ref":id,"kind":opt.verb,"timeline_id":model.timeline_id,"region_id":scope.region_id,"slot":scope.slot,"request_id":"relay."+w}
	return {}
func travel_out(axis:String):
	var row:Dictionary=core.network.zones.get(axis,{})
	if row.is_empty():
		verify(false,"missing real anchor "+axis)
		return
	var pos:Vector3=row.point
	city.country.resume({"version":1,"x":pos.x,"z":pos.z,"frame":0,"gt":false,"yaw":0.})
	await step(7)
	actor.position=pos-G.SHIFT[city.country.frame]+Vector3.UP*1.15
	actor.velocity=Vector3.ZERO
	await step(3)
	print("RADIO_POS ",axis," active=",city.active," actual=",core.current_region()," frame=",city.country.frame," outside=",city.country.outside," sep=",core.eye().distance_to(pos-G.SHIFT[city.country.frame])," canonical=",pos)

func run():
	if not ("--disposable" in OS.get_cmdline_user_args()) or OS.get_environment("XDG_DATA_HOME")=="":
		quit(2)
		return
	root.disable_3d=true
	change_scene_to_file("res://native/main.tscn")
	await step(6)
	game=current_scene
	core=game.causal
	var provider=core.get_node_or_null("Neighborhood")
	if not provider:
		print("FAIL Atlas coordinator hook not installed")
		quit(1)
		return
	var z:Dictionary=core.network.zones["atlas.gate.0"]
	game.hero.position=z.point+Vector3.UP*1.1
	var at:Dictionary=offer(provider,"ilya","meet")
	verify(not at.is_empty() and at.region_id=="ATLAS","Atlas positioned at first gate")
	if not at.is_empty():
		game.hero.position+=Vector3.RIGHT*8.
		verify(provider.ui_request(at).status=="rejected","out of radio range")
		game.hero.position-=Vector3.RIGHT*8.
		var readonly:bool=core.world.has_meta("ticket_read_only")
		if not readonly: core.world.set_meta("ticket_read_only",true)
		verify(provider.ui_request(at).status=="unavailable" and provider.life.event("ilya","meet").is_empty(),"protected slot")
		if not readonly: core.world.remove_meta("ticket_read_only")
		verify(provider.ui_request(at).status=="accepted","Atlas radio call")
	for place in provider.life.Book.PEOPLE.ilya[3]: verify(core.network.zones.has(place),"Atlas itinerary "+place)
	game.command(KEY_M)
	game.command(KEY_8)
	await step(12)
	game=current_scene
	core=game.causal
	actor=game.player
	city=game.districts
	provider=core.get_node("Neighborhood")
	verify(not provider.life.event("ilya","meet").is_empty(),"same slot preserves Atlas call in field")
	for who in provider.life.Book.PEOPLE:
		if who=="ilya": continue
		for place in provider.life.Book.PEOPLE[who][3]: verify(core.network.zones.has(place),"field itinerary "+place)
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	city.signals=255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	if not game.transit.opened: game.transit.toggle()
	game.transit.choose(0)
	await step(9)
	verify(city.travel(0),"district active")
	await step(6)
	await travel_out("corridors.axis.00")
	verify(core.current_region()=="CORRIDORS","outside actual country")
	var road:Dictionary=offer(provider,"nikita","meet")
	verify(not road.is_empty() and road.region_id=="CORRIDORS","road radio within 6m")
	if not road.is_empty():
		var invalid:=road.duplicate()
		invalid.slot="test_wrong_slot"
		verify(provider.ui_request(invalid).status=="rejected","wrong save")
		verify(provider.ui_request(road).status=="accepted","road radio call")
	await travel_out("corridors.axis.01")
	var weak:Dictionary=provider.context()
	verify(not weak.online,"real dead zone")
	verify(provider.ui_snapshot(weak).get("messages",[]).is_empty(),"nothing delivered with no service")
	await travel_out("corridors.axis.00")
	var recovered:Dictionary=provider.context()
	verify(recovered.online and not provider.ui_snapshot(recovered).get("messages",[]).is_empty(),"contact returns after loss of signal")
	# Switch the real production slot owner twice. Never touch a real player slot:
	# '--disposable' and XDG_DATA_HOME above are required.
	city.travel(0)
	await step(6)
	var slots=preload("res://native/campaign/slots.gd")
	slots.switch(game,1)
	await step(16)
	game=current_scene
	core=game.causal
	provider=core.get_node("Neighborhood")
	verify(core.world.save_slot=="ticket_02" and provider.life.event("nikita","meet").is_empty(),"alternate ticket has no foreign family/contact")
	slots.switch(game,0)
	await step(16)
	game=current_scene
	core=game.causal
	provider=core.get_node("Neighborhood")
	verify(core.world.save_slot=="slot_01" and not provider.life.event("nikita","meet").is_empty(),"real switch back restores original contact")
	print("LIVING_RELAYS checks=",checks," failures=",miss," charts=ATLAS,CORRIDORS")
	quit(0 if miss.is_empty() else 1)

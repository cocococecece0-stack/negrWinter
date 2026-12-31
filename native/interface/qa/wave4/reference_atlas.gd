extends "res://tools/interface/journey.gd"
## A live in-game viewport, not a mock. Fresh disposable slot.
var out:=OS.get_environment("OUT")
func check(h,required:Array):
	var previous:={}
	var overlaps:=[]
	for key in required: assert(h.regions.has(key),key)
	for key in h.regions:
		var box:Rect2=h.regions[key]
		assert(h.safe.grow(1.).encloses(box),str(["OUTSIDE",key,box,h.safe]))
		for old in previous:
			if previous[old].intersection(box).get_area()>1.: overlaps.append([old,key])
		previous[key]=box
	assert(overlaps.is_empty(),str(overlaps))
	print("REGION_LAYOUT_PASS ",h.safe," controls ",h.regions.size())
func shot(h,label:String,required:Array=[]):
	await frames(4)
	for i in 3:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		await frames(1)
	check(h,required)
	var img:=root.get_texture().get_image()
	assert(img and img.save_jpg(out+"/"+label+".jpg",.95)==OK)
	print("UI_CUT ",label," native ",img.get_size()," canvas ",h.size)
func run():
	assert("--disposable" in OS.get_cmdline_user_args() and "--interactive" in OS.get_cmdline_user_args())
	assert(not out.is_empty() and DirAccess.dir_exists_absolute(out) and DisplayServer.get_name()!="headless")
	root.disable_3d=true
	await boot()
	await press("world")
	var a=hub.preview
	var original:Vector2=hub.map_center
	await shot(hub,"01_world",["FIT","FIND","CITY0","CITY1","CITY2","CITY3","EVENTS"])
	await tap(hub.regions.MAP_ROUTES.get_center())
	assert(a.layer==1 and hub.map_center==original)
	await shot(hub,"02_routes")
	await tap(hub.regions.MAP_TRANSIT.get_center())
	assert(a.query and a.tab==1 and a.visible_rows.size()>0)
	await shot(hub,"03_transit",["FIND","TAB","POI0"])
	await tap(hub.regions.EVENTS.get_center())
	assert(a.event_sheet and not a.query)
	await shot(hub,"04_events")
	await tap(hub.regions.FIT.get_center())
	assert(a.wide and a.layer==0 and not a.event_sheet)
	await tap(hub.regions.FIND.get_center())
	a.search.text="Северная 12"
	a.search.text_changed.emit(a.search.text)
	hub.queue_redraw()
	await frames()
	await shot(hub,"05_search",["POI0"])
	await tap(hub.regions.POI0.get_center())
	assert(a.selected[0]=="Северная 12")
	await shot(hub,"06_selected")
	await tap(hub.regions.CLOSE.get_center())
	await press("new")
	await press("confirm")
	# Slot loading in the live build awaits frame_post_draw. Our bounded
	# capture harness disables the continuous render loop on purpose.
	for i in 40:
		RenderingServer.force_draw(false)
		await frames(2)
		if current_scene and current_scene.ready_to_play and not paused and not current_scene.ui.hub.visible: break
	game=current_scene
	assert(game.ready_to_play and not paused and not game.ui.hub.visible)
	game.command(KEY_M)
	await frames(2)
	RenderingServer.force_draw(false)
	assert(game.ui.menu=="map")
	game.command(KEY_8)
	for i in 120:
		if current_scene.has_node("TouchControls"): break
		await process_frame
	game=current_scene
	assert(game.has_node("TouchControls"))
	var field=game.get_node("TouchControls").overlay
	game.mission._set_stage(3)
	game.player.position=Vector3(0,1,19)
	game.mission._process(.016)
	game.transit.toggle()
	game.transit.choose(0)
	await frames(8)
	field.open("PAUSE")
	await shot(field,"07_live",["FIT","HOME","SYSTEM","FIND","EVENTS"])
	assert(field.atlas and field.atlas.current==0)
	await tap(field.regions.FIND.get_center())
	field.atlas.search.text="Северная 12"
	field.atlas.search.text_changed.emit(field.atlas.search.text)
	field.queue_redraw()
	await frames()
	await tap(field.regions.POI0.get_center())
	assert(field.chart.pin==Vector2(0,-7))
	await shot(field,"08_live_route",["CLEAR","START"])
	print("REFERENCE_ATLAS_PASS routes, transport, events, search, selected pin and live navigation")
	quit()

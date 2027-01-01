extends "res://tools/interface/journey.gd"
## XDG_DATA_HOME must be a fresh, disposable directory. No image readback.
const B=preload("res://native/country/geo.gd")
const Glass=preload("res://native/mobile/skin.gd")
var field
var c
var reach
var d

func click(at:Vector2):
	if not field.desktop:
		await tap(at)
		return
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=at
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
	await frames()

func open_atlas():
	field.open("PAUSE")
	await frames()
	assert(paused and field.atlas and field.atlas.wide)
	assert(field.atlas.board.world_3d!=game.get_world_3d())
	for key in ["CLOSE","FIT","FIND","HOME","SYSTEM","CITY0","CITY1","CITY2","CITY3"]:
		assert(field.regions.has(key),key)
		assert(field.safe.grow(.1).encloses(field.regions[key]),key)
	print("OPEN ",reach.frame," outside=",reach.outside," local=",game.player.position," world=",reach.current()," area=",field.safe)

func close_atlas():
	await click(field.regions.CLOSE.get_center())
	assert(not paused and not field.atlas and field.active_touch==-1)
	assert(field.find_children("*","SubViewport",true,false).is_empty())

func find_place(text:String):
	if not field.atlas.query: field.choose("FIND")
	field.atlas.search.text=text
	await frames()
	assert(field.atlas.visible_rows.size()>0,text)
	var radius:float=field.map_range
	field.sync()
	await frames()
	assert(field.atlas.search.text==text and field.map_range==radius)
	await click(field.regions.POI0.get_center())
	assert(not field.atlas.query and not field.atlas.search.has_focus())
	print("FIND ",text," ",field.atlas.chosen_city," ",field.atlas.selected," ",field.atlas.notice)

func gestures():
	var a=field.atlas
	var mid:Vector2=field.map_start
	if field.desktop:
		var cursor:=mid+Vector2(53,24)
		var old:Vector2=a.unproject(field,cursor)
		var radius:float=field.map_range
		var wheel:=InputEventMouseButton.new()
		wheel.position=cursor
		wheel.button_index=MOUSE_BUTTON_WHEEL_UP
		wheel.pressed=true
		root.push_input(wheel,true)
		await frames()
		assert(a.unproject(field,cursor).distance_to(old)<.3 and is_equal_approx(field.map_range,radius*.8))
		var key:=InputEventKey.new()
		key.keycode=KEY_N
		key.pressed=true
		root.push_input(key,true)
		assert(is_zero_approx(a.board.yaw))
		field.choose("FIT")
		print("DESKTOP anchored wheel / keyboard north PASS")
		return
	var u:=mid+Vector2(-90,10)
	var v:=mid+Vector2(90,10)
	var delta:=Vector2(45,17)
	var before:Vector2=a.unproject(field,(u+v)*.5)
	touch(3,u,true)
	touch(9,v,true)
	drag(9,v+delta,delta)
	var after:Vector2=a.unproject(field,(u+v+delta)*.5)
	assert(before.distance_to(after)<.3,str([before,after]))
	touch(9,v+delta,false)
	drag(3,u+delta,delta)
	touch(3,u+delta,false)
	assert(a.fingers.is_empty() and not a.world_pick.is_finite())
	touch(4,mid,true)
	var cancelled:=InputEventScreenTouch.new()
	cancelled.position=mid
	cancelled.index=4
	cancelled.canceled=true
	root.push_input(cancelled,true)
	assert(a.fingers.is_empty() and not c.pin.is_finite())
	touch(5,mid,true)
	field.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	touch(5,mid,false)
	assert(a.fingers.is_empty() and not c.pin.is_finite() and not a.world_pick.is_finite())
	field.choose("NORTH")
	assert(is_zero_approx(a.board.yaw))
	field.choose("FIT")
	await frames()
	print("GESTURE anchor error m ",before.distance_to(after)," cancel / focus / release PASS")

func stretch():
	var a=field.atlas
	var world:Vector2=B.xz(reach.current())
	field.choose("HOME")
	await frames()
	assert(a.position(field).distance_to(world)<.25)
	var at:Vector2=field.map_start
	a.zoom_at(field,at,2.2)
	await frames()
	assert(a.wide and a.position(field).distance_to(world)<.25)
	a.zoom_at(field,at,1./2.2)
	await frames()
	assert(not a.wide and a.city==reach.frame and a.position(field).distance_to(world)<.25)
	field.choose("FIT")
	await frames()

# Controller sliders now commit through the settings sheet.
func field_actions():
	await tap(pad.ACTIONS.PAUSE*field.size)
	assert(paused and field.atlas.wide)
	await click(field.regions.SYSTEM.get_center())
	assert(paused and not field.atlas and field.sheet=="PAUSE")
	await click(field.regions.OPTIONS.get_center())
	var settings=field.hub.surface
	assert(field.hub.visible and paused and settings)
	await click(settings.items.controls.get_global_rect().get_center())
	var old:Dictionary=settings.saved.duplicate(true)
	await click(settings.items.left.get_global_rect().get_center())
	for key in ["button_scale","camera_sense","opacity"]:
		var bar:HSlider=settings.rails[key]
		var start:=bar.get_global_rect().get_center()
		var delta:=Vector2(bar.size.x*.24,0.)
		touch(9,start,true)
		drag(9,start+delta,delta)
		touch(9,start+delta,false)
		await frames()
		assert(settings.draft[key]!=old[key],key)
	assert(settings.draft.left!=old.left)
	var changed:Dictionary=settings.draft.duplicate(true)
	await click(settings.items.apply.get_global_rect().get_center())
	for key in ["left","button_scale","camera_sense","opacity"]:
		assert(O.values[key]==changed[key] and old[key]!=changed[key])
	await click(settings.items.resume.get_global_rect().get_center())
	assert(not paused and not field.atlas and not field.hub.visible and pad.touches.is_empty())
	print("PAUSE_PASS touch / map / controls / apply / resume")

func off_course():
	# Intentionally move away from the selected approach on the open road.
	var was:int=c.overland.deviations
	var graph:int=c.overland.graph_builds
	var initial:=B.xz(reach.current())
	await close_atlas()
	var local:Vector3=game.player.global_basis.inverse()*Vector3.BACK
	game.player.touch_move=B.xz(local)
	game.player.touch_sprint=true
	for i in 100: await physics_frame
	pad.reset_touches()
	await frames(10)
	var dist:=initial.distance_to(B.xz(reach.current()))
	assert(dist>6. and c.overland.deviations>was,str([dist,c.overland.deviations]))
	assert(c.overland.graph_builds==graph and c.route and c.route[0].distance_to(c.eye)<3.)
	print("REROUTE_PASS away=",dist," m new paths=",c.overland.deviations-was," graph reused")
	await open_atlas()

func canal_walk():
	game.player.position=Vector3(12015,1,17)
	game.player.velocity=Vector3.ZERO
	await frames(8)
	await open_atlas()
	field.choose("HOME")
	if not field.atlas.board.flat: field.choose("TOP")
	await frames()
	var board=field.atlas.board
	var water:=Vector2(12015,0)
	var far:=Vector2(12015,-17)
	await click(board.screen(water))
	print("WATER ",c.pin," ",c.gps.why)
	assert(c.pin.distance_to(water)<.2 and c.route.is_empty())
	await click(board.screen(far))
	print("FOOT ",c.pin," ",c.route)
	assert(c.pin.distance_to(far)<.2 and c.route.size()>=4)
	for i in range(1,c.route.size()):
		for sample in 101:
			var q:Vector2=c.route[i-1].lerp(c.route[i],sample*.01)
			if absf(q.y)<10.: assert(absf(q.x-12000.)<3.76)
			for wall in c.blocks: assert(not wall.grow(.38).has_point(q))
	field.choose("CLEAR")
	await close_atlas()
	print("FOOT_PASS opposite bank, bridge clearance and solids")

func lift_route():
	var n=d.night_city
	n.visit(1)
	await frames()
	var t=n.tower
	game.player.global_position=t.to_global(t.LAND+Vector3.UP)
	game.player.velocity=Vector3.ZERO
	assert(n.use(game.player) and t.riding)
	await frames(10)
	field.sync()
	assert(c.aboard and c.route.is_empty())
	await frames(ceili(t.TRIP*60.)+4)
	field.sync()
	print("UPPER ",game.player.global_position," ",c.gps.advice," ",c.route," ",c.gps.why)
	assert(not c.aboard and absf(c.altitude-32.)<1. and c.gps.advice=="Западная арка")
	assert(not c.route.is_empty() and c.pin==Vector2(16150,30.5))
	game.player.global_position=t.to_global(t.WEST+Vector3.UP)
	assert(n.use(game.player))
	await frames(8)
	field.sync()
	field.open("PAUSE")
	field.choose("HOME")
	await frames()
	print("CROWN ",game.player.global_position," y=",field.atlas.board.level," ",c.route," ",c.gps.why)
	assert(field.atlas.board.level==64 and not c.route.is_empty())
	await close_atlas()

func axis(which:JoyAxis,value:float):
	var ev:=InputEventJoypadMotion.new()
	ev.axis=which
	ev.axis_value=value
	root.push_input(ev,true)

func button(which:JoyButton):
	for down in [true,false]:
		var ev:=InputEventJoypadButton.new()
		ev.button_index=which
		ev.pressed=down
		root.push_input(ev,true)
	await frames()

func pad_checks():
	var a=field.atlas
	await button(JOY_BUTTON_X)
	assert(not a.wide and a.city==0)
	var before:Vector2=a.position(field)
	axis(JOY_AXIS_LEFT_X,.13)
	await frames()
	assert(a.position(field).is_equal_approx(before))
	axis(JOY_AXIS_LEFT_X,.72)
	axis(JOY_AXIS_RIGHT_X,.5)
	await frames(8)
	assert(a.position(field).distance_to(before)>2. and absf(a.board.yaw)>.01)
	field.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(a.pan==Vector2.ZERO and a.orbit_axis==Vector2.ZERO)
	var at:Vector2=a.position(field)
	var yaw:float=a.board.yaw
	await frames()
	assert(a.position(field)==at)
	await button(JOY_BUTTON_DPAD_DOWN)
	assert(field.regions.has(a.highlight))
	await button(JOY_BUTTON_B)
	assert(not paused and not field.atlas)
	await open_atlas()
	assert(field.regions.has("LAST"))
	await click(field.regions.LAST.get_center())
	assert(not field.atlas.wide and field.atlas.position(field).distance_to(at)<.1)
	assert(is_equal_approx(field.atlas.board.yaw,yaw) and not c.pin.is_finite())
	await button(JOY_BUTTON_RIGHT_STICK)
	assert(is_zero_approx(field.atlas.board.yaw))
	await button(JOY_BUTTON_Y)
	assert(field.atlas.wide)
	print("PAD_PASS dead zone, pan, rotate, focus loss, close, last view, north, world")

func addresses():
	const Address=preload("res://native/interface/address.gd")
	assert(Address.coordinates("Ноктис 16150 30,5 64")==[3,["16150.0 / 30.5",Vector2(16150,30.5),"pin",64]])
	assert(Address.coordinates("3500 7582")[0]==5)
	for text in ["Ноктис 16150 30 48","Ноктис 16150 90 64","Аурелия 12000 0","7050 9350","nan 0","1e99 45","Морозов 0 0 32"]:
		assert(Address.coordinates(text).is_empty(),text)
	print("ADDRESS_PASS world/local and invalid levels")

func run():
	addresses()
	assert("--disposable" in OS.get_cmdline_user_args() and not OS.get_environment("XDG_DATA_HOME").is_empty())
	print("ATLAS ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",DisplayServer.get_name()," ",root.size," ",OS.get_cmdline_user_args()[-1])
	root.disable_3d=true
	for inset in [Rect2i(132,0,2214,1062),Rect2i(90,0,2214,1062)]:
		var r:=Glass.safe(Vector2(1218,562),Vector2i(2436,1125),inset)
		assert(r.position.x>inset.position.x*.5 and r.end.x<inset.end.x*.5 and r.end.y<531.)
	await boot()
	await press("new")
	await press("confirm")
	await frames(6)
	game=current_scene
	pad=game.ui.touch
	if pad:
		pad.press(KEY_M)
		pad.press(KEY_8)
	else:
		game.command(KEY_M)
		game.command(KEY_8)
	await frames(10)
	game=current_scene
	pad=game.get_node("TouchControls")
	field=pad.overlay
	c=field.chart
	d=game.districts
	reach=d.country
	game.mission._set_stage(3)
	game.player.position=Vector3(0,1,19)
	game.mission._process(.016)
	game.transit.toggle()
	game.transit.choose(0)
	await frames(8)
	if "--walk" in OS.get_cmdline_user_args() and not field.desktop: await field_actions()
	await open_atlas()
	await gestures()
	await pad_checks()
	await find_place("сЕвЕрНаЯ 12")
	assert(c.pin==Vector2(0,-7))
	field.choose("STAR")
	assert(field.atlas.saved("fav",0).has(field.atlas.selected))
	var album:=ConfigFile.new()
	assert(album.load("user://atlas_"+S.slot((S.active+1)%S.MAX_SLOTS)+".cfg")==ERR_FILE_NOT_FOUND)
	field.choose("CLEAR")
	await stretch()
	await find_place("Синьхай верфь")
	assert(field.atlas.notice=="Въезд закрыт" and not c.overland.destination.is_finite())
	await close_atlas()
	d.signals=255
	game.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	assert(d.travel(8,Vector3(8000,1,12)))
	await frames(7)
	await open_atlas()
	await stretch()
	await close_atlas()
	assert(d.travel(9,Vector3(12000,1,32)))
	await frames(8)
	await open_atlas()
	await stretch()
	await find_place("Синьхай 12014 0")
	assert(c.pin==Vector2(12014,0) and c.route.is_empty())
	field.choose("METHOD")
	field.choose("METHOD")
	field.choose("METHOD")
	assert(c.overland.destination==Vector2(3514,7550) and c.route.is_empty() and "Канал" in c.gps.why,c.gps.why)
	field.choose("METHOD")
	field.choose("CLEAR")
	assert(not c.overland.destination.is_finite() and not c.pin.is_finite())
	var target:=Vector2(12000,-48)
	c.gps.select(target,0,4)
	c.place_pin(game,target)
	field.sync()
	print("GT ",c.route," ",c.gps.why)
	assert(c.route.size()>1 and c.route[-1].distance_to(target)<1.)
	var gap:=Rect2(11994,-6,12,12)
	assert(field.hub.publish([],[],[gap]))
	assert(c.route.size()>2)
	for pair in range(1,c.route.size()):
		assert(not Rect2(c.route[pair-1],Vector2.ZERO).expand(c.route[pair]).grow(.4).intersects(gap))
	print("DIVERSION ",c.route)
	assert(field.hub.publish([],[],[Rect2(11700,-7,610,14)]))
	# With all canal bridges blocked a surveyed road still runs around
	# the canal via the eastern pass and the dam. Close that exit as well.
	assert(c.route.size()>100 and c.gps.metres>1000)
	print("OUTER ",c.route.size()," points ",c.gps.metres," m")
	var dam:=B.tracks[4]
	var barrier:=Rect2(B.xz(dam[dam.size()/2])-Vector2.ONE*12.,Vector2.ONE*24.)
	assert(field.hub.publish([],[],[Rect2(11700,-7,610,14),barrier]))
	assert(c.route.is_empty() and c.pin==target)
	print("DAM_PASS ",barrier," ",c.gps.why)
	assert(field.hub.publish([],[],[Rect2(11700,-7,610,14),Rect2(11700,-343,610,10)]))
	assert(c.route.is_empty() and c.gps.why=="Нет проезда")
	assert(field.hub.publish([],[],[]))
	assert(c.route.size()>1)
	if "--walk" in OS.get_cmdline_user_args(): await off_course()
	field.choose("CLEAR")
	await close_atlas()
	if "--walk" in OS.get_cmdline_user_args(): await canal_walk()
	assert(d.travel(10))
	await frames(7)
	await open_atlas()
	await stretch()
	await find_place("Подъёмник")
	assert(field.atlas.notice=="Подъёмник закрыт")
	assert(field.atlas.selected[2]=="lift" and not c.pin.is_finite() and not c.overland.destination.is_finite())
	await find_place("Венец")
	assert(field.atlas.deck==64 and not field.atlas.board.roof_open and field.atlas.notice=="Венец закрыт")
	await close_atlas()
	assert(d.travel(0))
	game.world.progress.merge({"noctis_seals":4,"noctis_streets":7,"noctis_belfry":7},true)
	assert(d.travel(10))
	d.night_city.visit(1)
	await frames(8)
	await open_atlas()
	await find_place("Венец")
	assert(field.atlas.board.roof_open and field.atlas.locks.is_empty())
	print("LIFT ",c.gps.advice," ",c.route.size()," ",c.gps.why," ",game.player.position)
	assert(c.gps.advice=="Подъёмник" and not c.route.is_empty())
	await close_atlas()
	assert(game.world.save_world())
	assert(S.expedition(self)==OK)
	await frames(12)
	game=current_scene
	pad=game.get_node("TouchControls")
	field=pad.overlay
	d=game.districts
	c=field.chart
	reach=d.country
	field.sync()
	assert(c.gps.floor_y==64 and c.pin==Vector2(16150,30.5))
	print("SLOT ",game.save_slot," floor ",c.gps.floor_y," pin ",c.pin)
	if "--lift" in OS.get_cmdline_user_args(): await lift_route()
	assert(d.travel(0))
	var path:=B.tracks[0]
	var start:=path.size()/2
	game.player.position=path[start]+Vector3.UP*1.02
	game.player.velocity=Vector3.ZERO
	await frames(7)
	assert(reach.outside)
	O.values.calm=1
	await open_atlas()
	assert(field.atlas.board.flat)
	field.choose("IN")
	assert(not field.atlas.zoom_tween)
	var dest:=B.xz(path[start+12])
	c.overland.select(game,dest,"Солёный мост")
	field.sync()
	print("BRIDGE ",reach.current()," → ",dest," ",c.route.size()," ",c.gps.cue," ",c.gps.why)
	assert(c.route.size()>1 and c.overland.world[-1].distance_to(dest)<1.)
	assert(c.route[0].distance_to(c.eye)<3.)
	var road=c.overland
	var searches:int=road.path_builds
	for i in 10: field.sync()
	assert(searches==road.path_builds)
	await find_place("М-1 Солёный мост")
	assert(c.overland.destination.distance_to(B.xz(path[start]))<1.)
	var sea:=Vector2.INF
	for x in range(-4300,4800,100):
		var sample:=Vector2(x,8800)
		if B.surface(sample)<B.SEA-1.:
			sea=sample
			break
	assert(sea.is_finite())
	c.overland.select(game,sea,"Залив")
	field.sync()
	assert(c.route.is_empty() and c.overland.world.is_empty() and c.gps.why.contains("Вода"))
	field.choose("CLEAR")
	await frames()
	await close_atlas()
	print("CHECKS_PASS four cities / bridge / no passage / slot / calm")
	game.queue_free()
	await frames(5)
	quit()

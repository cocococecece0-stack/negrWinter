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

func run():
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
	await open_atlas()
	await gestures()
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
	assert(field.hub.publish([],[],[Rect2(11700,-7,610,14),Rect2(11700,-343,610,10)]))
	assert(c.route.is_empty() and c.gps.why=="Нет проезда")
	assert(field.hub.publish([],[],[]))
	assert(c.route.size()>1)
	field.choose("CLEAR")
	await close_atlas()
	assert(d.travel(10))
	await frames(7)
	await open_atlas()
	await stretch()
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

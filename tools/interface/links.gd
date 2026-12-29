extends "res://tools/playability/cases.gd"
const S=preload("res://native/interface/session.gd")
func run():
	assert(OS.get_cmdline_user_args().has("--disposable") and not OS.get_environment("XDG_DATA_HOME").is_empty())
	root.disable_3d=true
	assert(S.select(2))
	assert(S.expedition(self)==OK)
	await frames(8)
	demo=current_scene
	p=demo.player
	city=demo.districts
	hud=demo.get_node("TouchControls").overlay
	var bus=get_first_node_in_group("world_interface")
	assert(bus==hud.hub)
	demo.mission._set_stage(3)
	p.position=Vector3(0,1,19)
	demo.mission._process(.016)
	demo.transit.toggle()
	demo.transit.choose(0)
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	await warp(Vector3(0,1,23))
	var c=hud.chart
	var goal:=Vector2(0,660)
	c.place_pin(demo,goal)
	hud.sync()
	assert(c.route.size()>2 and c.gps.metres>620)
	var barrier:=Rect2(-5,365,10,10)
	var old:float=c.gps.metres
	assert(bus.publish([{"id":"route","title":"QA"}],[["QA",Vector2(0,660),"place",0,0]],[barrier]))
	assert(c.gps.metres>old and not c.route.is_empty())
	for i in range(1,c.route.size()): assert(not Rect2(c.route[i-1],Vector2.ZERO).expand(c.route[i]).grow(.3).intersects(barrier))
	assert(bus.publish([],[],[]))
	assert(is_equal_approx(old,c.gps.metres))
	assert(city.travel(9))
	await warp(Vector3(12000,1,32))
	var destination:=Vector2(12000,300)
	c.gps.select(destination,0,1)
	c.place_pin(demo,destination)
	hud.sync()
	assert(c.gps.itinerary.size()==3 and c.gps.itinerary[1][0]=="express" and c.gps.metres>268)
	await warp(Vector3(12026,1,17))
	destination=Vector2(12026,-17)
	c.gps.select(destination,0,2)
	c.place_pin(demo,destination)
	hud.sync()
	assert(c.gps.itinerary.size()==3 and c.gps.itinerary[1][0]=="ferry" and c.gps.metres>=32)
	assert(demo.world.save_world() and S.inspect(2).region==9)
	assert(S.expedition(self)==OK)
	await frames(12)
	assert(current_scene.save_slot=="slot_03" and current_scene.districts.xinhai)
	print("LINKS_PASS live closure, diversion, reopening, two multimodal routes, slot 03 city resume")
	quit()

extends "res://tools/living_v4/scene.gd"
## Five playable profiles, six scopes. Distances are world metres. The inherited
## title/expedition fixture unlocks campaign links and supplies the real USE route.
const R=preload("res://native/core/regions_v4/registry.gd")
const G=R.Geo
const C=preload("res://native/core/causal_v4/contract.gd")
const Session=preload("res://native/interface/session.gd")
const Ports=preload("res://native/interface/phone/ports.gd")
var core
var seen:={}
var route_count:=0
var person:=""
var names:=[]
var emitted:=0

func attach():
	demo=current_scene
	p=demo.player
	city=demo.districts
	core=demo.causal
	stream=p.interior_world
	touch=demo.get_node("TouchControls")
	manager=core.get_node("Neighborhood")
	assert(get_nodes_in_group("causal_v4")==[core] and get_nodes_in_group("wave4_ui")==[manager])
	assert(Ports.find_owner(demo,"causal_v4","abi",C.ABI)==core and core.world==demo.world)
	assert(manager.life.pop.records.size()==334)
	if names.is_empty(): names=manager.life.pop.order.duplicate()
	assert(names==manager.life.pop.order)

func verify_scope(label:String):
	var where:=R.location(p.position,city.district,city.country.outside)
	assert(where.inside and where.point.is_equal_approx(city.country.current()))
	assert(where.region_id==label and core.region==label and core.current_region()==label)
	assert(demo.get_node("MotionV2").region_id()==label and manager.context().region_id==label)
	assert(core.time_director.source==demo.world.causal and demo.get_node("Climate").clock.timeline==core.db)
	var ports:=Ports.new()
	ports.refresh(touch.overlay.hub)
	assert(ports.current_scope() and ports.scope.slot==demo.world.save_slot and ports.scope.region_id==label)
	assert(manager.life.event("alina","meet").event_id==person)
	assert(core.get_projection("balance","shop.01").value==73 and core.get_projection("item","house.01").value==1)
	assert(core.get_projection("regional",label).world_sec==core.db.tick/60)
	assert(city.tiles.size()==25 and p.position.is_finite() and not paused)
	assert(not core.network.regions[label].is_empty())
	if not seen.has(label):
		var result:Dictionary=core.submit_command(C.command("choice","visit."+label,label,"arrive."+label))
		assert(result.ok and not result.duplicate)
		seen[label]=result.event_id
	for id in seen: assert(core.db.by_id[seen[id]].region_id==id)
	print("SCOPE ",label," district=",city.district," key=",seen[label]," world=",where.point," tick=",core.db.tick)

func gps():
	assert(G.WORLD==Rect2(-4950,-2650,12000,12000))
	assert(G.CITY.size()==4 and G.tracks.size()==13)
	var nav=touch.overlay.chart.overland
	nav.build(city)
	var graph:AStar2D=nav.graph
	var start:=graph.get_closest_point(Vector2(-2000,6000))
	for i in G.tracks.size():
		var path:PackedVector3Array=G.tracks[i]
		assert(path.size()>1 and core.network.zones.has(R.axis(i)))
		for point in path:
			assert(point.is_finite() and G.WORLD.has_point(G.xz(point)))
		if i>=11:continue # Rail itineraries are not a car route.
		var goal:=graph.get_closest_point(G.xz(path[-1]))
		var line:=graph.get_point_path(start,goal)
		assert(line.size()>1 and line[-1].distance_to(G.xz(path[-1]))<1.)
		for j in range(1,line.size()): assert(line[j].distance_to(line[j-1])<101.)
		route_count+=1
	for row in core.network.zones.values():
		var shift:Vector3=G.SHIFT[row.chart] if row.chart>=0 else Vector3.ZERO
		assert(row.length>0 and G.WORLD.has_point(G.xz(row.point+shift)))
		assert(core.network.at(row,0.).is_equal_approx(row.path[0]))
		assert(core.network.at(row,row.length).distance_to(row.path[-1])<.01)

func restart():
	var before:Vector3=city.country.current()
	var stamp:int=core.db.tick
	var old:WeakRef=weakref(core)
	demo.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(not demo.world.save_failed)
	demo.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	keyboard_close()
	assert(Session.expedition(self)==OK)
	await scene_changed
	await ticks(14)
	assert(not old.get_ref())
	attach()
	assert(city.country.current().distance_to(before)<.65 and core.db.tick>=stamp)
	assert(city.country.driving() and city.country.tour.car.cockpit)
	assert(root.get_camera_3d()==city.country.tour.camera)
	verify_scope("CORRIDORS")

func keyboard_close():
	var e:=InputEventKey.new()
	e.keycode=KEY_ESCAPE
	e.pressed=true
	root.push_input(e,true)

func _run():
	var args:=OS.get_cmdline_user_args()
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or "--disposable" not in args:
		quit(2)
		return
	Engine.physics_ticks_per_second=30 if "--hz30" in args else 60
	await launch()
	demo.world.transient=false
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(18)
	attach()
	demo.world.progress.relays=255
	await meet("alina",Vector3.FORWARD*1.55)
	assert(issues.is_empty())
	person=manager.life.event("alina","meet").event_id
	var earning:=C.command("balance","shop.01","MOROZOV","sale.01",73)
	core.committed.connect(func(_event): emitted+=1)
	demo.world.begin_batch()
	assert(not core.submit_command(earning).ok and emitted==0)
	demo.world.end_batch()
	assert(core.submit_command(earning).ok and core.submit_command(earning).duplicate and emitted==1)
	assert(core.submit_command(C.command("item","house.01","MOROZOV","grant.01")).ok)
	assert(core.db.pin("house.01"))
	gps()
	for idx in [0,1,2,3,4,5,6,7,8,9,10,0]:
		assert(city.travel(idx))
		await ticks(12)
		verify_scope(R.IDS[G.chart(idx)])
	var road:Vector3=G.tracks[0][26]
	p.position=road+Vector3.UP*.95
	p.rotation.y=PI
	p.velocity=Vector3.ZERO
	await ticks(16)
	verify_scope("CORRIDORS")
	# Deliberate fault injection high above sea level. A sea-only tripwire
	# leaves the player falling under the terrain before the next correction.
	var surface:float=G.floor_at(G.xz(road))
	var good:Vector3=city.country.current()
	assert(good.y>G.SEA+10. and city.country.last_ground.is_finite())
	p.position.y=surface-G.SHIFT[city.country.frame].y-6.
	await ticks(2)
	print("FALL_CHECK terrain=",surface," after=",city.country.current().y)
	assert(city.country.current().distance_to(good)<.6)
	assert(city.country.call_car() and p.interact_aimed())
	p.toggle_view()
	await ticks(3)
	await restart()
	assert(city.country.tour.leave())
	assert(city.travel(0))
	await ticks(15)
	verify_scope("MOROZOV")
	assert(core.submit_command(earning).duplicate)
	core.checkpoint()
	var before:int=core.db.tick
	assert(core.submit_command(C.command("balance","shop.01","MOROZOV","refund",-39)).ok)
	await ticks(8)
	demo.world.restore_checkpoint()
	assert(core.db.tick==before and core.db.generation==2 and core.db.anchors.size()==1)
	assert(demo.world.load_world() and core.db.generation==2)
	await ticks(5)
	verify_scope("MOROZOV")
	assert(seen.size()==5 and route_count==11 and not demo.world.save_failed)
	unload_current_scene()
	for i in 8: await process_frame
	assert(get_node_count()==1)
	print("W5_REGIONS_PASS hz=",Engine.physics_ticks_per_second," districts=11 axes=13 roads=",route_count," npc=",names.size()," regions=",seen.size())
	quit()

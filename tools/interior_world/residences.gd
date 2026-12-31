extends "res://tools/interior_world/routes.gd"
## Route positions skip cross-city distances, never the doorway or room actions.
const A=preload("res://native/interior_world/homes/addresses.gd")
const Suite=preload("res://native/interior_world/homes/suite.gd")
var resident
var counts:=[]
var visited_homes:=0
var slow:=false
var measure:bool="--measure" in OS.get_cmdline_user_args()

func sample(tag:String):
	if not measure: return
	if DisplayServer.get_name()=="headless":
		check(false,"--measure needs a renderer")
		return
	for j in 3:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	var stat:=[]
	if OS.get_name()=="Linux": OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],stat)
	var calls:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	check(calls>0,"render "+tag)
	print("METER ",tag," ",p.camera.global_position," ",-p.camera.global_basis.z," ",p.camera.fov,
		" draws=",calls," visible=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		" shadow=",root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		" video=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)," rss_KiB=",str(stat[0]).strip_edges() if stat else "NA")


func _run():
	if not OS.is_debug_build() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	slow="--30hz" in OS.get_cmdline_user_args()
	Engine.physics_ticks_per_second=30 if slow else 60
	seed(16407)
	if measure: print("DEVICE ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size)
	demo=Demo.instantiate()
	demo.save_slot="qa_housing"
	demo.sandbox_run=true
	root.add_child(demo)
	p=demo.player
	city=demo.districts
	stream=p.interior_world
	touch=demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	resident=demo.causal.get_node("Neighborhood")
	await ticks(3)
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(8)
	var only:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only=arg.get_slice("=",1)
	for i in (1 if "--once" in OS.get_cmdline_user_args() else 2):
		for id in A.BOOK.ROOMS:
			if only and id!=only: continue
			var n:int=[0,8,9,10][A.city(id)]
			if city.district!=n: check(city.travel(n),"transfer")
			if n==10: city.night_city.visit(2 if id=="attic" else 0)
			await visit(id)
		counts.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT),Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),OS.get_static_memory_usage()])
	print("RESIDENCES Hz=",Engine.physics_ticks_per_second," visits=",visited_homes," checks=",checks," samples=",counts," issues=",issues)
	demo.free()
	quit(int(not issues.is_empty() or visited_homes==0))

func reverse():
	if "--keys" in OS.get_cmdline_user_args(): keyboard(KEY_R)
	else: tap("REWIND")

func interact():
	if "--keys" in OS.get_cmdline_user_args(): keyboard(KEY_E)
	else: tap("USE")
	await ticks(3)

func visit(id:String):
	var lobby:String=A.DOORS.find_key(id)
	await spawn(A.LANDINGS[id]-Vector3.UP*.93)
	await ticks(19)
	check(stream.zone==lobby and stream.inside,"lobby "+id)
	if stream.zone!=lobby: return
	if id!="panel": check(not resident.context().home,"public room")
	var origin:Transform3D=stream.active.global_transform
	var threshold:Vector3=A.entrance(id)
	await go(origin*(threshold+Vector3(0,0,1.94)))
	aim_at(origin*(threshold+Vector3(0,1.37,.12)))
	await ticks(2)
	sample("landing_"+id)
	check(stream._at_stairs(),"handle "+id)
	await interact()
	await ticks(32)
	check(stream.zone=="home/"+id,"entry "+id)
	if stream.zone!="home/"+id: return
	var r=stream.active
	check(p.is_on_floor() and resident.context().zone==id,"ground and home")
	check(is_instance_valid(resident.kitchen) and resident.kitchen.get_parent()==r,"household")
	check(r.windows.size()>0 and r.stock.extra!=null,"windows and seat")
	sample(id)
	print("ENTER ",id," ",p.global_position," doorway ",origin*threshold," pieces ",r.stock.count)
	if id=="attic":
		var wall=resident.kitchen.attic_corner
		check(is_instance_valid(wall) and wall.cards.size()==6,"attic board")
		check(wall.actual_ids.size()==demo.causal.db.anchors.size(),"actual anchors")
	await go(r.to_global(Vector3(3.57,0,5.25)))
	aim_at(r.to_global(r.LAMP))
	await interact()
	check(not r.lounge.visible,"light off "+id)
	reverse()
	await ticks(4)
	check(r.lounge.visible,"rewind "+id)
	if id=="depot":
		var vehicle=r.get_node("OvernightService")
		check(absf((vehicle.transform*vehicle.mesh.get_aabb()).position.y-.011)<.003,"tyre bearing")
		await go(r.to_global(Vector3(3.78,0,4.39)))
		await go(r.to_global(Vector3(3.84,0,.88)))
		aim_at(r.to_global(r.point(6)))
		await interact()
		check(not r.bay_light.visible,"inspection light")
		reverse()
		await ticks(4)
		check(r.bay_light.visible,"garage circuit restored")
		await go(r.to_global(Vector3(3.81,0,4.76)))
	if r.door:
		await go(r.to_global(Vector3(3.81,0,4.15)))
		await go(r.to_global(Vector3(3.62,0,1.64)))
		aim_at(r.to_global(r.point(4)))
		await interact()
		check(r.bath.visible,"independent bathroom circuit")
		reverse()
		await ticks(5)
		check(not r.bath.visible,"bathroom circuit rewind")
		aim_at(r.to_global(r.point(2)))
		await interact()
		await ticks(47)
		check(r.slide==1.,"door opened "+id)
		if r.slide==1.:
			if id=="studio":
				await go(r.to_global(Vector3(4.424,0,1.608)))
				aim_at(r.to_global(r.point(2)))
				await interact()
				await ticks(48)
				check(not r.on(2) and r.slide>0.,"hold while occupied")
				check(p.is_on_floor() and absf(r.to_local(p.global_position).x-4.424)<.22,"no push")
				aim_at(r.to_global(r.point(2)))
				await ticks(2)
				reverse()
				await ticks(48)
				check(r.slide==1.,"cancel closure")
			await go(r.to_global(Vector3(5.72,0,1.608)))
			aim_at(r.to_global(r.point(3)))
			if id=="bay": sample("basin")
			await interact()
			await ticks(16)
			check(r.fog>0. and r.running.visible,"tap "+id)
			reverse()
			await ticks(3)
			check(not r.on(3) and not r.running.visible,"tap rewind")
			await go(r.to_global(Vector3(3.59,0,1.616)))
			aim_at(r.to_global(r.point(2)))
			await interact()
			await ticks(47)
			check(r.slide==0.,"close slider")
		await go(r.to_global(Vector3(3.80,0,4.66)))
	if id in ["attic","studio"]:
		keyboard(KEY_X)
		await ticks(21)
		check(p.shoulder.enabled and r.contains(p.shoulder.view.global_position),"shoulder remains in room")
		keyboard(KEY_X)
		await ticks(5)
		check(p.camera.current,"eye restored")
	await go(r.to_global(Vector3(2.58,0,6.01)))
	aim_at(r.to_global(r.EXIT))
	var ref:WeakRef=weakref(r)
	await interact()
	await ticks(12)
	check(not ref.get_ref() and stream.zone==lobby and p.is_on_floor(),"safe exit "+id)
	check(not demo.world.progress.has(A.SLOT),"released visit")
	for key in demo.world.objects:
		check(not key.begins_with("interior_v1/home/"),"binding "+key)
	visited_homes+=1

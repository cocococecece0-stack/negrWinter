extends "res://tools/living_v4/scene.gd"
## Actual title -> expedition -> Noctis. Disposable state only. Both revisions
## can use this external script for the identical camera and weather protocol.
const C=preload("res://native/core/causal_v4/contract.gd")
var baseline:=false
var render:=false
var director
var slot=""

func eventually(test:Callable,ms:=45000)->bool:
	var until:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<until:
		if test.call(): return true
		OS.delay_msec(1)
		await process_frame
	return false

func launch_actual()->bool:
	# Normal scenic title is intentionally forced for script-based tests.
	# Its graphic startup waits for frame_post_draw, so unlike movement
	# capture this portion must allow the regular render loop.
	root.disable_3d=true
	if change_scene_to_file("res://native/core/boot/BootShell.tscn")!=OK: return false
	if not await eventually(func():return current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU):return false
	var shell=current_scene
	var front=shell.front
	if not front or front.active_record.state!="empty": return false
	front.choose("new")
	front.choose("confirm")
	if not await eventually(func():return current_scene and current_scene.scene_file_path=="res://native/main.tscn" and current_scene.get("ready_to_play")==true and current_scene.ui.menu==""):return false
	var game=current_scene
	game.music.stop()
	print("NOCTIS_TITLE_ENTRY ",game.name)
	game.command(KEY_M)
	if game.ui.menu!="map":return false
	game.command(KEY_8)
	if not await eventually(func():return current_scene and current_scene.has_node("Mission") and is_instance_valid(current_scene.player) and is_instance_valid(current_scene.districts)):return false
	demo=current_scene
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	p=demo.player
	city=demo.districts
	stream=p.interior_world
	touch=demo.get_node("TouchControls")
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	print("NOCTIS_FIELD_ENTRY ",demo.name)
	return true

func frame(label:String,at:Vector3,yaw:float):
	p.set_physics_process(false)
	p.rotation=Vector3(0,yaw,0)
	p.camera.rotation=Vector3(deg_to_rad(6.),0,0)
	p.camera.fov=50.
	p.global_position=at-p.camera.position
	city.stream(p.position)
	director.present(19.1,"rain",true)
	for i in 10: await process_frame
	if render:
		var t:=Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		var us:=Time.get_ticks_usec()-t
		var v:=Viewport.RENDER_INFO_TYPE_VISIBLE
		var count:=root.get_render_info(v,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var prim:=root.get_render_info(v,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var shadow:=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		var out:=[]
		var rss:=0
		if OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],out)==0: rss=int(out[0])*1024
		print("NOCTIS_FRAME ",JSON.stringify({"tag":label,"eye":str(p.camera.global_position),"forward":str(-p.camera.global_basis.z),"fov":p.camera.fov,"pitch":rad_to_deg(p.camera.rotation.x),"weather":director.light.chosen,"hour":19.1,"draws":count,"primitives":prim,"shadow_primitives":shadow,"sync_draw_us":us,"rss_bytes":rss,"renderer":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),"size":str(root.size)}))
		assert(root.get_texture().get_image().save_png(images+"/"+label+".png")==OK)
	p.set_physics_process(true)

func aisle(x:float,origin:float):
	await spawn(Vector3(origin+x,0,75.))
	await go(Vector3(origin+x,0,96.))
	await go(Vector3(origin+x,0,75.))
	# All authoring remains one collision domain. Both ground and shoulder
	# clearance must be genuine even when a player flies lower than an arch.
	var space:PhysicsDirectSpaceState3D=p.get_world_3d().direct_space_state
	var q:=PhysicsRayQueryParameters3D.create(Vector3(origin+x,2.,78.),Vector3(origin+x,2.,95.))
	q.exclude=[p.get_rid()]
	check(space.intersect_ray(q).is_empty(),"clear shoulder lane %.2f"%x)
	if not baseline:
		q=PhysicsRayQueryParameters3D.create(Vector3(origin+x,13.,82.),Vector3(origin+x,3.,82.))
		q.exclude=[p.get_rid()]
		check(not space.intersect_ray(q).is_empty(),"real overhead arch %.2f"%x)
		var wall_x:=origin+signf(x)*23.26
		q=PhysicsRayQueryParameters3D.create(Vector3(wall_x,1.,80.9),Vector3(wall_x,1.,83.1))
		check(not space.intersect_ray(q).is_empty(),"rooted pier %.2f"%x)

func _run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_cmdline_user_args().has("--life-test"):
		quit(2)
		return
	seed(420753)
	Engine.physics_ticks_per_second=30
	baseline=OS.get_cmdline_user_args().has("--baseline")
	images=OS.get_environment("NW_LIVING_MEDIA")
	render=DisplayServer.get_name()!="headless" and not images.is_empty()
	if not await launch_actual():
		print("FAIL actual title / expedition entry")
		quit(1)
		return
	if render: RenderingServer.render_loop_enabled=false
	manager=demo.causal.get_node_or_null("Neighborhood")
	director=demo.get_node("RenderV4")
	check(manager!=null,"production neighborhood")
	if not manager:
		quit(1)
		return
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(6)
	var arrived:bool=city.travel(10)
	check(arrived,"Noctis travel")
	if not arrived or not city.night_city:
		quit(1)
		return
	await ticks(20)
	if render: root.disable_3d=false
	p.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	city.night_city.visit(1)
	await ticks(12)
	if render:
		await frame("market_lane",Vector3(16115.1,1.66,63.60),2.92)
		await frame("clock_market",Vector3(16109.0,1.66,44.50),2.90)
	# Same six market lanes retain the local city geometry and existing
	# stalls; this is normal player movement, not just teleport probes.
	if not OS.get_cmdline_user_args().has("--pictures-only"):
		for i in 3:
			city.night_city.visit(i)
			await ticks(4)
			var at:=16000.+100.*i
			for side in [-1.,1.]:
				await aisle(side*14.72,at)
	# Walk the genuine Printing Court doorway before using the attic-tagged
	# furnished lease. The production script mounts and updates the board.
	city.night_city.visit(2)
	await spawn(Vector3(16200.,0.,77.))
	await go(Vector3(16200.,0.,82.67))
	await go(Vector3(16203.9,0.,82.67))
	await ticks(35)
	check(stream.zone=="noctis/2" and stream.inside,"existing Printing Court interior")
	if not baseline:
		var step=preload("res://tools/interior_world/households.gd")
		await step.enter(self,"noctis/2",false)
	check(is_instance_valid(manager.kitchen),"actual furnished lease")
	if is_instance_valid(manager.kitchen):
		var corner=manager.kitchen.get_node_or_null("NoctisAtticMemoryCorner")
		if not baseline:
			check(is_instance_valid(corner),"physical anchor board mounted")
			if is_instance_valid(corner):
				var initial:Dictionary=demo.causal.db.anchors.duplicate(true)
				check(corner.cards.size()==C.ANCHORS,"all six numbered slots")
				check(corner.actual_ids.size()==initial.size(),"actual slots before test")
				var key:="qa.noctis.memory"
				check(demo.causal.submit_command(C.command("item",key,demo.causal.current_region(),"qa.noctis.anchor.award")).ok,"actual causal award in disposable slot")
				check(demo.causal.db.pin(key),"actual ledger pin")
				await ticks(40)
				check(key in corner.actual_ids,"real pinned item displayed")
				var found:=false
				for card in corner.cards:
					if card.get_meta("anchor_id","")==key: found=true
				check(found,"real identifier on physical card")
				check(demo.causal.db.anchors.size()==initial.size()+1,"projection did not write extra state")
		if render:
			if baseline: await frame("printing_attic",Vector3(16209.4,1.66,92.25),3.22)
			else: await frame("upper_attic",stream.active.to_global(Vector3(4.9,1.72,2.56)),-PI*.5)
	# Leaving the zone/district must remove the memory corner; do not leave
	# a static hearth or labels in the next room.
	check(city.travel(0),"return to Morozov")
	await ticks(30)
	check(not is_instance_valid(manager.kitchen) or not manager.kitchen.has_node("NoctisAtticMemoryCorner"),"attic visual lease released")
	print("NOCTIS_QA checks=",checks," failures=",issues.size()," baseline=",baseline)
	for issue in issues: print("NOCTIS_ISSUE ",issue)
	quit(int(not issues.is_empty()))

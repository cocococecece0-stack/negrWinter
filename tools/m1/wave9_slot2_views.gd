extends "res://tools/m1/qualify.gd"
## Fixture for camera equality only, not evidence of traversal or quest progress.
const LENSES = [
	["north",0,Vector3(-4,1.65,-74),Vector3(9,8,-21),68.,12.4,"clear"],
	["quay",8,Vector3(6955,1.65,304.5),Vector3(6912,.36,301),68.,15.,"storm"],
	["canal",9,Vector3(12049,2.1,56),Vector3(12049,3,-26),68.,17.6,"clear"],
	["market",10,Vector3(16001,2,4),Vector3(16000,8,37),68.,17.6,"clear"],
	["07",10,Vector3(16048,54,116),Vector3(16100,21,4),55.,16.6,"clear"],
	["08",10,Vector3(16010,211,236),Vector3(16106,0,24),55.,16.6,"clear"],
	["shore",-1,Vector3(-1834,5,6497),Vector3(-1796,-22,6620),55.,12.4,"clear"]
]

func go():
	seed(420753)
	if not await start(): return
	var city=d.districts
	d.world.progress.merge({"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	p.viewmodel.hide()
	d.get_node("MissionHUD").hide()
	d.get_node("TouchControls").hide()
	var director=d.get_node("RenderV4")
	print("CAMERA_TEST ",Engine.get_version_info().string," ",root.size," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name())
	var count:=0
	for v in LENSES:
		if not args.has("--all") and not args.has(v[0]): continue
		var index:=maxi(0,v[1])
		if city.district!=index:
			assert(city.travel(index))
			if index==10: city.night_city.visit(1)
		p.set_physics_process(false)
		p.velocity=Vector3.ZERO
		p.rotation=Vector3.ZERO
		var cam:Camera3D=p.camera
		cam.fov=v[4]
		p.position=v[2]-Vector3.UP*.84
		cam.global_position=v[2]
		cam.look_at(v[3])
		if v[1]>=0: city.stream(p.position)
		director.present(v[5],v[6],true)
		await settle()
		for i in 160:
			if city.horizon.pending.is_empty(): break
			await process_frame
		assert(not city.horizon.pending and not w.queue and not w.jobs)
		await wait(18)
		assert(root.get_camera_3d()==cam and cam.global_position.distance_to(v[2])<.025)
		var row:={"tag":v[0],"eye":str(cam.global_position),"axis":str(-cam.global_basis.z),"fov":cam.fov,
			"hour":v[5],"weather":director.light.chosen,"cells":w.cells.size(),"nodes":get_node_count(),
			"resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
			"static":OS.get_static_memory_usage(),"horizon":city.horizon.report()}
		if DisplayServer.get_name()!="headless":
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
			row.calls=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			row.primitives=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			row.shadow=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			row.texture_bytes=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
			assert(row.calls>0)
			for arg in args:
				if arg.begins_with("--frames="):
					assert(root.get_texture().get_image().save_png(arg.trim_prefix("--frames=").path_join(v[0]+".png"))==OK)
		print("CITY ",JSON.stringify(row))
		count+=1
	assert(count>0)
	current_scene.queue_free()
	await wait(6)
	print("CITY_LENS_PASS ",count)
	quit()

extends SceneTree
## Production expedition, campaign-complete isolated fixture. Pose probes only.
## Run this exact file unchanged on the parent and PR. No exposure overrides.
const G=preload("res://native/country/geo.gd")
const V=[
	["south",Vector3(16048,54,116),Vector3(16080,0,34)],
	["high",Vector3(16010,211,236),Vector3(16106,0,24)],
	["cut",Vector3(16049,3.5,114),Vector3(16050,-12,64)],
	["crest",Vector3(16060,151,29),Vector3(16061,-8,30)],
	["lane",Vector3(16115.1,1.66,63.60),Vector3(16109,5,88)],
	["archive",Vector3(16116,46,-4),Vector3(16151,32,-44)],
	["fang",Vector3(15678,93,54),Vector3(16112,4,26)]]
func _initialize(): call_deferred("run")

func run():
	seed(420753)
	var demo=load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city=demo.districts
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	assert(city.travel(10))
	city.night_city.visit(1)
	var player=demo.player
	var cam:Camera3D=player.camera
	player.set_physics_process(false)
	player.rotation=Vector3.ZERO
	player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	var args:=OS.get_cmdline_user_args()
	var render:=DisplayServer.get_name()!="headless"
	var director=demo.get_node("RenderV4")
	var hour:=13.25
	director.present(hour,"clear",true)
	print("N7_VIEW ",root.size," ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method())
	for v in V:
		if not args.has("--all") and not args.has(v[0]): continue
		cam.fov=62.
		player.position=v[1]-cam.position
		cam.look_at(v[2])
		city.stream(player.position)
		director.present(hour,"clear",true)
		for j in 1400:
			await process_frame
			if j>12 and not city.country.queue.size() and not city.country.jobs.size(): break
			if j%4==0: OS.delay_msec(2)
		assert(not city.country.queue and not city.country.jobs, "country not settled")
		assert(cam.current and cam.global_position.distance_to(v[1])<.02 and city.country.frame==3)
		var space:=cam.get_world_3d().direct_space_state
		var hit_count:=0
		var minimum:=0.
		var hits:={}
		for x in range(-48,300,4):
			for z in range(-98,150,4):
				var q:=Vector3(16000+x,0,z)
				var ray:=PhysicsRayQueryParameters3D.create(q-Vector3.UP*2.65,q-Vector3.UP*118.,1)
				var hit:=space.intersect_ray(ray)
				if hit:
					hit_count+=1
					minimum=minf(minimum,hit.position.y)
					var key:=str(hit.collider.get_class())
					hits[key]=hits.get(key,0)+1
		var env:Environment=demo.weather_environment.environment
		var record:={"pose":v[0],"eye":str(cam.global_position),"toward":str(-cam.global_basis.z),"fov":cam.fov,"hour":hour,"exposure":env.tonemap_exposure,"clip":cam.far,"terrain_hits":hit_count,"minimum":minimum,"geo":hits,"cells":city.country.cells.size()}
		print("TERRAIN ",JSON.stringify(record))
		if render:
			var samples:=[]
			var loops:=1 if args.has("--single") else 4
			for k in loops:
				await process_frame
				var t:=Time.get_ticks_usec()
				RenderingServer.force_draw(false)
				RenderingServer.force_sync()
				if k>0 or loops==1: samples.append((Time.get_ticks_usec()-t)*.001)
			samples.sort()
			record["host_sync_ms"]=samples[samples.size()/2] if loops>1 else null
			record["visible"]=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			record["calls"]=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			record["shadow"]=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			record["static_mib"]=OS.get_static_memory_usage()/1048576.
			record["driver_mib"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.
			print("FRAME ",JSON.stringify(record))
			if OS.get_environment("OUT"):
				assert(root.get_texture().get_image().save_png(OS.get_environment("OUT")+"/"+v[0]+".png")==OK)
	demo.queue_free()
	for i in 6: await process_frame
	print("N7_VIEW_PASS")
	quit()

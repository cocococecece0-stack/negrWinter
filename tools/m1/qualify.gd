extends SceneTree
## Reference lenses in the live expedition. Never open a player's profile.
const G=preload("res://native/country/geo.gd")
const S=preload("res://native/interface/session.gd")
var d
var w
var p
var args:=OS.get_cmdline_user_args()

func _initialize():
	call_deferred("go")

func wait(n:int):
	for i in n:await physics_frame

func settle():
	await wait(18)
	for i in 900:
		if not w.jobs and not w.queue: return
		if i%4==0:OS.delay_msec(2)
		await physics_frame
	assert(false,"Streaming backlog")

func start():
	if not "--disposable" in args or FileAccess.file_exists(S.INDEX) or S.inspect(0).state!="empty":
		printerr("Supply an empty user data directory and --disposable --touch")
		quit(2)
		return false
	assert(S.select(0) and S.expedition(self)==OK)
	await wait(16)
	d=current_scene
	p=d.player
	d.mission._set_stage(3)
	p.position=Vector3(0,1,19)
	d.mission._process(.016)
	assert(d.mission.completed)
	d.transit.toggle()
	d.transit.choose(0)
	d.districts.signals=255
	d.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_grid":7,"xinhai_canal":3},true)
	G.prepare()
	w=d.districts.country
	print("M1 anchor ",d.causal.network.zones["corridors.axis.00"].point)
	return true

func lane(i:int,dir:int)->Vector3:
	var path=G.tracks[0]
	var forward:Vector3=path[i+dir]-path[i-dir]
	return path[i]+forward.cross(Vector3.UP).normalized()*3.15

func mount(i:int,dir:int):
	var at:=lane(i,dir)
	var f:=lane(i+dir,dir)-lane(i-dir,dir)
	p.position=at+Vector3.UP*.95
	p.rotation=Vector3(0,atan2(-f.x,-f.z),0)
	p.velocity=Vector3.ZERO
	p.set_physics_process(true)
	await settle()
	w._vehicle()
	assert(w.tour.park(at,p.rotation.y))
	assert(w.tour.board() and w.driving())
	await wait(68)
	assert(w.tour.camera==root.get_camera_3d())

func sample(label:String,h:float,weather:String):
	var director=d.get_node("RenderV4")
	director.present(h,weather,true)
	await wait(24)
	var cam:=root.get_camera_3d()
	assert(cam==director.view() and director.light.chosen==weather)
	var row:={"tag":label,"eye":str(cam.global_position),"axis":str(-cam.global_basis.z),"fov":cam.fov,"h":h,"weather":weather,"wet":director.light.mix_state.wet}
	if w.driving() and not w.tour.car.cockpit:
		var car=w.tour.car
		var e:Vector3=car.spec.extent
		var bounds:=Rect2(cam.unproject_position(car.global_position),Vector2.ZERO)
		for x in [-e.x,e.x]:
			for y in [0.,e.y]:
				for z in [-e.z,e.z]:
					bounds=bounds.expand(cam.unproject_position(car.to_global(Vector3(x,y,z))))
		row["vehicle"]=[car.spec.key,str(e),bounds.size.x/root.get_visible_rect().size.x,bounds.get_center().y/root.get_visible_rect().size.y]
	if DisplayServer.get_name()!="headless":
		for n in 2:
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
		row["calls"]=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		row["primitives"]=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		row["textures"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
		for arg in args:
			if arg.begins_with("--frames="):
				assert(root.get_texture().get_image().save_png(arg.trim_prefix("--frames=").path_join(label+".png"))==OK)
	row["resources"]=Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	print("FRAME ",JSON.stringify(row))

func go():
	if not await start():return
	d.get_node("MissionHUD").visible=false
	d.get_node("TouchControls").visible=false
	p.set_physics_process(false)
	var eye:=Vector3(-1880.013,-4.429,6348.546)
	p.rotation=Vector3.ZERO
	p.position=eye-p.camera.position
	d.districts.stream(p.position)
	p.camera.look_at(G.tracks[0][81]+Vector3.UP)
	p.camera.fov=55
	await settle()
	await sample("overview",16.6,"clear")
	assert(p.camera.global_position.distance_to(eye)<.025)
	p.camera.rotation=Vector3.ZERO
	await mount(100,1)
	await sample("noon",12.4,"clear")
	await sample("dusk",17.6,"clear")
	await sample("storm",15.0,"storm")
	p.toggle_view()
	await wait(12)
	assert(w.tour.car.cockpit)
	await sample("inside",15.0,"storm")
	p.toggle_view()
	assert(not w.tour.car.cockpit)
	print("M1_LENS_PASS")
	current_scene.queue_free()
	await wait(5)
	quit()

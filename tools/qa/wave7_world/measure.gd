extends SceneTree
## Same runner, production sector streaming and player camera on either revision.
const V=preload("res://tools/horizon/views.gd")
const G=preload("res://native/country/geo.gd")
var demo
var city
var args=OS.get_cmdline_user_args()
var failed:=false
var cases:=[]
var rendered:=DisplayServer.get_name()!="headless"

func _initialize():
	call_deferred("run")

func run():
	if not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-") or not OS.is_debug_build():
		quit(2)
		return
	seed(7301)
	print("DEVICE ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size)
	demo=load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	city=demo.districts
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	for j in [0,1,2,3,4,5,6,7,19,20,9,10,11,12,21]: cases.append(V.POINTS[j])
	cases.append(["quay",8,Vector3(-1045,1.65,304.5),Vector3(-1088,.36,301),0])
	for j in [13,14,15,22]: cases.append(V.POINTS[j])
	cases.append(["canal-air",9,Vector3(-139,62,126),Vector3(19,1,-7),0])
	cases.append(["yard-air",9,Vector3(98,52,276),Vector3(-62,3,308),0])
	G.prepare()
	for j in 5:
		var path:PackedVector3Array=G.tracks[j]
		var k:=roundi(path.size()*[.31,.447,.62,.56,.62][j])
		cases.append([["m1","m2","r3","pass","dam"][j],-1,path[k]+Vector3.UP*1.67,path[mini(path.size()-1,k+7)]+Vector3.UP*1.1,0])
	var count:=0
	for row in cases:
		if not args.has("--all") and row[0] not in args: continue
		await point(row)
		count+=1
	demo.free()
	for i in 4: await process_frame
	print("STREET_RUN count=",count," failed=",failed)
	quit(int(failed or count==0))

func point(row):
	var district:int=maxi(row[1],0)
	var country:bool=row[1]<0
	if city.district!=district or not city.active:
		if not city.travel(district):
			failed=true
			push_error("district "+str(row))
			return
	var base:Vector3=Vector3.ZERO if country else city.point(district)
	if district==9: city.line.sky.select(row[4])
	elif district==8:
		city.chapter.lighting(row[4]!=0,false)
		city.chapter.set_rain(row[4]==2,false)
	else: demo.get_node("Weather").set_weather(row[4])
	var p=demo.player
	p.set_physics_process(false)
	var cam:Camera3D=p.camera
	p.rotation=Vector3.ZERO
	cam.fov=68.
	p.position=base+row[2]-cam.position
	p.velocity=Vector3.ZERO
	cam.look_at(base+row[3])
	if not country: city.stream(p.position)
	for i in 28: await physics_frame
	for i in 160:
		if city.horizon.pending.is_empty(): break
		await process_frame
	var w=city.country
	if country or not w.jobs.is_empty():
		for i in 400:
			if w.jobs.is_empty() and w.queue.is_empty(): break
			OS.delay_msec(2)
			await physics_frame
	if country and not w.outside: failed=true
	if cam.global_position.distance_to(base+row[2])>.09 or not cam.current:
		failed=true
		push_error("camera "+str(row[0])+" "+str(cam.global_position))
	var result={"point":row[0],"eye":str(cam.global_position),"target":str(base+row[3]),"far":cam.far,"fov":cam.fov,"tiles":city.tiles.size(),"terrain":w.cells.size(),"jobs":w.jobs.size(),"clock":row[4],"scale":root.scaling_3d_scale}
	for field in ["pending","resident","outer","shells","far_anchor_m"]:
		result[field]=city.horizon.report()[field]
	if rendered:
		for i in 3:
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
		result.draws=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		result.primitives=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		result.shadow=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		result.video=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		if result.draws==0: failed=true
		if args.has("--inspect="+row[0]):
			root.get_texture().get_image().save_png("user://"+row[0]+".png")
	result.static_bytes=OS.get_static_memory_usage()
	var stat:=[]
	OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],stat)
	if stat: result.rss_kib=int(str(stat[0]).strip_edges())
	print("SAMPLE ",JSON.stringify(result))

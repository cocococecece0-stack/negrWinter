extends SceneTree
## Identical absolute camera route on the imported base and candidate.
## No image readback. Start with --fixed-fps 60 --resolution 480x270.
## Entry: [name, city, mode, seconds to advance front, eye, target].
const ROUTE := [
	["snow",0,0,10,Vector3(6,1.61,12),Vector3(5,.14,6)],
	["winter-far",5,1,9,Vector3(3,18,3571),Vector3(29,26,3971)],
	["flat",0,2,12,Vector3(-14.85,1.63,-2.2),Vector3(-11.68,1.3,-2.9)],
	["blizzard",0,2,5,Vector3(.7,1.67,15),Vector3(.1,2.4,-6)],
	["coast-am",8,0,8,Vector3(8100,2.1,5),Vector3(8100,18,95)],
	["coast-far",8,1,12,Vector3(8401,45,498),Vector3(8420,18,394)],
	["stop",8,2,32,Vector3(8012.7,1.6,-27.8),Vector3(8005,1.7,-25)],
	["rain",8,2,5,Vector3(8001,1.6,35),Vector3(8004,1.4,19)],
	["canal-sunset",9,0,9,Vector3(12049,2.1,56),Vector3(12049,3,-26)],
	["canal-far",9,1,10,Vector3(11779,8,2),Vector3(12220,11,-8)],
	["tea",9,3,26,Vector3(11980,1.6,-305.4),Vector3(11980,1.1,-302.16)],
	["monsoon",9,3,5,Vector3(12022,1.58,16),Vector3(12027,.1,1)],
	["fog",10,2,8,Vector3(16001,1.55,69),Vector3(16007,3,82)],
	["gorge",10,0,59,Vector3(16150,33.6,-23),Vector3(16150,39,84)],
	["workshop",10,1,10,Vector3(16000,1.6,86),Vector3(16003,1.3,87)],
	["cold-rain",10,1,5,Vector3(16014,1.65,79),Vector3(16019,2.3,78)]
]
const WARM := 6
const N := 12
var demo
var city
var climate
var render := DisplayServer.get_name()!="headless"
var tick := 0
var dispatch := 0
var all := OS.get_cmdline_user_args().has("--all")
var compact := OS.get_cmdline_user_args().has("--compact")

func _initialize():
	call_deferred("_run")

func _start():
	tick = Time.get_ticks_usec()

func _stop():
	dispatch = Time.get_ticks_usec()-tick

func _run():
	if not render: root.disable_3d = true
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	demo.player.viewmodel.hide()
	demo.get_node("MissionHUD").hide()
	demo.get_node("TouchControls").hide()
	climate = demo.get_node("Climate")
	physics_frame.connect(_start)
	process_frame.connect(_stop)
	print("CONFIG ",Engine.get_version_info().string," ",RenderingServer.get_video_adapter_name()," ",
		RenderingServer.get_current_rendering_method()," ",root.size," ",root.scaling_3d_scale," ",root.msaa_3d)
	var checked := 0
	for view in ROUTE:
		if not all and not (compact and view[0] in ["blizzard","rain","monsoon","cold-rain"]) and not OS.get_cmdline_user_args().has(view[0]): continue
		await _view(view)
		checked += 1
	assert(checked>0)
	await process_frame
	demo.free()
	OS.delay_msec(150)
	for i in 6: await process_frame
	print("ROUTE_PASS ",checked)
	quit()

func _view(v: Array):
	var id: int = v[1]
	var mode: int = v[2]
	if not city.active or city.district!=id: assert(city.travel(id))
	if id==10:
		climate.noctis_mode = mode
	elif id==9:
		city.line.sky.select(mode)
	elif id==8:
		city.chapter.daytime = mode==0
		city.chapter.lighting(mode==2,false)
		city.chapter.set_rain(mode==2,false)
	else: demo.get_node("Weather").set_weather(mode)
	demo.player.set_physics_process(false)
	var cam: Camera3D = demo.player.camera
	demo.player.rotation = Vector3.ZERO
	demo.player.position = v[4]-cam.position
	cam.fov = 68.
	city.stream(demo.player.position)
	cam.look_at(v[5])
	for j in v[3]*2: climate._process(.5)
	for frame in WARM:
		if render: await RenderingServer.frame_post_draw
		else: await process_frame
	var last := Time.get_ticks_usec()
	var stats := {"ms":[],"physics_us":[],"draws":[],"primitives":[],"video_bytes":[]}
	for frame in N:
		if render: await RenderingServer.frame_post_draw
		else: await process_frame
		var now := Time.get_ticks_usec()
		stats.ms.append((now-last)*.001)
		last = now
		stats.physics_us.append(dispatch)
		stats.draws.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		stats.primitives.append(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		stats.video_bytes.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	var out := {"point":v[0],"eye":str(cam.global_position),"far":cam.far,"rain":climate.rainfall,
		"covered":climate.canopy.blocked,"spray":climate.spray.multimesh.visible_instance_count,"phase":climate.state.phase}
	for k in stats:
		var a: Array = stats[k]
		a.sort()
		out[k] = (a[5]+a[6])*.5
	out.p95 = stats.ms[ceili(.95*N)-1]
	if render: assert(out.draws>0 and out.primitives>0)
	assert(cam.global_position.distance_to(v[4])<.03)
	print("POINT ",JSON.stringify(out))

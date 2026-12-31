extends SceneTree
## Fixed physics and inputs. The long gaps don't render on software Vulkan.
## This measures submission + synchronized raster, not device FPS.
const SEED := 420753
const VIEWS := {
	"north":[0,Vector3(110,1.69,-91.4),Vector3(121,8,-81)],
	"shield":[0,Vector3(-7,1.64,12),Vector3(-5,1.4,12)],
	"exchange":[8,Vector3(146,1.65,-95),Vector3(130,5,-83)],
	"puddle":[8,Vector3(1,1.59,-42),Vector3(3,.1,-49)],
	"canal":[9,Vector3(-144,1.67,15),Vector3(-124,4,25)],
	"water":[9,Vector3(25,1.65,11),Vector3(33,.2,0)],
	"arches":[10,Vector3(-3.8,1.66,68),Vector3(0,6,79.55)],
	"bridge":[10,Vector3(139,1.66,70),Vector3(160,3,70)],
	"skyline":[8,Vector3(48,126,-148),Vector3(117,21,-73)]
}
const SKIES := ["clear","cloud","rain","storm","snow","fog"]
var game
var city
var cam: Camera3D
var director
var args := OS.get_cmdline_user_args()
var live := DisplayServer.get_name()!="headless"
var config := {}
var phys := 0
var step := 0
var last := 0
var frame_us := 0

func arg(key: String, fallback := "") -> String:
	for a in args:
		if a.begins_with("--"+key+"="): return a.get_slice("=",1)
	return fallback

func _initialize():
	Engine.physics_ticks_per_second=30
	seed(SEED)
	physics_frame.connect(func(): phys=Time.get_ticks_usec())
	process_frame.connect(func():
		step=Time.get_ticks_usec()-phys
		frame_us=Time.get_ticks_usec()-last
		last=Time.get_ticks_usec())
	call_deferred("_run")

func wait(n: int):
	for i in n: await process_frame

func emit_row(point: String, frame: int, state: String, hour: float, speed:=0., sweep:=0.):
	var tick:=Time.get_ticks_usec()
	if live:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	var us:=Time.get_ticks_usec()-tick
	var v:=Viewport.RENDER_INFO_TYPE_VISIBLE
	var count:=root.get_render_info(v,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var prim:=root.get_render_info(v,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var shadows:=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var rss:=0
	var out:=[]
	if OS.get_name()=="Linux" and OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],out)==0:
		rss=int(out[0])*1024
	if live: assert(count>0 and prim>0)
	var data:=config.duplicate()
	data.merge({"point":point,"frame":frame,"state":state,"hour":hour,"position":str(cam.global_position),"look":str(-cam.global_basis.z),"fov":cam.fov,"step_us":step,"interval_us":frame_us,"draw_us":us if live else null,"draws":count,"prim":prim,"shadows":shadows,"vram":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"rss":rss,"speed":speed,"sweep":sweep,"objects":Performance.get_monitor(Performance.OBJECT_COUNT)})
	if director: data.merge(director.report())
	data["driver"]=RenderingServer.get_current_rendering_driver_name() if live else ""
	data["scale"]=root.scaling_3d_scale
	data["msaa"]=root.msaa_3d
	if director:
		var l=director.light
		data.merge({"sun":str(l.mix_state.sun),"key":str(l.mix_state.key),"energy":l.mix_state.energy,
			"region":l.source.region,"height":cam.global_position.y,"above":l.mix_state.above,
			"cloud":l.mix_state.cloud,"front":l.chosen,"gust":l.mix_state.gust})
	print("RV4 ",JSON.stringify(data))
	# GPU counters are sampled before readback. No overlays, LUT or editing.
	if live and arg("capture")!="" and (frame==0 or (frame>0 and point in ["gate","ride","flight","held","photo","day","echo"])):
		var image:=root.get_texture().get_image()
		assert(image and not image.is_empty())
		var path:=arg("capture")+"/"+point+"-"+state+"-%03d.png"%frame
		assert(image.save_png(path)==OK)

func audit():
	var audit_rows:={}
	for node in game.find_children("*","GeometryInstance3D",true,false):
		var mesh = node.mesh if node is MeshInstance3D else (node.multimesh.mesh if node is MultiMeshInstance3D and node.multimesh else null)
		if not mesh: continue
		for i in mesh.get_surface_count():
			var m = node.material_override
			if not m: m=node.get_active_material(i) if node is MeshInstance3D else mesh.surface_get_material(i)
			if m is ShaderMaterial and m.shader:
				var k: String=m.shader.resource_path
				audit_rows[k]=audit_rows.get(k,0)+1
	print("SHADERS ",JSON.stringify(audit_rows))

func attach():
	director=game.get_node_or_null("RenderV4")
	if arg("variant")!="base" and not director:
		director=load("res://native/rendering/v4/director.gd").new()
		director.name="RenderV4"
		game.add_child(director)
	if arg("variant")=="base": assert(not director)
	if director:
		director.configure(arg("omit"),arg("debug"))
	if arg("debug")=="overdraw": root.debug_draw=Viewport.DEBUG_DRAW_OVERDRAW

func sample(point: String):
	var v: Array=VIEWS[point]
	if not city.active or city.district!=v[0]: assert(city.travel(v[0]))
	var home: Vector3=city.point(v[0])
	if v[0]==10:
		city.night_city.visit(1 if point=="bridge" else 0)
		home=city.night_city.HUB
	var p=game.player
	p.set_physics_process(false)
	p.rotation=Vector3.ZERO
	cam=p.camera
	cam.fov=68.
	p.position=home+v[1]-cam.position
	city.stream(p.position)
	cam.look_at(home+v[2])
	var phase:=0
	for weather in arg("states","clear,rain,storm").split(","):
		phase=mini(phase,2)
		if weather in ["clear","rain","storm"]: phase=["clear","rain","storm"].find(weather)
		var hour: float=[12.,18.5,23.5][phase]
		if arg("hour")!="": hour=float(arg("hour"))
		if v[0]==9: city.line.sky.select([2,0,1][mini(phase,2)])
		elif v[0]==8:
			city.chapter.daytime=phase==0
			city.chapter.lighting(phase>=2,false)
			city.chapter.set_rain(phase>0,false)
		elif v[0]==10: game.get_node("Climate").noctis_mode=mini(2,phase)
		else: game.get_node("Weather").set_weather([0,2,1][mini(phase,2)])
		if director: director.present(hour,weather,phase==0)
		await wait(22 if phase==0 else 1)
		emit_row(point,-1,weather,hour)
		await wait(48)
		if args.has("--inventory") and phase==0: audit()
		for frame in int(arg("samples","3")):
			p.position=home+v[1]-cam.position+Vector3.RIGHT*frame*.32
			cam.look_at(home+v[2]+Vector3.RIGHT*frame*.11)
			await wait(2)
			emit_row(point,frame,weather,hour)
		p.position=home+v[1]-cam.position
		cam.look_at(home+v[2])
		phase+=1

func drive(repeat_run:=false):
	if not repeat_run: assert(city.travel(0))
	var p=game.player
	var world=city.country
	game.get_node("Weather").set_weather(2)
	if director: director.present(17.7,"storm",true)
	p.position=Vector3(-1998,1,6033)
	p.rotation.y=PI
	await wait(20)
	assert(world.call_car() and p.interact_aimed() and world.driving())
	var start:float=world.tour.metres
	p.toggle_view()
	var car=world.tour.car
	assert(car.cockpit)
	cam=world.tour.camera
	assert(cam==root.get_camera_3d())
	var touch=game.get_node("TouchControls")
	var stick:=InputEventScreenTouch.new()
	stick.index=4
	stick.pressed=true
	stick.position=touch.overlay.stick_pos-Vector2(0,touch.stick_radius(touch.overlay.size)*.99)
	assert(touch.handle_touch(stick))
	for i in 7:
		await wait(20)
		emit_row("replay" if repeat_run else "ride",i,"storm",17.7,car.velocity,car.sweep)
	touch.reset_touches()
	assert(world.tour.metres-start>22. and car.sweep!=0.)
	print("RIDE ",world.tour.metres-start," ",world.tour.position)
	if not repeat_run:
		assert(not world.tour.leave())
		p.touch_move=Vector2.DOWN
		for i in 120:
			await physics_frame
			if car.velocity<.18: break
		touch.reset_touches()
		assert(p.interact_aimed() and not world.driving() and p.camera.current)
		await wait(4)
		return
	# The distant view uses the same streamed country and camera far plane.
	var pose:=cam.global_transform
	cam.global_position=pose.origin+Vector3(-15.,52.,-26.)
	cam.look_at(pose.origin+Vector3(88.,12.,430.))
	emit_row("hinterland",0,"storm",17.7,car.velocity,car.sweep)
	cam.global_transform=pose

func key(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func flight():
	game=load("res://native/main.tscn").instantiate()
	root.add_child(game)
	game.ui.toggle("")
	game.music.stop()
	game.music.stream=null
	game.ui.hide()
	game.day=false
	game.weather=2
	game.atmosphere()
	game.hero.position=Vector3(25.,46.,102.)
	game.yaw=.27
	game.pitch=-.21
	game.camera_ready=false
	cam=game.cam
	attach()
	var crosses:=[]
	if director:
		director.present(17.7,"breakthrough",true)
		director.cloud_layer_crossed.connect(func(up): crosses.append(up))
	await wait(3)
	key(KEY_V,true)
	key(KEY_V,false)
	key(KEY_SPACE,true)
	await wait(2)
	assert(game.flying)
	var peak:=0.
	for i in 72:
		if i==32:
			key(KEY_SPACE,false)
			key(KEY_W,true)
		if i==39:
			key(KEY_W,false)
			key(KEY_Z,true)
		await wait(4)
		peak=maxf(peak,cam.global_position.y)
		if i%int(arg("stride","1"))==0: emit_row("flight",i,"breakthrough",17.7,game.vel.length())
	key(KEY_Z,false)
	print("FLIGHT ",peak," ",cam.global_position," ",crosses)
	assert(peak>120. and cam.global_position.y<82.)
	if director: assert(crosses==[true,false])

func gates():
	game=load("res://native/main.tscn").instantiate()
	root.add_child(game)
	attach()
	cam=game.cam
	game.set_physics_process(false)
	game.ui.hide()
	game.music.stop()
	game.music.stream=null
	OS.delay_msec(85)
	var gate: Vector3=game.city.gates[0]+Vector3.UP*3.5
	for i in 8:
		if i<=1:
			game.day=i==0
			game.weather=1
			game.atmosphere()
			if director: director.present(12. if i==0 else 18.46,"clear",true)
		var at: Vector3=game.points[2]+Vector3(8,15,70) if i==0 else gate+Vector3(4.-i*.55,1.55,43.-i*5.9)
		cam.position=at
		cam.look_at(game.points[2]+Vector3.UP*9. if i==0 else gate)

		await wait(4)
		emit_row("forge" if i==0 else "gate",i,"clear",12. if i==0 else 18.46)

func _run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("rv4-"))
	config={"variant":arg("variant"),"omit":arg("omit"),"debug":arg("debug"),"seed":SEED,"device":RenderingServer.get_video_adapter_name(),"method":RenderingServer.get_current_rendering_method() if live else "headless","size":str(root.size),"engine":Engine.get_version_info().string}
	if not live: root.disable_3d=true
	if arg("point")=="gate": await gates()
	elif arg("point")=="flight": await flight()
	else:
		game=load("res://native/morozov_destructible_demo.tscn").instantiate()
		game.sandbox_run=true
		root.add_child(game)
		game.mission._set_stage(3)
		game.mission._process(.016)
		city=game.districts
		city.signals=255
		game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
		game.player.viewmodel.hide()
		game.get_node("MissionHUD").hide()
		game.get_node("TouchControls").hide()
		attach()
		for point in arg("point","north").split(","):
			if point=="ride":
				await drive()
				await drive(true)
			else: await sample(point)
	if live and director and not arg("omit") and not arg("debug") and args.has("--layers"):
		preload("layers.gd").new().measure(director,arg("point").split(",")[-1],cam)
	if director and arg("point").split(",")[-1]=="shield" and args.has("--layers") and not arg("omit") and not arg("debug"):
		await preload("inspection.gd").new().inspect(self,director,cam)
	if live:
		RenderingServer.force_sync()
		OS.delay_msec(380)
		root.disable_3d=true
	game.queue_free()
	await wait(6)
	if live:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		OS.delay_msec(450)
		await wait(8)
	print("ROUTE_OK")
	quit()

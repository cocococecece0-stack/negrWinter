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
	"gardens":[9,Vector3(4.,1.7,-278.),Vector3(13.,6.,-300.)],
	"yard":[9,Vector3(-4.,1.7,270.),Vector3(9.,6.,300.)],
	"rift":[10,Vector3(204.,1.69,28.),Vector3(191.,6.,7.)],
	"lamps":[0,Vector3(-2.,1.58,18.),Vector3(-8.,6.,-11.)],
	"bow":[8,Vector3(48,66,-148),Vector3(148,86,-70)],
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
	if director:
		data.merge(director.report())
		data["pillars"]=director.fx.pillars.multimesh.visible_instance_count if director.fx.pillars.visible else 0
		data["clock_sec"]=director.light.local_time
		data["canonical"]=str(director.light.source.address)
		data["sim_tick"]=Engine.get_physics_frames()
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
	var v:Array
	if point.begins_with("morozov"):
		v=[int(point[-1]),Vector3(3.,1.63,30.),Vector3(-8.,4.,9.)]
	elif point.begins_with("aurelia"):
		var at:Vector3=preload("res://native/aurelia.gd").PLAZAS[int(point[-1])]
		v=[8,at+Vector3(1.,1.67,36.),at+Vector3(24.,5.,-8.)]
	elif point.begins_with("port"):
		var x:=100.*(int(point[-1])-1)+26.
		v=[9,Vector3(x,1.66,14.),Vector3(x+4.,2.,-12.)]
	else: v=VIEWS[point]
	if not city.active or city.district!=v[0]: assert(city.travel(v[0]))
	var home: Vector3=city.point(v[0])
	if v[0]==10:
		city.night_city.visit(2 if point=="rift" else (1 if point=="bridge" else 0))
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
		if director:
			assert(director.light.catalog.table.has(weather))
			director.present(hour,weather,phase==0)
		await wait(22 if phase==0 else 1)
		if phase==0 or args.has("--layers") or not live or point=="north": emit_row(point,-1,weather,hour)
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
	if director: director.present(23.55,"blizzard",true)
	p.position=Vector3(-1998,1,6033)
	p.rotation.y=PI
	await wait(20)
	assert(world.call_car())
	if arg("point")=="saloon":
		# Touring.setup configures the GT's movable doors once. Mirror that
		# initialization on a newly mounted coach in this fixture only.
		preload("res://native/transport/garage/catalog.gd").mount(world.tour.car,1)
		for leaf in world.tour.car.find_children("*","CollisionObject3D",true,false): leaf.collision_layer=4
	assert(p.interact_aimed() and world.driving())
	print("CAR ",world.tour.car.spec.key," ",world.tour.car.spec.blade)
	var start:float=world.tour.metres
	var car=world.tour.car
	# The integrated garage remembers the last view across re-entry.
	# Verify its inverse too before putting both runs in the same seat.
	if car.cockpit:
		p.toggle_view()
		assert(not car.cockpit)
	p.toggle_view()
	assert(car.cockpit)
	cam=world.tour.camera
	assert(cam==root.get_camera_3d())
	var touch=game.get_node("TouchControls")
	var stick:=InputEventScreenTouch.new()
	stick.index=4
	stick.pressed=true
	# The integrated driving HUD has a separate pedal. Wait for its
	# layout and require a consumed throttle press, not just a HUD touch.
	await wait(4)
	assert(touch.overlay.drive_active)
	stick.position=touch.overlay.drive_layout.boxes.GAS.get_center()
	assert(touch.handle_touch(stick) and p.touch_move.y<-.9)
	for i in (7 if repeat_run else 28):
		await wait(20 if repeat_run else 5)
		if not repeat_run and (i+1)%int(arg("stride","1")): continue
		emit_row("replay" if repeat_run else "ride",i,"blizzard",23.55,car.velocity,car.sweep)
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
	emit_row("hinterland",0,"blizzard",23.55,car.velocity,car.sweep)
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
	var immersed:=false
	var cleared:=false
	var min_depth:=INF
	var max_density:=0.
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
		if director:
			var mix_state:Dictionary=director.light.mix_state
			max_density=maxf(max_density,mix_state.cloud)
			min_depth=minf(min_depth,game.env.fog_depth_end)
			if mix_state.cloud>.86 and game.env.fog_enabled and game.env.fog_depth_end<120.:
				immersed=true
			if immersed and mix_state.above>.97 and mix_state.cloud<.05 and game.env.fog_depth_end>240.:
				assert(director.sea.towers.visible and director.sea.bank.visible)
				assert(not director.precipitation.visible)
				cleared=true
		if i%int(arg("stride","1"))==0: emit_row("flight",i,"breakthrough",17.7,game.vel.length())
	key(KEY_Z,false)
	print("FLIGHT ",peak," ",cam.global_position," ",crosses)
	assert(peak>120. and cam.global_position.y<82.)
	if director:
		assert(crosses==[true,false])
		print("DECK max_density=",max_density," min_depth=",min_depth," returned=",director.light.mix_state.above)
		assert(immersed and cleared and director.light.mix_state.above<.01)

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

func held():
	assert(city.travel(9))
	var line=city.line
	var p=game.player
	line.sky.select(3)
	director.present(23.5,"rain",true)
	p.position=line.to_global(Vector3(4.6,1.,32.))
	city.stream(p.position)
	await wait(12)
	assert(p.interact_aimed() and line.aboard)
	cam=Camera3D.new()
	game.add_child(cam)
	cam.fov=68.
	cam.make_current()
	cam.global_position=line.to_global(Vector3(24.,6.,-11.))
	cam.look_at(line.to_global(Vector3(8.,8.,-23.)))
	await wait(51)
	var start:float=line.car.position.z
	var bead:=-1
	var at:=Vector3.ZERO
	var release:=false
	var transit:=0.
	for i in 27:
		if i==3: director.hold_rain(1.96)
		await wait(5)
		var fx=director.fx
		if i==4:
			for j in fx.limit:
				if fx.particles[j].y==7. and fx.particles[j].w>0.:
					bead=j
					at=fx.positions[j]
					break
			assert(bead>=0 and fx.hold)
			transit=line.car.position.z
		if i==12:
			assert(fx.hold and fx.positions[bead].distance_to(at)<.001)
			transit=absf(line.car.position.z-transit)
			assert(transit>5.)
		if fx.release_time>0.: release=true
		print("EXPRESS ",i," ",line.car.position.z," ",fx.hold," ",fx.release_time)
		emit_row("held",i,"rain",23.5)
	assert(release and not director.fx.hold and director.fx.release_time<=0. and line.car.position.z<start-20.)
	print("HELD_OK ",transit)
	await wait(150)
	assert(not line.aboard and line.station==0)

func sunset():
	await sample("canal")
	director.present(15.8,"clear",true)
	await wait(5)
	var l=director.light
	var e:float=l.mix_state.exposure
	var a:Vector3=l.mix_state.sun
	var k:Color=l.mix_state.key
	var power:float=l.mix_state.energy
	var peak:=Vector4.ZERO
	l.transition=30.
	l.forecast="rain"
	l.hour=22.
	emit_row("day",0,"sunset",15.8)
	for i in range(1,901):
		await process_frame
		var m:Dictionary=l.mix_state
		var change:=Vector4(absf(e-m.exposure),a.angle_to(m.sun),absf(k.get_luminance()-m.key.get_luminance()),absf(power-m.energy))
		for j in 4: peak[j]=maxf(peak[j],change[j])
		e=m.exposure
		a=m.sun
		k=m.key
		power=m.energy
		if i%30==0: emit_row("day",i/30,"sunset",22.)
	print("DUSK ",peak," final phase ",l.mix_state.phase)
	assert(peak.is_finite() and peak.length()<.04 and l.mix_state.phase>.98)

func photo_loop():
	await sample("arches")
	paused=true
	await wait(3)
	var snap:=JSON.stringify(game.world.progress)
	var clock:float=director.climate.clock.seconds
	var original=director.light.forecast
	var layers:=cam.cull_mask
	var lens:=cam.fov
	var events:=[]
	var listener:=func(id,_duration): events.append(id)
	director.weather_changed.connect(listener)
	for cycle in 10:
		var token:int=director.begin_photo({"preset":"rain","hour":21.5,"freeze":true,"blend":0.,"wind":Vector3.LEFT,"saturation":.57})
		assert(token and not director.begin_photo({}))
		assert(not director.edit_photo(token+1,{}) and not director.edit_photo(token,{"hour":NAN}))
		await wait(2)
		assert(director.light.chosen=="rain" and director.fx.hold)
		assert(director.edit_photo(token,{"reduced":true}))
		if cycle==9: emit_row("photo",0,"return",21.5)
		if cycle%2==1: director.cancel()
		else: assert(director.end_photo(token))
		assert(not director.end_photo(token))
		for i in range(1,11):
			await wait(5)
			if cycle==9: emit_row("photo",i,"return",director.light.hour)
		assert(director.light.forecast==original and director.light.chosen==original)
		assert(not director.photo.token and not director.fx.hold and not director.muted)
	assert(events.is_empty() and snap==JSON.stringify(game.world.progress) and director.climate.clock.seconds==clock)
	assert(cam.cull_mask==layers and cam.fov==lens)
	director.weather_changed.disconnect(listener)
	print("PHOTO_OK cycles=10 clock=",clock)
	paused=false
	await wait(4)

func survey():
	# Use the actual city/port indices. A position sample proves binding, not walking.
	for i in 8: await sample("morozov%d"%i)
	for i in 4:
		await sample("aurelia%d"%i)
		assert(city.chapter.zone(game.player.position-city.chapter.HUB)==i)
	for i in 4:
		await sample("port%d"%i)
		var ferry=city.canal.port(city)
		assert(ferry and ferry.index==i)
	for key in ["gardens","canal","yard","arches","bridge","rift"]:
		await sample(key)

func front_validation():
	assert(city.travel(0))
	cam=game.player.camera
	await wait(4)
	var l=director.light
	var data=l.catalog
	assert(data.validate())
	var prev:=Vector3.ZERO
	for zone in 4:
		for minute in range(1441):
			var light=l.solar(minute/60.,zone,data.table.rain.air,.68,0.)
			assert(light.sun.is_normalized() and light.energy>0. and is_finite(light.exposure))
			if minute: assert(prev.angle_to(light.sun)<.015)
			prev=light.sun
	for row in data.table:
		director.present(21.45,row,true)
		await wait(2)
		var a:Dictionary=l.mix_state.duplicate()
		assert(a.wind.is_finite() and a.air.is_finite() and a.wet>=0. and a.wet<=1.)
		director.present(21.45,row,true)
		await wait(2)
		assert(a==l.mix_state)
	print("FRONTS_OK ",data.table.size())
	var on:float=game.weather_sun.light_energy
	var original=director.saved[game.weather_sun].light_energy
	var before:int=game.world.history_step.get_connections().size()
	var initial:int=node_added.get_connections().size()
	game.remove_child(director)
	assert(is_equal_approx(game.weather_sun.light_energy,original))
	assert(game.world.history_step.get_connections().size()==before-1 and node_added.get_connections().size()==initial-1)
	assert(director.library.entries.is_empty() and director.library.links.is_empty())
	director.free()
	director=null
	attach()
	await wait(6)
	assert(game.world.history_step.get_connections().size()==before and node_added.get_connections().size()==initial)
	print("REBIND_OK prev=",on," restored=",original)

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
		if arg("point") in ["ride","saloon"]:
			game.get_node("MissionHUD").explore()
			game.get_node("TouchControls").show()
		else:game.get_node("TouchControls").hide()
		attach()
		for point in arg("point","north").split(","):
			if point in ["ride","saloon"]:
				await drive()
				await drive(true)
			elif point=="survey": await survey()
			elif point=="presets": await front_validation()
			elif point=="held": await held()
			elif point=="day": await sunset()
			elif point=="photo": await photo_loop()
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

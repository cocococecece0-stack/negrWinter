extends "res://tools/rendering_v4/civil_boot.gd"
## Production boot and forecast. Position QA cameras and skip long intervals on the
## disposable ledger only. Never select a sky, set render time or enter Photo.
var hz:=30
var front_key:=1085
var folder:=""
var trace:FileAccess
var previous:Dictionary={}
var max_energy_step:=0.
var max_exp_step:=0.
var max_angle:=0.
var rows:=0
var peak_gap:=0.
var fresh=preload("res://native/rendering/v4/light.gd").new()

func _run():
	hz=int(arg("hz","30"))
	Engine.physics_ticks_per_second=hz
	folder=arg("out")
	assert(hz in [30,60] and folder.is_absolute_path())
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	trace=FileAccess.open(folder+"/trace.csv",FileAccess.WRITE)
	trace.store_line("tick,zone,front,hour,phase,solar_y,lunar_y,key_y,energy,exposure,fill,coverage,rain,snow,deck,fog_end,clock_gap")
	await boot()
	unlock()
	var route:=arg("route","street")
	match route:
		"bow":front_key=0
		"aurora":front_key=179
		"eclipse":front_key=125
	var c=director.climate
	game.world.progress.front_seed=front_key
	c.state.sequence=float(front_key)*TAU/65536.
	c.clock.worker.sequence=c.state.sequence
	root.disable_3d=not live
	print("SKY_RUN ",route," seed=",front_key," hz=",hz," engine=",Engine.get_version_info().string,
		" method=",RenderingServer.get_current_rendering_method()," gpu=",RenderingServer.get_video_adapter_name(),
		" driver=",RenderingServer.get_current_rendering_driver_name()," size=",root.size," live=",live)
	match route:
		"street":
			await place("north")
			for second in [153.5,213.5,330.,540.,720.]:
				await advance_to(second)
				capture("north_%05d"%int(second*10))
		"towns":
			await place("exchange")
			await advance_to(310.)
			capture("exchange","storm")
			await place("canal")
			await advance_to(330.)
			capture("canal","storm")
			await place("bridge")
			await advance_to(350.)
			capture("bridge","chrono_storm")
		"road":
			await place("road")
			await advance_to(88.)
			capture("road_clear","clear")
			await advance_to(458.)
			capture("road_blizzard","blizzard")
		"bow","aurora","eclipse":
			await place("north" if route=="aurora" else "bow")
			await advance_to({"bow":172.,"eclipse":77.,"aurora":448.}[route])
			var bearing:Vector3=director.light.mix_state.disc.normalized()
			if route=="bow":bearing=Vector3(-bearing.x,.36,-bearing.z)
			if route=="aurora":bearing=Vector3(.14,.79,-1.)
			cam.look_at(cam.global_position+bearing)
			await wait(2)
			capture(route,"sunshower" if route=="bow" else route)
		_:assert(false,"unknown sky route")
	trace.close()
	unload_current_scene()
	await wait(12)
	# Flush deferred RID retirements even when running sparse draws.
	if live:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	assert(rows>0)
	print("W11_SKY_PASS ",route," frames=",rows," continuous_max_delta_energy=",max_energy_step,
		" exposure=",max_exp_step," direction_deg=",max_angle," max_live_energy_gap=",peak_gap)
	quit()

func place(point:String):
	var p=game.player
	var v:Array=VIEWS.get(point, [0])
	if not city.active or city.district!=v[0]:assert(city.travel(v[0]))
	p.set_physics_process(false)
	cam=p.camera
	p.rotation=Vector3.ZERO
	if point=="road":
		city.country.resume({"version":1,"x":-1998.,"z":6110.,"frame":0,"yaw":PI})
		assert(city.country.outside)
		p.rotation.y=PI
		cam.rotation=Vector3(.13,0,0)
	else:
		var at:Vector3=city.point(v[0])
		if v[0]==10:
			city.night_city.visit(1)
			at=city.night_city.HUB
		p.position=at+v[1]-cam.position
		city.stream(p.position)
		cam.look_at(at+v[2])
	cam.fov=68.
	await wait(10)
	assert(cam==root.get_camera_3d())

func advance_to(seconds:float):
	var db=game.causal.db
	var end:=roundi(seconds*60.)
	var increment:=roundi(60./hz)
	assert(db.tick<end)
	var short:=0
	while db.tick<end:
		var remaining:int=end-db.tick
		if remaining>8*60 and "--continuous" not in args:
			db.advance(mini(26,remaining-8*60)/60.)
			short+=1
		var prev_tick:int=db.tick
		await wait(1)
		assert(db.tick>prev_tick and not paused)
		var l=director.light
		var m:Dictionary=l.mix_state
		var fog:Environment=game.weather_environment.environment
		var time_delta:float=absf(l.source.visual_tick*60.-float(db.tick))
		assert(time_delta<increment+1 and m.sun.is_finite() and is_finite(m.exposure))
		if previous and db.tick-previous.tick==increment:
			max_energy_step=maxf(max_energy_step,absf(m.energy-previous.energy))
			max_exp_step=maxf(max_exp_step,absf(m.exposure-previous.exposure))
			max_angle=maxf(max_angle,rad_to_deg(m.sun.angle_to(previous.sun)))
		previous={"tick":db.tick,"energy":m.energy,"exposure":m.exposure,"sun":m.sun}
		trace.store_csv_line(PackedStringArray([db.tick,director.zone,l.chosen,l.star_hour,m.phase,m.disc.y,m.lunar.y,m.sun.y,
			m.energy,m.exposure,m.fill,m.air.x,m.air.y,m.air.z,m.deck,fog.fog_depth_end,time_delta]))
		if db.tick>=end-3*60 and db.tick%6<increment:
			# Use a separate observer of the same host, without changing light state.
			fresh.quality=l.quality
			fresh.source.service=l.source.service
			fresh.catalog=l.catalog
			fresh.roof=l.roof
			var snap:Dictionary=fresh.target(game,director.climate,cam.global_position,{})
			peak_gap=maxf(peak_gap,absf(snap.energy-m.energy))
	assert(absi(db.tick-end)<increment)
	print("CLOCK ",db.tick," fast steps=",short," hour=",director.light.star_hour)

func capture(label:String,expected:=""):
	var info:Dictionary=director.air_sample()
	assert(not info.manual and not info.visual_only and director.photo.token==0)
	if expected!="":assert(info.preset==expected,str([label,expected,info]))
	assert(cam==root.get_camera_3d() and director.light.source.visual_tick>=0.)
	var l=director.light
	var m:Dictionary=l.mix_state
	var env:Environment=game.weather_environment.environment
	var expected_energy:float=fresh.target(game,director.climate,cam.global_position,{}).energy
	var row:={"target_energy":expected_energy,"view":label,"seed":front_key,"hz":hz,"tick":game.causal.db.tick,"zone":director.zone,"id":info.preset,
		"hour":info.hour,"local_sky":l.star_hour,"eye":str(cam.global_position),"look":str(-cam.global_basis.z),"fov":cam.fov,
		"scale":root.scaling_3d_scale,"msaa":root.msaa_3d,"profile":director.quality.resource_path,"size":str(root.size),
		"key":str(m.sun),"sun":str(m.disc),"moon":str(m.lunar),"energy":m.energy,"exposure":m.exposure,"ambient":m.fill,
		"night":m.phase,"lamps":str(m.lamp),"fog_end":env.fog_depth_end,"cloud":m.air.x,"rain":m.air.y,"snow":m.air.z,
		"bow":m.rainbow,"eclipse":m.eclipse,"aurora":m.aurora,"chrono":m.gold,"wind":str(m.wind),"gpu":RenderingServer.get_video_adapter_name(),
		"method":RenderingServer.get_current_rendering_method(),"shadow_fade":game.weather_sun.directional_shadow_max_distance}
	var lights:=0
	for lamp in game.find_children("*","Light3D",true,false):
		if lamp.shadow_enabled and lamp.is_visible_in_tree() and lamp.light_energy>0.:lights+=1
	row.shadow_lights=lights
	if live:
		assert(not RenderingServer.render_loop_enabled)
		var timing:=[]
		for i in 5:
			var begin:=Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
			if i>1:timing.append(Time.get_ticks_usec()-begin)
		timing.sort()
		row.sync_draw_us=timing[1]
		row.draws=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		row.primitives=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		row.shadows=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		row.vram=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		row.texture=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
		row.rss_kib=FileAccess.get_file_as_string("/proc/self/status").get_slice("VmRSS:",1).strip_edges().get_slice(" ",0).to_int()
		var color:=root.get_texture().get_image()
		assert(color and not color.is_empty() and color.save_png(folder+"/"+label+".png")==OK)
	print("W11 ",JSON.stringify(row))
	rows+=1

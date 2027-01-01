extends "res://tools/rendering_v4/route.gd"
## Play the production door and observe the two precipitation owners.
## Road samples use the shipping position restore, not a full road trip.
const Geo=preload("res://native/country/geo.gd")
const Options=preload("res://native/interface/options.gd")
var wind_count:=0
var strikes:=0
var echoes:=0
var passed:=0

# Rain suspension and door animation are in simulation seconds, not frames.
# Sample at the same instants at both physics rates, even with fixed rendering.
func elapse(seconds:float):
	var elapsed:=0.
	for frame in 600:
		await process_frame
		elapsed+=game.get_process_delta_time()
		if elapsed+.000001>=seconds: return
	assert(false,"simulation stalled")

func _run():
	if arg("hz")!="":
		Engine.physics_ticks_per_second=int(arg("hz"))
	print("FRONT_HZ ",Engine.physics_ticks_per_second)
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-rv4-") and "--disposable" in args)
	root.disable_3d=true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await wait(7)
	game=current_scene
	game.command(KEY_M)
	game.command(KEY_8)
	await wait(10)
	game=current_scene
	director=game.get_node("RenderV4")
	game.world.transient=true
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	city=game.districts
	city.signals=255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	if arg("point") in ["","door"]:await door()
	if arg("point") in ["","cells"]:await cells()
	if arg("point") in ["","storm"]:await storm()
	if arg("point") in ["","cabin"]:await cabin()
	game.queue_free()
	await wait(12)
	assert(passed==4 if arg("point")=="" else passed==1)
	print("FRONTS_PASS ",arg("point","all"))
	quit()

func door():
	assert(city.travel(0))
	await wait(9)
	var p=game.player
	p.position=Vector3(-15.,1.,.78)
	p.rotation=Vector3.ZERO
	p.velocity=Vector3.ZERO
	assert(game.interiors.interact("morozov/north/demo/flat01/door"))
	game.get_node("Weather").set_weather(2)
	director.present(23.5,"blizzard",true)
	await wait(20)
	var c=director.climate
	var fx=director.fx
	var outside:=0
	for i in 10:
		for enter in [true,false]:
			p.touch_move=Vector2(0.,-.71 if enter else .71)
			for frame in 38:
				await wait(1)
				if p.position.z< -1.88 if enter else p.position.z>.55:break
			p.touch_move=Vector2.ZERO
			await wait(12)
			print("DOOR ",i," ",p.position," ",p.interior_world.inside," ",c.canopy.blocked," ",fx.visible_drops)
			assert(p.interior_world.inside==enter and c.canopy.blocked==enter)
			var field=director.precipitation
			assert(field.visible!=enter and field.is_physics_processing()!=enter)
			assert((field.multimesh.visible_instance_count==0)==enter)
			if enter:
				assert(not c.weather.snowfall.particles.visible)
				for j in fx.limit:
					if fx.particles[j].y in [5.,6.,7.,8.]:
						assert(fx.positions[j].distance_to(director.view().global_position)>4.)
						outside+=1
			else:assert(c.weather.snowfall.particles.visible)
	print("DOOR_PASS 10 exterior particle observations ",outside)
	passed+=1

func cells():
	var p=game.player
	for index in [0,8,9,10]:
		assert(city.travel(index))
		await wait(9)
		director.present(-1.,"",true)
		await wait(4)
		var snapshot:Dictionary=director.air_sample()
		assert(snapshot.region_id==["MOROZOV","AURELIA","XINHAI","NOCTIS"][[0,8,9,10].find(index)])
		if index==10:assert(director.light.mix_state.phase>.94)
		p.set_physics_process(false)
		var home:Vector3=p.position
		for level in [0.,25.,-26.]:
			p.position.y+=snapshot.deck_local_y+level-director.view().global_position.y
			await wait(2)
			director.present(-1.,"",true)
			await wait(3)
			var air:Dictionary=director.air_sample()
			print("CELL ",air.region_id," ",director.light.chosen," ",level," ",air.cloud," ",air.above)
			if level==0.:assert(air.cloud>.92)
			elif level>0.:assert(air.above>.95)
			else:assert(air.above<.05)
		p.position=home
		p.set_physics_process(true)
	assert(city.travel(0))
	p.set_physics_process(false)
	Geo.prepare()
	var w=city.country
	for idx in Geo.tracks.size():
		var line:PackedVector3Array=Geo.tracks[idx]
		if idx==5:
			# The Wolf’s Fang walkway lies INSIDE the Noctis chart.
			assert(city.travel(10,line[line.size()/2]+Vector3.UP*1.08-Geo.SHIFT[3]))
			await wait(8)
			assert(director.zone=="NOCTIS" and Geo.xz(w.current()).distance_to(Geo.xz(line[line.size()/2]))<.5)
			print("ADDRESS ",idx," ",w.current()," ",director.zone," ",director.light.chosen)
			continue
		if w.frame!=0:assert(city.travel(0))
		p.set_physics_process(false)
		var found:=false
		for i in line.size():
			var v:=line[(i+line.size()/2)%line.size()]
			var q:=Geo.xz(v)
			if Geo.inside(q)>=0 or Geo.surface(q)<=Geo.SEA+.05:continue
			w.resume({"version":1,"x":v.x,"z":v.z,"frame":w.frame,"yaw":PI})
			if not w.outside or Geo.xz(w.current()).distance_to(q)>.1:continue
			await wait(6)
			assert(director.zone=="CORRIDORS" and is_equal_approx(director.air_sample().deck_local_y+director.light.source.offset.y,467.))
			print("ADDRESS ",idx," ",w.current()," ",director.zone," ",director.light.chosen)
			found=true
			break
		if not found:print("NO LAND SAMPLE ",idx," ",line[0]," ",line[-1])
		assert(found)
	p.set_physics_process(true)
	passed+=1

func storm():
	assert(city.travel(9))
	var p=game.player
	city.line.sky.select(3)
	p.position=city.point(9)+Vector3(-144,1.08,15)
	p.rotation=Vector3.ZERO
	p.velocity=Vector3.ZERO
	city.stream(p.position)
	director.wind_updated.connect(func(v,g):assert(v.is_finite() and is_finite(g));wind_count+=1)
	director.thunder_strike.connect(func(t,at):assert(t>0. and at.is_finite());strikes+=1)
	director.climate.daylight.thunder.connect(func(_point):echoes+=1)
	director.present(21.,"storm",true)
	await wait(44)
	var c=director.climate
	var rain=city.line.sky.rain
	var fx=director.fx
	print("CANAL ",p.position," ",c.canopy.blocked," ",c.rainfall," ",rain.visible," ",fx.visible_drops)
	assert(not c.canopy.blocked and rain.visible and fx.dust.visible)
	paused=true
	var stopped:float=c.clock.seconds
	Options.values.atmosphere=0
	Options.values.haze=0
	await wait(5)
	assert(not director.precipitation.visible and not director.precipitation.is_physics_processing())
	assert(not rain.visible and not fx.dust.visible and not game.weather_environment.environment.fog_enabled)
	Options.values.atmosphere=1
	Options.values.haze=1
	await wait(2)
	assert(c.clock.seconds==stopped and rain.visible and fx.dust.visible and game.weather_environment.environment.fog_enabled)
	paused=false
	await wait(25)
	assert(rain.visible and fx.dust.visible and game.weather_environment.environment.fog_enabled)
	var j:=-1
	for i in fx.limit:
		if fx.particles[i].y==5.:j=i
	assert(j>=0)
	var position:Vector3=fx.positions[j]
	var speed:float=rain.speed_scale
	var when:float=c.clock.seconds
	var field=director.precipitation
	assert(field.visible and field.multimesh.visible_instance_count==field.capacity)
	director.hold_rain(1.5)
	await elapse(6./30.)
	var frozen:Vector3=field.drops
	await elapse(26./30.)
	assert(field.suspended and frozen==field.drops)
	assert(fx.hold and fx.caught>0 and fx.positions[j]==position and rain.speed_scale==0. and c.clock.seconds>when)
	await elapse(20./30.)
	assert(not field.suspended and field.bearing.y>0. and field.drops.y>frozen.y)
	assert(not fx.hold and fx.positions[j].y>position.y and rain.speed_scale==speed)
	await elapse(17./30.)
	assert(fx.momentum[j].y<0.)
	assert(field.bearing.y<0.)
	c.state.age=33.6
	await elapse(95./30.)
	print("MONSOON ",fx.caught," drops ",wind_count," wind events ",strikes," strikes ",echoes," thunder")
	assert(wind_count>0 and strikes==1 and echoes==1)
	passed+=1

func cabin():
	assert(city.travel(0))
	var p=game.player
	game.get_node("Weather").set_weather(2)
	p.set_physics_process(true)
	p.position=Vector3(-1998.,1.,6033.)
	p.rotation.y=PI
	await wait(20)
	assert(city.country.call_car())
	assert(p.interact_aimed() and city.country.driving())
	var car=city.country.tour.car
	# The garage can remember either initial view. Assert both transitions.
	if car.cockpit:
		p.toggle_view()
		assert(not car.cockpit)
	p.toggle_view()
	director.present(23.55,"blizzard",true)
	await elapse(34./30.)
	assert(not car.swinging and car.cockpit)
	var wiper:ShaderMaterial
	for rec in director.library.entries.values():
		if rec.domain=="screen" and rec.src==car.coach.screen:wiper=rec.mat
	assert(wiper and car.cockpit and director.fx.dash.visible and director.shelter>.98)
	assert(wiper.get_shader_parameter("rv_inside") and wiper.get_shader_parameter("rv_frost")>.5)
	var cup=car.coach.cabin
	assert(cup.cup.is_visible_in_tree() and cup.steam.emitting)
	var joints:Vector4=wiper.get_shader_parameter("rv_joints")
	var span:float=car.blades[1].get_parent().position.x-car.blades[0].get_parent().position.x
	assert(is_equal_approx(joints.z-joints.x,span))
	var phases:={}
	for i in 45:
		# Sample the completed render tick, before the next physics input.
		await physics_frame
		var phase:float=wiper.get_shader_parameter("phase")
		assert(absf(phase-car.sweep)<.001)
		assert(absf(car.blades[0].rotation.z+.557*(1.-cos(phase)))<.001)
		phases[snappedf(phase,.1)]=true
	assert(phases.size()>20)
	p.toggle_view()
	await wait(6)
	assert(not director.fx.dash.visible and not cup.steam.emitting)
	assert(p.interact_aimed() and not city.country.driving())
	await wait(6)
	assert(director.view()==p.camera)
	print("CABIN_PASS wiper phases ",phases.size()," span m ",span)
	passed+=1

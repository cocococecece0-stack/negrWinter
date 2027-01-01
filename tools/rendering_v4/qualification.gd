extends "res://tools/rendering_v4/civil_boot.gd"
## Same production viewport and controller across revisions. The shots explicitly
## use visual overrides. Actual selection, traversal and slots have separate runs.
const Home=preload("res://native/country/geo.gd")
const Landing=preload("res://native/world/streets/landing.gd")
var marks:=0
var hud:=true

func _run():
	assert("--disposable" in args and OS.get_environment("XDG_DATA_HOME").contains("campaign-rv"))
	if live:RenderingServer.render_loop_enabled=false
	hud=not args.has("--clean")
	if "--title-menu" in args:
		await boot()
		root.disable_3d=not live
	else:
		root.disable_3d=not live
		assert(change_scene_to_file("res://native/main.tscn")==OK)
		await wait(7)
		game=current_scene
		game.command(KEY_M)
		game.command(KEY_8)
		await wait(12)
		game=current_scene
		assert(game.has_node("Mission"))
		game.world.transient=true
		director=game.get_node("RenderV4")
		city=game.districts
	unlock()
	if arg("omit")!="":director.configure(arg("omit"),"")
	game.get_node("MissionHUD").visible=hud
	game.get_node("TouchControls").visible=hud
	config={"engine":Engine.get_version_info().string,"device":RenderingServer.get_video_adapter_name(),"method":RenderingServer.get_current_rendering_method() if live else "headless","size":str(root.size),"hud":hud,"seed":SEED,"source":arg("source"),"selection":"visual QA"}
	var p=game.player
	cam=p.camera
	var batch:=arg("point","four")
	if batch in ["four","snow","winter","hours","rare","fixtures"]:
		assert(city.travel(0))
		if batch in ["four","snow","winter"]:
			game.get_node("Weather").set_weather(2)
			await fixed("north",VIEWS.north[1],VIEWS.north[2],23.5,"blizzard")
			if batch=="winter":
				for id in ["snow","sleet","glaze","fog"]:
					await lens(id,17.12,id)
		if batch in ["rare","fixtures"]:
			game.get_node("Weather").set_weather(0)
			await fixed("pillars",VIEWS.lamps[1],Vector3(-7.,6.,-4.),23.6,"pillars")
			if batch=="rare":await fixed("curtains",Vector3(110,1.69,-91.4),Vector3(134,20,-79),23.6,"aurora")
		if batch=="hours":
			game.get_node("Weather").set_weather(0)
			await fixed("warm",VIEWS.north[1],VIEWS.north[2],17.+7./60.,"clear")
			var at:=cam.global_transform
			await lens("blue",19.+7./60.,"clear")
			assert(cam.global_transform.is_equal_approx(at))
	if batch in ["four","cabin"]:
		if not city.active or city.district!=0:assert(city.travel(0))
		game.get_node("Weather").set_weather(2)
		p.set_physics_process(true)
		p.position=Vector3(-1998.,1.,5933.)
		p.rotation=Vector3(0,PI,0)
		p.velocity=Vector3.ZERO
		await wait(20)
		assert(city.country.call_car())
		assert(p.interact_aimed() and city.country.driving())
		var car=city.country.tour.car
		if not car.cockpit:p.toggle_view()
		cam=city.country.tour.camera
		await wait(28)
		assert(car.cockpit and cam==root.get_camera_3d())
		await lens("inside",23.55,"blizzard")
		if batch=="cabin":await lens("windshield",22.5,"storm")
		assert(p.interact_aimed() and not city.country.driving())
		await wait(6)
		cam=p.camera
	if batch in ["four","canal","chrono","rain"]:
		assert(city.travel(9))
		city.line.sky.select(3)
		var hub:Vector3=city.point(9)
		await fixed("canal",hub+VIEWS.canal[1],hub+VIEWS.canal[2],21.,"storm")
		if batch=="rain":
			for id in ["drizzle","rain"]:
				await lens(id,21.,id)
		if batch=="chrono":
			await lens("held",20.,"held_rain")
			assert(director.fx.hold)
	if batch in ["four","cloud","chrono","height"]:
		assert(city.travel(10))
		city.night_city.visit(1)
		var hub:Vector3=city.night_city.HUB
		if batch=="chrono":await fixed("stormfront",hub+VIEWS.bridge[1],hub+Vector3(166,16,70),23.,"chrono_storm")
		if batch=="height":
			for y in [103.,150.]:
				await fixed("deck%d"%y,hub+Vector3(211.,y,47.),hub+Vector3(51.,y-18.,-56.),17.7,"breakthrough")
		if batch!="chrono":
			await fixed("sunward",hub+Vector3(211.,193.,47.),hub+Vector3(51.,150.,-56.),17.7,"breakthrough")
	if batch in ["rare","pier"]:
		assert(city.travel(8))
		city.chapter.set_rain(true,false)
		var x:float=Home.CITY[1].position.x-Home.SHIFT[1].x-Landing.LENGTH+2.
		var at:=Vector3(x,Landing.TOP+1.58,Landing.Z)
		await fixed("arcs",at,at+Vector3(-.717,.36,-.694),6.22,"sunshower")
		assert(director.light.mix_state.rainbow>.3)
		city.chapter.set_rain(false,false)
		var sun:Vector3=director.light.solar(16.5,1,Vector4.ZERO,0.,0.).disc
		await fixed("corona",at,at+sun,16.5,"eclipse")
		assert(director.light.mix_state.eclipse>.3)
	if batch in ["rare","stars"]:
		assert(city.travel(0))
		p.set_physics_process(false)
		Home.prepare()
		var line:PackedVector3Array=Home.tracks[8]
		var spot:=line[line.size()/2]
		city.country.resume({"version":1,"x":spot.x,"z":spot.z,"frame":0,"yaw":PI})
		assert(city.country.outside)
		p.rotation=Vector3.ZERO
		# Centre the galactic band from outside the RLS corridor lights.
		cam.rotation=Vector3(.65,2.2748,0.)
		await wait(16)
		await lens("remote",.4,"stars")
		assert(absf(cam.global_basis.z.dot(Vector3(.46,-.39,1.).normalized()))<.07)
	assert(marks>0 and (batch!="four" or marks==4))
	unload_current_scene()
	await wait(12)
	if live:
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
	print("QUALIFICATION_PASS ",batch," ",marks)
	quit()

func fixed(label:String,eye:Vector3,target:Vector3,h:float,preset:String):
	var p=game.player
	p.set_physics_process(false)
	cam=p.camera
	p.rotation=Vector3.ZERO
	p.position=eye-cam.position
	city.stream(p.position)
	cam.look_at(target)
	await lens(label,h,preset)
	assert(cam.global_position.distance_to(eye)<.025)

func lens(label:String,h:float,preset:String):
	director.present(h,preset,true)
	await wait(20)
	assert(director.view()==cam and cam==root.get_camera_3d() and director.light.chosen==preset)
	var m:Dictionary=director.light.mix_state
	var env:Environment=director.host.weather_environment.environment
	var car=director.library.car
	var glass:bool=label in ["inside","windshield"]
	var data:={"label":label,"hour":h,"weather":preset,"eye":str(cam.global_position),"look":str(-cam.global_basis.z),"lens":cam.fov,"depth":env.fog_depth_end,"field":director.precipitation.multimesh.visible_instance_count,"wet":m.wet,"air":str(m.air),"sun":str(m.disc),"above":m.above,"bank":m.deck,"occlusion":m.cloud,"aurora":m.aurora,"halo":m.halo,"bow":m.rainbow,"eclipse":m.eclipse,"hold":director.fx.hold,"pillars":director.fx.pillars.multimesh.visible_instance_count if director.fx.pillars.visible else 0}
	if glass:
		data.sweep=car.sweep
		data.steam=car.coach.cabin.steam.emitting
		assert(director.fx.dash.visible and car.cockpit)
	if label=="sunward":
		assert(m.above>.95)
		var expected:=arg("omit")!="clouds"
		assert(director.sea.bank.visible==expected and director.sea.towers.visible==expected)
	print("LENS ",JSON.stringify(data))
	marks+=1
	if not live:return
	var tick:=Engine.get_physics_frames()
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	emit_row(label,0,preset,h)
	assert(Engine.get_physics_frames()==tick)
	var pixels:=root.get_texture().get_image()
	var s:=Vector3.ZERO
	var squares:=0.
	var bright:=0
	var n:=0
	for y in range(2,pixels.get_height(),3):
		for x in range(2,pixels.get_width(),3):
			var pixel:=pixels.get_pixel(x,y)
			s+=Vector3(pixel.r,pixel.g,pixel.b)
			squares+=pixel.get_luminance()**2
			if pixel.get_luminance()>.97:bright+=1
			n+=1
	var average:=s/n
	var gray:=average.dot(Vector3(.2126,.7152,.0722))
	print("RASTER ",label," mean=",gray*255.," sigma=",sqrt(maxf(.0,squares/n-gray*gray))*255.," rgb=",average*255.," highlight=",float(bright)/n," texture_bytes=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))

	if label=="pillars" or ("--layers" in args and label in ["north","canal","sunward","inside"]):
		var fx=director.fx
		var subset:=[director.precipitation]
		if label=="pillars":subset=[fx.pillars]
		if label=="sunward":subset=[director.sea.bank,director.sea.towers]
		if label=="inside":subset=[fx.dash,car.coach.cabin.steam]
		var visible:=[]
		for part in subset:
			if part.is_visible_in_tree():
				visible.append(part)
				part.hide()
		emit_row(label,1,preset+"_off",h)
		var off:=root.get_texture().get_image()
		for part in visible:part.show()
		assert(Engine.get_physics_frames()==tick and not visible.is_empty())
		var hits:=0
		var strong:=0
		var peak:=0.
		for y in pixels.get_height():
			for x in pixels.get_width():
				var step:=absf(pixels.get_pixel(x,y).get_luminance()-off.get_pixel(x,y).get_luminance())
				peak=maxf(peak,step)
				if step>8./255.:hits+=1
				if step>.16:strong+=1
		print("VISIBLE ",label," pixels=",hits," strong=",strong," fraction=",float(hits)/(pixels.get_width()*pixels.get_height())," peak=",peak)
		assert(peak>8./255. and hits>20,"isolated layer not visible on this renderer")

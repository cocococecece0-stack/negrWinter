extends SceneTree
## Use a disposable XDG_DATA_HOME and -- --touch --isolated-weather.
## Boots the project menu and exercises its real map, save writer and loader.
var demo
var city
var climate
var claps := 0

func _initialize():
	call_deferred("_run")

func _at(p: Vector3, roof: bool, room: bool):
	demo.player.position = p
	city.stream(p)
	for frame in 4: await physics_frame
	assert(climate.canopy.blocked==roof,str(p))
	assert(climate.indoors==room,str(p))
	if roof:
		if city.night_city: assert(not climate.showers.night.visible)
		elif city.xinhai: assert(city.line.sky.rain.amount_ratio==0. and not city.line.sky.rain.visible)
		elif city.aurelia: assert(city.chapter.rain.amount_ratio==0. and not city.chapter.rain.visible)
		else: assert(not climate.weather.snowfall.particles.visible)

func _run():
	if not OS.get_cmdline_user_args().has("--isolated-weather"):
		quit(2)
		return
	assert(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))==OK)
	for frame in 3: await process_frame
	current_scene.ui.touch.press(KEY_M)
	assert(current_scene.ui.menu=="map")
	current_scene.ui.touch.press(KEY_8)
	for frame in 4: await process_frame
	demo = current_scene
	climate = demo.get_node("Climate")
	city = demo.districts
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	demo.player.set_physics_process(false)
	assert(city.travel(0))
	await _at(Vector3(-15,.94,-4),true,true)
	await _at(city.STOPS[0]+Vector3.UP*.81,true,false)
	await _at(Vector3(0,.81,21),false,false)
	for j in 136: climate._process(.5)
	assert(climate.state.temperature>2. and climate.showers.drizzle.visible)
	await _at(Vector3(-15,.94,-4),true,true)
	assert(not climate.showers.drizzle.visible)
	await _at(Vector3(0,.81,21),false,false)
	var sun = demo.weather_sun
	var start: float = sun.light_energy
	climate.weather.set_weather(2)
	var end: float = sun.light_energy
	climate._process(.12)
	assert(sun.light_energy>lerpf(start,end,.1) and sun.light_energy<start)
	for j in 32: climate._process(.1)
	assert(is_equal_approx(sun.light_energy,end))
	assert(city.travel(8))
	city.chapter.set_rain(true)
	await _at(Vector3(8012.7,.81,-27.8),true,false)
	var stop: Vector4 = city.basic.get_shader_parameter("stop_roof")
	assert(stop==city.chapter.rain_material.get_shader_parameter("shelter"))
	assert(city.basic.get_shader_parameter("covered_walks")==city.chapter.roofs)
	assert(not climate.showers.drizzle.visible)
	await _at(Vector3(8003,.81,32),false,false)
	var hits: int = climate.spray.totals.x
	for j in 45: await physics_frame
	assert(climate.spray.totals.x>hits)
	climate.daylight.thunder.connect(func(_p): claps+=1)
	for j in 308: climate._process(.1)
	assert(claps==0 and climate.daylight.thunder_left>0.)
	for j in 30: climate._process(.1)
	assert(claps==1 and climate.wetness>.87)
	assert(climate.sound.spatial[4].stream==climate.sound.samples.thunder and climate.sound.spatial[4].playing)
	# Follow the real animated passenger car. Validate the rain mask against
	# the shell and silence the old thunder voice on the next transfer.
	var coach: Node3D = city.chapter.exchange.interior
	await _at(coach.global_position-Vector3.UP*.48,true,true)
	assert(climate.canopy.cabin)
	var rect: Vector4 = city.chapter.rain_material.get_shader_parameter("coach")
	assert(absf(rect.x-coach.global_position.x)<.01 and absf(rect.y-coach.global_position.z)<1.)
	assert(city.travel(9))
	city.line.sky.select(3)
	await _at(Vector3(11980,.81,-300),true,false)
	assert(not climate.sound.spatial[4].playing)
	var splash: int = climate.spray.totals.x
	for j in 26: await physics_frame
	assert(climate.spray.totals.x==splash and climate.spray.totals.z>0)
	for j in 28: climate._process(.1)
	assert(climate.sound.strength.z>.04 and climate.sound.strength.y<.001)
	await _at(city.line.car.global_position+Vector3.UP*.92,true,true)
	assert(climate.canopy.cabin)
	await _at(Vector3(12022,.81,16),false,false)
	assert(not climate.canopy.cabin)
	assert(city.travel(10))
	climate.noctis_mode = 1
	await _at(Vector3(16000,.81,86),true,true)
	await _at(Vector3(16000,.81,69),false,false)
	assert(climate.showers.night.visible and climate.rainfall>.1)
	assert(city.travel(9))
	await _at(Vector3(12022,.81,16),false,false)
	assert(city.line.sky.mode==3)
	print("Spray totals ",climate.spray.totals," cap ",climate.spray.multimesh.instance_count)
	var elapsed: float = climate.state.elapsed
	assert(demo.world.save_world())
	assert(reload_current_scene()==OK)
	for frame in 4: await process_frame
	demo = current_scene
	climate = demo.get_node("Climate")
	assert(climate.noctis_mode==1 and climate.state.preset_for(2)==3)
	assert(is_equal_approx(climate.state.records[2].elapsed,elapsed))
	assert(climate.state.records[1].age>32.)
	print("PASS main -> atlas -> expedition, roofs, eased light, delayed thunder, modes and real save reload")
	# The mixer runs on wall time even with --fixed-fps.
	current_scene.queue_free()
	await process_frame
	OS.delay_msec(125)
	for frame in 4: await process_frame
	quit()

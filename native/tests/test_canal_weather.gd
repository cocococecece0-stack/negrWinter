extends SceneTree
## The real renderer can submit any of these samples, including the first
## synchronous sample and two rapid changes before deferred work can run.
var demo
var city
var climate
var checks := 0

func _initialize():
	call_deferred("_run")

func _same():
	var blocks = city.canal.roofs.blocks
	var sky = demo.weather_environment.environment.sky.sky_material
	var control = city.line.view.trim
	var mode: int = city.line.sky.mode
	assert(control.get_shader_parameter("horizon")==sky.sky_horizon_color)
	assert(control.get_shader_parameter("zenith")==sky.sky_top_color)
	assert(control.get_shader_parameter("night")==(mode==1))
	assert(control.get_shader_parameter("rain")==float(mode==3))
	for material in [blocks.palette.walls,blocks.palette.joinery,city.canal.water,city.line.view.paving,blocks.distance_mat]:
		for key in ["night","rain","horizon","zenith"]:
			assert(material.get_shader_parameter(key)==control.get_shader_parameter(key),key)
	assert(city.tower_material.get_shader_parameter("zenith")==sky.sky_top_color)
	assert(city.basic.get_shader_parameter("rain_wetness")==float(mode==3))
	checks += 1

func _sample(dt:float):
	# A bound Climate observes TimeDirector's ledger. Rendering the same
	# tick many times must not fill the reservoir while the world is paused.
	var previous:float=climate.clock.seconds
	if climate.clock.timeline:
		var tick:int=climate.clock.timeline.tick
		climate.clock.timeline.advance(dt)
		assert(climate.clock.timeline.tick-tick==roundi(dt*60.))
	climate._process(dt)
	assert(climate.clock.seconds>previous)
	_same()

func _run():
	root.disable_3d = true
	demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	climate = demo.get_node("Climate")
	assert(city.travel(9))
	for mode in [2,1,3,0,2,3]:
		city.line.sky.select(mode)
		_same()
		for j in 7:
			await process_frame
			_same()
	if climate.clock.timeline:
		var stationary:float=climate.state.age
		climate._process(.5)
		var aligned:float=climate.state.age
		assert(aligned>=stationary)
		climate._process(.5)
		assert(climate.state.age==aligned)
	for j in 72:
		_sample(.5)
	assert(climate.state.rain_mm_h>26. and climate.wetness>.8)
	var age: float = climate.state.age
	assert(city.travel(8))
	for j in 3: await process_frame
	assert(city.travel(9))
	for j in 3: await process_frame
	_same()
	assert(climate.state.mode==3 and climate.state.age>=age)
	city.line.sky.select(1)
	city.line.sky.select(2)
	_same()
	for j in 44:
		_sample(.25)
	assert(climate.rainfall<.01 and climate.wetness>.5)
	demo.world.rewind_sector()
	for j in 2: await process_frame
	_same()
	assert(city.travel(9))
	city.line.sky.select(3)
	_same()
	assert(city.travel(0))
	print("PASS synchronous weather publications ",checks," including retarget, monsoon, drying, transfer and rewind")
	quit()

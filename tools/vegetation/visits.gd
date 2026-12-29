extends SceneTree
## Use an isolated user directory and --fixed-fps 60 -- --touch.
func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.get_node("MissionHUD").explore()
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
		"xinhai_grid":7,"xinhai_yards":1,"noctis_seals":4,"noctis_streets":7},true)
	var wind = demo.get_node("VegetationWind")
	var weather = demo.get_node("Weather")
	for i in 8:
		assert(city.travel(i))
		for frame in 3: await process_frame
		var verge = city.get_node("MorozovProps")._verge
		assert(verge.trees.size()>0 and verge.sedges.size()>=verge.trees.size()*3)
		assert(not verge.bare.is_empty())
		if i==0:
			# The winter interaction walkthrough passes the fir at z=2.5. Verify
			# all six exposed root positions (both sides), not just mesh presence.
			var toe := 0
			for pose: Transform3D in verge.sedges:
				if absf(pose.origin.z-2.5)<.85 and absf(pose.origin.x)<13.:
					assert(absf(pose.origin.x)>=7.30 and absf(pose.origin.x)<=7.58)
					assert(absf(pose.origin.x)+.68<15.-4.125)
					assert(is_equal_approx(pose.origin.y,-.115))
					toe+=1
			assert(toe==6)
		assert(verge.crown.multimesh.mesh.surface_get_material(1)==verge.grove.multimesh.mesh.surface_get_material(1))
		assert(verge.crown.multimesh.mesh.surface_get_material(0)==verge.skyline.multimesh.mesh.surface_get_material(0))
		assert(verge.twigs.multimesh.mesh.get_surface_count()==1)
		assert(wind.sector==i)
	weather.set_weather(1)
	for frame in 119: await process_frame
	assert(wind.speed<.06)
	weather.set_weather(2)
	for frame in 119: await process_frame
	assert(wind.speed>.95 and wind.snow>.96)
	print("WINTER districts=8 storm=",wind.speed," load=",wind.snow)
	var start: float = wind.clock
	assert(city.travel(8))
	await process_frame
	await process_frame
	var tree = city.chapter.street
	assert(tree.trees.mesh.surface_get_material(1)==tree.branches.mesh.surface_get_material(1))
	assert(tree.gardens.shrub.surface_get_material(0).get_shader_parameter("small_plant"))
	assert(wind.snow==0.)
	city.chapter.set_rain(true,false)
	for frame in 100: await process_frame
	assert(wind.wet>.94 and wind.speed>.61)
	print("AURELIA rain=",wind.wet)
	assert(city.travel(9))
	await process_frame
	await process_frame
	var lock = city.tiles[Vector2i(120,0)]
	assert(lock.get_node("QuayMyrtle").material_override.shader.resource_path.ends_with("myrtle.gdshader"))
	demo.player.position = Vector3(11965,.81,-299)
	city.stream(demo.player.position)
	city.line.sky.select(3)
	for frame in 100: await process_frame
	assert(wind.speed>.8 and wind.wet>.94)
	var tea = city.tiles[Vector2i(120,-3)].get_node("BambooWalk")
	var mat = tea.get_node("BambooGrove").material_override
	assert(mat.get_shader_parameter("flexible") and mat.get_shader_parameter("wet"))
	assert(not tea.get_node("LilyBridges").mesh.surface_get_material(0).get_shader_parameter("flexible"))
	var old: WeakRef = weakref(tea.get_node("Sedge"))
	print("XINHAI rain=",wind.wet," bamboo=",tea.get_node("BambooGrove").multimesh.instance_count)
	assert(city.travel(10))
	await process_frame
	await process_frame
	assert(old.get_ref()==null and wind.wet==0. and wind.snow==0.)
	var patches = city.night_city.find_children("Sedge","MultiMeshInstance3D",true,false)
	assert(patches.size()==3)
	print("NOCTIS cold terraces=",patches.size())
	assert(city.travel(0))
	await process_frame
	await process_frame
	assert(wind.clock>start and wind.sector==0 and wind.trail.size()<4)
	assert(demo.find_children("VegetationWind","",true,false).size()==1)
	for sample in wind.samples: assert(absf(sample.x)<100.)
	var gone := weakref(wind) as WeakRef
	demo.queue_free()
	await process_frame
	await process_frame
	assert(gone.get_ref()==null)
	print("PASS: streamed planting, weather, single controller and departure cleanup")
	quit()

extends "res://native/tests/test_aurelia.gd"
const Canal = preload("res://native/xinhai.gd")
const X := Canal.HUB.x-Chapter.HUB.x

func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send"},true)
	assert(city.travel(9))
	var facades = city.line.view
	for suffix in ["","_n","_arm"]:
		assert(facades.paving.get_shader_parameter("cement"+suffix).get_width()==1024)
		assert(facades.trim.get_shader_parameter("timber"+suffix).get_width()==1024)
	assert(facades.paving.get_shader_parameter("cement")!=city.basic.get_shader_parameter("cement"))
	assert(facades.trim==load("res://native/xinhai_trim.tres"))
	var high: bool = not city.Visual.mobile() and city.Visual.selected()==preload("res://native/quality.gd").ULTRA
	assert(facades.trim.get_shader_parameter("inlay").get_width()==(4096 if high else 1024))
	assert(facades.paving.get_shader_parameter("asphalt")==city.basic.get_shader_parameter("asphalt"))
	for suffix in ["","_n","_arm"]:
		assert(facades.trim.get_shader_parameter("brick"+suffix)==city.masonry.get_shader_parameter("wall"+suffix))
	var roofs = city.canal.roofs
	var rises: PackedVector4Array = city.canal.water.get_shader_parameter("rises")
	var seen := {}
	for dx in range(-2,3):
		var tile = city.tiles[Vector2i(120+dx,0)]
		assert(tile.get_node("LockLights").multimesh==roofs.quay.poles)
		assert(roofs.quay.poles.instance_count==4)
		assert(tile.get_node("TeaBenches").multimesh.instance_count==4)
		assert(tile.get_node("TiedArch").mesh.get_surface_count()==1)
		var count := 0
		for child in tile.get_children():
			if not child.has_meta("plan"): continue
			var plan: int = child.get_meta("plan")
			assert(is_equal_approx(roofs.blocks.rise(plan),rises[dx+4][count]))
			seen[plan] = true
			count += 1
		assert(count==4)
	assert(seen.size()==6)
	# Fixed bridge view, then rotate in place without crossing a tile.
	var row = city.tiles[Vector2i(120,0)].get_node("LockLights")
	assert(roofs.quay.lamp_bounds.size()==4)
	var saved_transform: Transform3D = p.camera.transform
	var saved_aspect: int = p.camera.keep_aspect
	var saved_fov: float = p.camera.fov
	p.camera.keep_aspect = Camera3D.KEEP_WIDTH
	p.camera.fov = 100.
	p.camera.global_position = Canal.HUB+Vector3(0,2,3)
	p.camera.look_at(Canal.HUB+Vector3(0,4,20))
	facades.update(city.line,p.camera)
	assert(not row.visible)
	p.camera.look_at(Canal.HUB+Vector3(17,2,10.2))
	facades.update(city.line,p.camera)
	assert(row.visible and row.multimesh==roofs.quay.poles)
	p.camera.transform = saved_transform
	p.camera.keep_aspect = saved_aspect
	p.camera.fov = saved_fov
	p.position = Canal.HUB+Vector3(-45,1,20)
	await walk(X-29,20)
	assert(p.position.y>4.2 and p.is_on_floor())
	await walk(X-44,20)
	assert(p.position.y<1.1 and p.is_on_floor())
	var transit = demo.transit
	for mode in [1,2,3,0]:
		transit.toggle()
		await process_frame
		await process_frame
		transit.handle(transit.local_stops[4].get_global_rect().get_center())
		assert(not transit.opened and city.line.sky.mode==mode)
		assert(city.canal.water.get_shader_parameter("night")== (mode==1))
		assert(city.tower_material.get_shader_parameter("after_dark")== (mode==1))
		assert(roofs.blocks.distance_mat.get_shader_parameter("night")== (mode==1))
		assert(city.canal.water.get_shader_parameter("rain")==float(mode==3))
		if mode==3:
			await process_frame
			var sky = city.line.sky
			assert(sky.rain.emitting)
			assert(sky.streaks.get_shader_parameter("train_z")==32.)
			assert(sky.streaks.get_shader_parameter("boat")==Vector2(12026.,7.))
		var air: Environment = demo.weather_environment.environment
		assert(air.fog_mode==Environment.FOG_MODE_DEPTH)
		assert(air.fog_depth_begin>=21. and air.fog_depth_end>=227.)
		assert(air.fog_depth_curve>1. and air.fog_density<=.72+1e-5)
	var view = city.line.view
	p.position = Canal.HUB+Vector3(26,1,27)
	p.camera.look_at(Canal.HUB+Vector3(26,2,36))
	view.update(city.line,p.camera)
	assert(view.interior and view.skyline.multimesh.visible_instance_count==0)
	p.camera.look_at(Canal.HUB+Vector3(26,2,15))
	view.update(city.line,p.camera)
	assert(not view.interior and view.skyline.multimesh.visible_instance_count>0)
	p.camera.rotation = Vector3.ZERO
	assert(city.line.car.has_node("ExpressCabin"))
	assert(city.canal.port(city).boat.has_node("RiverCabin"))
	assert(city.canal.port(city).has_node("Exhibit"))
	var wing: Mesh = city.tiles[city.center].get_node("WingStation").mesh
	for stop in [-3,0,3]:
		city.stream(Canal.HUB+Vector3(0,1,stop*100))
		var tile = city.tiles[city.center]
		assert(tile.has_node("WingStation"))
		if stop==0: assert(tile.get_node("WingStation").mesh==wing)
		if stop<0: assert(tile.has_node("CloudPagoda") and tile.has_node("BambooWalk"))
		if stop>0: assert(tile.has_node("DockCrane") and tile.has_node("GantryWalk"))
		assert(city.tiles.size()==25)
	city.line.set_sky(3)
	assert(city.travel(0))
	assert(is_zero_approx(city.basic.get_shader_parameter("rain_wetness")))
	assert(not city.tower_material.get_shader_parameter("canal_city"))
	assert(demo.get_node("Snowfall").visible)
	assert(roofs.stations.is_empty())
	assert(roofs.blocks.modules.is_empty() and not roofs.quay.bench)
	clear_slot()
	print("PASS: Xinhai roof plans, reflected profiles, tea promenade climb, sky cycle, terminals and cache teardown")
	quit()

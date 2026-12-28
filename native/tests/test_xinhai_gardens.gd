extends "res://native/tests/test_aurelia.gd"
const HOME := Vector3(12000,0,-300)
const CELL := Vector2i(120,-3)
const X := HOME.x-Chapter.HUB.x

func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"xinhai_yards":1},true)
	assert(city.travel(9))
	var yard = city.line.yards[0]
	var garden = yard.get_node("Gardens")
	assert(not city.line.yards[1].has_node("Gardens"))
	assert(yard.running and yard.workers.size()==2 and not garden.tower)
	p.position = HOME+Vector3(-35,.81,1)
	city.stream(p.position)
	var cell = city.tiles[CELL]
	var shapes: PackedInt32Array = cell.get_shape_owners()
	var original: PackedFloat32Array = cell.get_meta("distant_street").duplicate()
	var start: float = yard.machine.position.x
	for i in 8: await physics_frame
	assert(cell.get_shape_owners()==shapes)
	assert(cell.get_meta("distant_street")==original)
	assert(cell.get_node("CanalStreet").multimesh.instance_count==original.size()/20-100)
	assert(cell.get_node("CloudPagoda").mesh==garden.tower)
	assert(garden.tower.get_aabb().position.y>11.31)
	assert(cell.get_node("BambooWalk").get_node("TeaDrawers").multimesh.instance_count==2)
	var caps: MultiMesh = cell.get_node("BambooWalk/LotusCaps").multimesh
	assert(caps.instance_count==32 and caps.mesh.get_surface_count()==1)
	assert(is_equal_approx(caps.mesh.get_aabb().size.y,.218))
	var metal: StandardMaterial3D = caps.mesh.surface_get_material(0)
	assert(metal.normal_enabled and metal.ao_enabled and metal.albedo_texture.get_width()==512)
	assert(cell.get_node("BambooWalk").get_node("LilyBridges").mesh==garden.court)
	assert(cell.get_node("IrrigationBeds").mesh==garden.nursery)
	var high: bool = not city.Visual.mobile() and city.Visual.selected()==preload("res://native/quality.gd").ULTRA
	assert(garden.finish.get_shader_parameter("filigree").get_width()==(4096 if high else 1024))
	for mesh in [garden.tower,garden.pavilion,garden.court,garden.nursery]:
		assert(mesh.get_surface_count()==1 and mesh.surface_get_array_index_len(0)<3*26000)
		assert(mesh.surface_get_material(0)==garden.finish)
	assert(absf(start-yard.machine.position.x)>.05)
	for mode in [1,3,2,0]:
		city.line.set_sky(mode)
		await process_frame
		await process_frame
		assert(garden.finish.get_shader_parameter("wet")== (mode==3))
		assert(garden.finish.get_shader_parameter("night")== (mode==1))
		assert(garden.lights[0].visible== (mode==1 or mode==0))
		if mode==3 and RenderingServer.get_current_rendering_method()!="gl_compatibility":
			assert(city.line.sky.rain.process_material==garden.sheltered)
			assert(garden.sheltered!=garden.rain_source)
		if mode==2 and garden.rain_source:
			assert(city.line.sky.rain.process_material==garden.rain_source)
	# Cross two complete pairs of plank walks in both directions.
	for dx: float in [-29.,-17.]:
		await walk(X+dx,-299.)
		await walk(X+dx,-289.)
		await walk(X+dx,-311.)
		await walk(X+dx,-299.)
		assert(p.is_on_floor())
	await walk(X-4.,-299.)
	var remember: Mesh = garden.tower
	p.position = HOME+Vector3(0,.81,600)
	city.stream(p.position)
	await process_frame
	await process_frame
	assert(city.tiles[city.center].has_node("DockCrane") and not city.tiles.has(CELL))
	p.position = HOME+Vector3(24,.81,0)
	city.stream(p.position)
	await process_frame
	await process_frame
	assert(city.tiles[CELL].get_node("CloudPagoda").mesh==remember)
	assert(yard.running and yard.near(yard.to_local(p.global_position)))
	assert(demo.world.progress["xinhai_yards"]==1)
	assert(city.travel(0))
	await process_frame
	await process_frame
	assert(not is_instance_valid(garden))
	clear_slot()
	print("PASS: Xinhai Gardens clearance, bridges, sky, irrigation, near and far batches, streaming and exit")
	quit()

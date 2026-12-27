extends "res://native/tests/test_aurelia.gd"
const Canal = preload("res://native/xinhai.gd")
const ORIGIN := Vector2i(120,0)
const X := Canal.HUB.x-Chapter.HUB.x

func _run():
	clear_slot()
	enter()
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"rewind"},true)
	assert(city.travel(9))
	var tile = city.tiles[ORIGIN]
	var view = city.line.view
	var high: bool = not city.Visual.mobile() and city.Visual.selected()==2
	for uniform_name in ["rooms","formwork"]:
		assert(view.trim.get_shader_parameter(uniform_name).get_width()==(4096 if high else 1024))
	assert(tile.has_node("LockIronwork") and tile.has_node("QuayCanopy") and tile.has_node("QuayCafe"))
	assert(tile.get_node("QuayCanopy").multimesh.instance_count==10)
	assert(tile.get_node("QuayCafe").multimesh.instance_count==5)
	assert(tile.get_node("Port").boat.has_node("Launch"))
	var parts: Array = tile.get_meta("bund")
	assert(parts.size()==5)
	var saved: Mesh = parts[1].mesh
	for lot in parts:
		assert(lot.mesh.get_surface_count()==1)
		assert(lot.mesh.surface_get_material(0)==view.trim)
		if lot.has_meta("plan"):
			var bounds: AABB = lot.mesh.get_aabb()
			assert(bounds.size.x>26. and bounds.size.z>20.)
			var port: bool = lot.position.x>0. and lot.position.z>0.
			assert(lot.has_node("Arcade")!=port)
			assert(lot.has_node("Front") and lot.has_node("Roof"))
			assert(lot.get_meta("walls").size()==3)
			var meshes := [lot.mesh]
			for part in lot.get_children():
				if part.name=="Silhouette": continue
				assert(part.mesh.surface_get_material(0)==view.trim)
				meshes.append(part.mesh)
			if port:
				for mesh in meshes:
					for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
						assert(absf(v.x)>=12.99 or v.y>=5.89)
			var surface = lot.get_node("Front").mesh.surface_get_arrays(0)
			var idx: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
			for k in range(0,idx.size(),3):
				var a: Vector3 = surface[Mesh.ARRAY_VERTEX][idx[k]]
				var b: Vector3 = surface[Mesh.ARRAY_VERTEX][idx[k+1]]
				var c: Vector3 = surface[Mesh.ARRAY_VERTEX][idx[k+2]]
				assert(a!=b and b!=c and a!=c)
	var steel = parts[0]
	assert(steel.get_child_count()==14)
	assert(steel.get_child(1).mesh==steel.get_child(4).mesh)
	assert(steel.get_child(2).mesh==steel.get_child(5).mesh)
	for cell in city.tiles:
		if cell!=ORIGIN: assert(not city.tiles[cell].has_meta("bund"))
	var planes: Array[Plane] = [Plane(Vector3.RIGHT,Canal.HUB.x)]
	preload("res://native/xinhai_view.gd")._cafe(tile,planes,Canal.HUB)
	for batch in tile.get_meta("cafe_batches"):
		assert(batch[0].visible_instance_count==3)
	planes[0] = Plane(Vector3.LEFT,-Canal.HUB.x)
	preload("res://native/xinhai_view.gd")._cafe(tile,planes,Canal.HUB)
	for batch in tile.get_meta("cafe_batches"):
		assert(batch[0].visible_instance_count==2)
	planes.clear()
	preload("res://native/xinhai_view.gd")._cafe(tile,planes,Canal.HUB)
	for batch in tile.get_meta("cafe_batches"):
		assert(batch[0].visible_instance_count==5)
	var cam: Camera3D = p.camera
	var original := cam.transform
	for distance in [42.,137.,134.,142.,44.]:
		cam.global_position = Canal.HUB+Vector3(-distance,1.56,-12)
		cam.look_at(Canal.HUB+Vector3(-22,5,-25))
		view.update(city.line,cam)
		for item in parts: assert(item.visible==(distance<=135.))
		assert(tile.get_node("CanalTowers").cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		assert(tile.get_node("CanalStreet").visible==(distance<=135.))
	# Circle one building and pass both sides of each visibility plane.
	var first_lot = parts[1]
	for x in [-14.,-12.2,-11.9,0.,11.9,12.2,14.]:
		for z in [-11.,-8.8,11.]:
			cam.global_position = first_lot.to_global(Vector3(x,10,z))
			cam.look_at(first_lot.global_position)
			view.update(city.line,cam)
			assert(first_lot.get_node("West").visible==(x< -12.))
			assert(first_lot.get_node("East").visible==(x>12.))
			assert(first_lot.get_node("Rear").visible==(z< -9.))
			assert(first_lot.get_node("Front").visible and first_lot.get_node("Arcade").visible)
	city.line.set_sky(1)
	view.update(city.line,cam)
	for light in tile.get_meta("market_lamps"): assert(light.visible)
	city.line.set_sky(0)
	view.update(city.line,cam)
	for light in tile.get_meta("market_lamps"): assert(not light.visible)
	cam.transform = original
	p.position = Canal.HUB+Vector3(-43,1,-14)
	await walk(X-10,-14)
	assert(p.is_on_floor())
	await walk(X-10,-17)
	await walk(X-43,-17)
	assert(p.is_on_floor())
	city.stream(Canal.HUB+Vector3(0,1,300))
	assert(not city.tiles.has(ORIGIN))
	city.stream(Canal.HUB)
	assert(city.tiles[ORIGIN].get_meta("bund")[1].mesh==saved)
	assert(city.travel(0))
	assert(city.canal.roofs.blocks.modules.is_empty())
	clear_slot()
	print("PASS: lock storefronts, canopy, ferry, two promenades, HLOD boundaries and cell reuse")
	quit()

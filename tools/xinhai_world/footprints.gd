extends SceneTree
## Measure the existing static world, including all manually owned post shapes.
## Visit all 35 playable cells. Do not count off-map neighbours or queued tiles.
func _initialize():
	call_deferred("_run")

func _run():
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	var city = demo.districts
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	assert(city.travel(9))
	demo.player.set_physics_process(false)
	var inspect := "--check-assets" in OS.get_cmdline_user_args()
	if inspect:
		assert(DisplayServer.get_name()!="headless","Provide a renderer with MultiMesh data")
		_check_car(city.line.car)
	var surfaces := PackedStringArray()
	var shops := 0
	var floors := 0
	var stops := 0
	for z in range(-3,4):
		demo.player.position = Vector3(12000,.81,100*z)
		city.stream(demo.player.position)
		await process_frame
		await process_frame
		for x in range(118,123):
			var key := Vector2i(x,z)
			var tile: StaticBody3D = city.tiles[key]
			var port = tile.get_node_or_null("Port")
			if port:
				assert(port.walkers.size()==2 and port.machine and port.display)
				floors += 1
				if inspect: _check_hall(port)
			if tile.has_node("WingStation"):
				stops += 1
				if inspect:
					var wing := tile.get_node("WingStation")
					_check_batch(wing,"Dials",2)
					_check_batch(wing,"PierLights",4)
					_check_batch(wing,"BronzeFrames",2)
					_check_batch(wing,"GlassPanels",2)
					assert(wing.get_node("GlassPanels").material_override==city.line.get_node("WorldAssets").glass)
			if inspect and key==Vector2i(120,-3):
				var court := tile.get_node("BambooWalk")
				for batch in [["CarvedPosts",12],["Openwork",18],["SilkPendants",16],["TeaCounter",1],
						["Trays",3],["TeaPots",3],["TeaCaddies",14],["LacquerCaddies",6]]:
					_check_batch(court,batch[0],batch[1])
			if not tile.has_meta("bund"):
				for part in tile.get_children():
					if not part.has_meta("plan"): continue
					if port and part.position.x>0. and part.position.z*port.bank>0.: continue
					shops += 1
			for owner in tile.get_shape_owners():
				var at := tile.shape_owner_get_transform(owner)
				for n in tile.shape_owner_get_shape_count(owner):
					var shape := tile.shape_owner_get_shape(owner,n) as BoxShape3D
					assert(shape)
					surfaces.append(str(key,at,shape.size,tile.is_shape_owner_disabled(owner)))
	surfaces.sort()
	var digest := ("\n".join(surfaces)).sha256_text()
	print("STATIC BOXES ",surfaces.size()," ",digest)
	# Sorted local transforms, dimensions and disabled flags in PR #50, Godot 4.7.2.
	assert(surfaces.size()==1618)
	assert(digest=="08c91a963a1a6f85c7e49fa18b4245ba7ecfcf31fc27a8cfe34ea96918128f0a")
	print("SITES ",shops," regular shopfronts, ",floors," halls, ",stops," express stops")
	assert(shops==133 and floors==4 and stops==3)
	if inspect:
		var prior = city.line.get_node("WorldAssets").finish
		assert(city.travel(9))
		await process_frame
		await process_frame
		assert(city.line.get_node("WorldAssets").finish==prior)
		city.line.set_sky(1)
		await process_frame
		await process_frame
		assert(prior.get_shader_parameter("night"))
	assert(city.travel(0))
	await process_frame
	await process_frame
	print("PASS: Xinhai footprints")
	quit()

func _check_hall(port):
	var room = port.get_node("Exhibit")
	var top := "MarbleLid" if port.index==1 else "ExhibitionCase"
	assert(room.get_node(top).multimesh.instance_count==6)
	var total := 0
	for item in room.get_children():
		if not item.has_node("Near"): continue
		assert(item.multimesh.instance_count==item.get_node("Near").multimesh.instance_count)
		assert(item.get_node("Near").visibility_parent==NodePath(".."))
		assert(item.material_override==port.city.line.get_node("WorldAssets").finish)
		total += item.multimesh.instance_count
	assert(total==30)
	for part in port.get_children():
		if not part is MultiMeshInstance3D or part.material_override!=port.city.basic: continue
		var mm: MultiMesh = part.multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			assert(not (absf(t.origin.x)==8. and t.origin.y<.9 and t.basis.x.x>=4.))

func _check_batch(parent: Node, label: String, count: int):
	var batch := parent.get_node(label) as MultiMeshInstance3D
	var near := batch.get_node("Near") as MultiMeshInstance3D
	assert(batch.multimesh.instance_count==count and near.multimesh.instance_count==count)
	assert(batch.multimesh.mesh!=near.multimesh.mesh)
	assert(batch.multimesh.mesh.surface_get_array_index_len(0)<near.multimesh.mesh.surface_get_array_index_len(0))
	assert(batch.visibility_range_begin>0. and batch.visibility_range_end>batch.visibility_range_begin)
	assert(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(near.visibility_parent==NodePath("..") and near.material_override==batch.material_override)

func _check_car(car):
	var cabin = car.get_node("ExpressCabin")
	_check_batch(cabin,"Handles",16)
	_check_batch(cabin,"Benches",4)
	_check_batch(cabin,"Rails",2)
	for part in car.get_children():
		if not part is MultiMeshInstance3D: continue
		var mm: MultiMesh = part.multimesh
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			assert(not (is_equal_approx(absf(t.origin.x),1.13) and is_equal_approx(t.origin.y,.28)))

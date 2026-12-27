extends "res://native/tests/test_aurelia.gd"

func map_rain():
	tap("SKY")
	await process_frame
	await process_frame
	assert(demo.transit.opened)
	var event := InputEventScreenTouch.new()
	event.pressed = true
	event.index = 8
	event.position = demo.transit.local_stops[5].get_global_rect().get_center()
	touch.handle_touch(event)
	assert(not demo.transit.opened)

func _run():
	clear_slot()
	enter()
	var chapter = city.chapter
	assert(chapter.venue_meshes.has(1) and not chapter.venue_meshes[1].is_empty())
	var seating: MultiMesh = chapter.venue_meshes[1][0]
	assert(seating.instance_count==6 and chapter.floors.size()==4)
	for mat in chapter.floors:
		for slot in ["stone","stone_n","stone_arm"]:
			assert(mat.get_shader_parameter(slot)==chapter.floors[0].get_shader_parameter(slot))
	await map_rain()
	assert(chapter.raining)
	await map_rain()
	assert(not chapter.raining)
	for i in 4:
		chapter.visit(i)
		var room = chapter.nearby_venue()
		assert(room and room.district==i and room.lit and room.aperture==0.)
		assert(is_equal_approx(city.masonry.get_shader_parameter("plate_m"),1.5))
		var floors := 0
		for part in room.get_children():
			if not part is MeshInstance3D or not part.material_override is ShaderMaterial: continue
			var mat: ShaderMaterial = part.material_override
			if mat.shader!=preload("res://native/aurelia_floor.gdshader"): continue
			for channel in ["stone","stone_n","stone_arm"]:
				assert(mat.get_shader_parameter(channel).get_width()==1024)
			floors += 1
		assert(floors==1)
		if i==1: assert(room.placements.is_empty() and chapter.venue_meshes[1][0]==seating)
		var origin: Vector3 = room.global_position-Chapter.HUB
		var x := origin.x
		var z := origin.z
		assert(room.control(room.to_global(Vector3(2.65,1.,room.front-.55)))==-1)
		# Walk from each transit stop rather than spawning inside the room.
		if i==0: await walk(0,0)
		await walk(x,z-29.)
		await walk(x,z+room.front)
		assert(room.aperture>.99)
		if i in [1,2]:
			assert(room.placements.is_empty())
			var batches: Array = chapter.venue_meshes[i]
			assert(batches.size()==(3 if i==1 else 1))
			for group in batches: assert(group.instance_count==6)
		for tick in 30: await physics_frame
		assert(room.aperture==1.)
		await walk(x,z+room.front+1.55)
		await walk(x+2.65,z+room.front+1.55)
		assert(room.control(p.global_position)==0)
		assert(chapter.status().contains("свет"))
		tap("USE")
		assert(not room.lit and not room.lamps[0].visible)
		await walk(x,z+room.front+1.55)
		await walk(x,z+1.)
		for tick in 25: await physics_frame
		assert(room.aperture==0. and p.is_on_floor())
		assert(room.control(p.global_position)==1)
		var before: String = room.display.text
		touch.set_enabled(false)
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.pressed = true
		p._unhandled_input(key)
		touch.set_enabled(true)
		await physics_frame
		await physics_frame
		assert(room.mode==1 and room.display.text!=before)
		match i:
			0: assert(room.display.text.contains(city.NOTES[1]))
			1:
				assert(room.feature.playing and room.feature.stream.loop_end==32000)
				tap("USE")
				assert(room.mode==2)
			2: assert(room.feature.emitting)
			3:
				assert(chapter.raining)
				await map_rain()
				for tick in 3: await physics_frame
				assert(not chapter.raining and room.mode==0)
				tap("USE")
				assert(chapter.raining)
		await walk(x,z+room.front-5.)
		assert(p.is_on_floor())
		print("Venue round trip ",i)
	# The weather station is four tiles away, outside the garden stream window.
	var spray = chapter.fountain_spray
	var drop = chapter.fountain_drop
	assert(spray and drop)
	chapter.visit(2)
	await physics_frame
	var fountain = chapter.nearby_venue().feature
	assert(fountain.process_material == spray and fountain.draw_pass_1 == drop)
	assert(not fountain.emitting)
	assert(city.travel(0))
	assert(demo.get_node("Snowfall").visible)
	enter()
	chapter = city.chapter
	assert(chapter.raining)
	for i in 4:
		chapter.visit(i)
		await physics_frame
		var room = chapter.nearby_venue()
		assert(not room.lit and room.mode==(2 if i==1 else 1))
		assert(not room.lamps[1].visible)
	clear_slot()
	print("PASS: four public interiors, doors, light switches, touch and keyboard, weather map, persistence")
	quit()

extends "res://native/tests/test_aurelia.gd"
const Canal = preload("res://native/xinhai.gd")

func select_port(i: int):
	demo.transit.toggle()
	await process_frame
	await process_frame
	assert(demo.transit.opened and demo.transit.local_row.visible)
	assert(demo.transit.local_stops[4].visible and demo.transit.local_stops[4].text.contains("Погода"))
	if i%2:
		var key := InputEventKey.new()
		key.keycode = KEY_F2 if i==1 else KEY_F4
		key.pressed = true
		demo.transit._input(key)
	else:
		demo.transit.handle(demo.transit.local_stops[i].get_global_rect().get_center())
	assert(not demo.transit.opened)
	await physics_frame

func _run():
	clear_slot()
	enter()
	demo.world.progress["aurelia_stage"] = 3
	demo.world.progress["aurelia_ending"] = "rewind"
	assert(city.travel(9))
	for i in 4:
		await select_port(i)
		var room = city.canal.port(city)
		assert(room and room.index==i and not room.powered)
		var front = room.get_node("FerryScreens")
		assert(front.mesh==city.canal.roofs.landing)
		assert(front.has_node("CarvedFrame")== (i==1))
		if i==1:
			assert(front.visibility_range_begin==44.)
			for leaf in ["Peacock_a","Peacock_b"]:
				var panels = front.get_node(leaf)
				assert(panels.multimesh.instance_count==10)
				assert(panels.visibility_parent==NodePath(".."))
				assert(panels.material_override.normal_texture.get_width()==1024)
				assert(panels.material_override.orm_texture.get_width()==1024)
				# The headless renderer does not return MultiMesh transforms.
				var model: Mesh = panels.multimesh.mesh
				var layout = preload("res://native/xinhai_lantern_hall.gd")
				for pose in layout.panel_poses(model,leaf.right(1)):
					var extent: AABB = pose*model.get_aabb()
					assert(absf(extent.get_center().x)-extent.size.x*.5>2.)
		var counters = room.get_node("Exhibit").find_children("CarvedBase*","MultiMeshInstance3D",false,false)
		assert(counters.size()==(6 if i==1 else 0))
		for base in counters:
			assert(base.multimesh.instance_count==4)
			assert(base.multimesh.mesh.surface_get_array_index_len(0)<=7350)
			assert(base.material_override.orm_texture.get_width()==1024)
			assert(base.material_override.normal_enabled and base.visibility_range_end<=36.)
			assert(base.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var x: float = room.global_position.x-Chapter.HUB.x
		var side: float = room.bank
		var first: float = room.strides[0]
		await walk(x,side*32.6)
		assert(room.strides[0]>first and room.walkers.size()==2)
		assert(room.nearby(p)==1 and p.is_on_floor())
		if i%2: assert(p.interact_aimed())
		else: tap("USE")
		assert(room.powered and city.canal.enabled(i))
		var start: Transform3D = room.machine.transform
		for tick in 20: await physics_frame
		assert(not start.is_equal_approx(room.machine.transform))
		await walk(x,side*12.)
		assert(room.nearby(p)==0)
		tap("USE")
		assert(city.canal.riding and not p.is_physics_processing())
		demo.transit.toggle()
		assert(not demo.transit.opened and not city.travel(8))
		for tick in 145: await physics_frame
		assert(absf(p.position.z)<.35 and room.moving)
		for tick in 165: await physics_frame
		assert(not city.canal.riding and p.is_on_floor() and p.is_physics_processing())
		assert(absf(p.position.z+side*12.)<.15)
		assert(p.interact_aimed())
		for tick in 310: await physics_frame
		assert(p.is_on_floor() and absf(p.position.z-side*12.)<.15)
		if i==1:
			await select_port(i)
			p.position.z = -side*12.
			await physics_frame
			assert(p.interact_aimed() and room.moving and not room.aboard)
			for tick in 300: await physics_frame
			assert(not room.moving and room.from_side==-side)
	assert(city.canal.mask==15 and city.canal.step==0)
	enter()
	assert(city.travel(9) and city.canal.mask==15)
	for i in 4:
		await select_port(i)
		var room = city.canal.port(city)
		assert(room.powered)
		await walk(room.global_position.x-Chapter.HUB.x,room.bank*32.6)
		assert(p.interact_aimed() and not room.powered)
	assert(city.canal.mask==0)
	assert(city.travel(8) and city.chapter.ending=="rewind")
	demo.transit.toggle()
	assert(demo.transit.local_stops[5].visible)
	demo.transit.toggle()
	assert(city.travel(0))
	clear_slot()
	print("PASS: four halls, persisted machines, ferry calls, eight crossings, transit locks, walkers and city return")
	quit()

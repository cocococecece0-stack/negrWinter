extends "res://native/tests/test_aurelia.gd"
const Canal = preload("res://native/xinhai.gd")
const X := Canal.HUB.x-Chapter.HUB.x

func check_shadow(node: MeshInstance3D):
	var proxy := node.get_node("Silhouette") as MeshInstance3D
	assert(node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	assert(proxy.mesh.surface_get_array_index_len(0)*5<node.mesh.surface_get_array_index_len(0))

func open_city():
	enter()
	demo.world.progress["aurelia_stage"] = 3
	demo.world.progress["aurelia_ending"] = "send"
	assert(city.travel(9))
	var gate = city.tiles[city.center].get_node("MoonGates")
	check_shadow(gate)
	assert(gate.mesh==city.canal.roofs.gates and gate.mesh.get_surface_count()==1)
	assert(gate.mesh.surface_get_array_index_len(0)<3*8200)
	assert(city.basic.get_shader_parameter("canal"))
	var air: Environment = demo.weather_environment.environment
	assert(air.fog_mode==Environment.FOG_MODE_DEPTH)
	assert(air.fog_depth_begin>=21. and air.fog_depth_end>=227.)
	assert(air.fog_depth_curve>1. and air.fog_density<=.72+1e-5)
	assert(city.tiles[city.center+Vector2i.RIGHT].get_node("MoonGates").mesh==gate.mesh)
	assert(city.canal.port(city).get_node("FerryScreens").mesh==city.canal.roofs.landing)
	assert(city.tower_material.get_shader_parameter("canal_city"))
	assert(is_zero_approx(city.basic.get_shader_parameter("frost")))
	var heights: PackedVector4Array = city.canal.water.get_shader_parameter("heights")
	assert(heights.size()==9)
	for cell in range(-4,5):
		var gen := RandomNumberGenerator.new()
		gen.seed = 8831 + (120+cell)*997
		for j in 4:
			assert(is_equal_approx(heights[cell+4][j],gen.randi_range(8,26)*3.15))
	demo.transit.toggle()
	await process_frame
	await process_frame
	var express = demo.transit.local_stops[5]
	assert(express.visible)
	demo.transit.handle(express.get_global_rect().get_center())
	await physics_frame
	assert(not demo.transit.opened and absf(p.position.z-35.)<.1)

func ride(id: int):
	var line = city.line
	var start: float = p.position.z
	tap("USE")
	assert(city.canal.riding and line.aboard and line.destination==id)
	demo.transit.toggle()
	assert(not demo.transit.opened and not city.travel(0))
	for tick in 300: await physics_frame
	assert(line.passenger.position.x<0.)
	assert(line.passenger.sit_fraction==1. and line.passenger.position.z< -1.5)
	assert(absf(line.passenger.position.y+.454*line.passenger.scale.y-.56)<.001)
	assert(p.position.y>8. and absf(p.position.z-start)>100.)
	assert(city.tiles.size()==25)
	for tick in 325: await physics_frame
	assert(not line.moving() and not city.canal.riding and line.station==id)
	assert(p.is_on_floor() and p.is_physics_processing())
	assert(absf(p.position.z-line.STOPS[id])<.15)
	assert(line.passenger.position.x>3.)

func yard_visit(index: int, z: float):
	var yard = city.line.yards[index]
	await walk(X+24,z)
	assert(city.status().contains(yard.title))
	tap("USE")
	assert(yard.running)
	var start: float = yard.machine.position.x
	for tick in 30: await physics_frame
	assert(absf(yard.machine.position.x-start)>.2)
	assert(p.interact_aimed() and not yard.running)
	tap("USE")
	assert(yard.running)
	await walk(X+4.6,z)

const Night = preload("res://native/noctis.gd")
const NX := Night.HUB.x-Chapter.HUB.x

func belfry_route():
	demo.transit.toggle()
	await process_frame
	await process_frame
	var button = demo.transit.local_stops[1]
	assert(button.is_visible_in_tree())
	demo.transit.handle(button.get_global_rect().get_center())
	var night = city.night_city
	var tower = night.tower
	assert(night.court==1 and tower.bits==0)
	await walk(NX+100,21.5)
	await walk(NX+146,21.5)
	assert(city.status().contains("32"))
	tap("USE")
	assert(tower.riding and not city.travel(9))
	demo.transit.toggle()
	assert(not demo.transit.opened)
	for tick in 180: await physics_frame
	assert(p.position.y>14. and p.position.y<19.)
	for tick in 200: await physics_frame
	assert(not tower.riding and p.position.y>32. and p.is_on_floor())
	await walk(NX+146,15)
	await walk(NX+150,15)
	await walk(NX+150,-42.5)
	tap("USE")
	assert(tower.bits==1)
	await walk(NX+146,-42.5)
	await walk(NX+146,-50)
	await walk(NX+150,-52.5)
	assert(p.interact_aimed() and p.position.z<0.)
	await walk(NX+146,-50)
	await walk(NX+146,-42.5)
	await walk(NX+150,-42.5)
	await walk(NX+150,15)
	await walk(NX+146,15)
	await walk(NX+146,28)
	await walk(NX+150,28)
	await walk(NX+150,85.5)
	assert(p.interact_aimed() and tower.dial==1)
	tap("USE")
	assert(tower.bits==3)
	await walk(NX+154,85.5)
	await walk(NX+154,93)
	await walk(NX+150,95.5)
	assert(p.interact_aimed() and p.position.z<0.)
	await walk(NX+150,-52.5)
	tap("USE")
	assert(p.position.z>80.)
	await walk(NX+154,92.5)
	await walk(NX+154,85.5)
	await walk(NX+150,85.5)
	await walk(NX+150,28)
	await walk(NX+158,28)
	await walk(NX+158,21.5)
	tap("USE")
	assert(tower.bits==7 and tower.swing>0.)
	await walk(NX+158,28)
	await walk(NX+142,28)
	await walk(NX+142,21.5)
	assert(tower.roof_open() and p.interact_aimed() and p.position.y>64.)
	var angle: float = tower.skyline.rotation.y
	await walk(NX+150,15.5)
	assert(p.is_on_floor() and not is_equal_approx(angle,tower.skyline.rotation.y))
	tap("USE")
	assert(tower.bits==15)
	await walk(NX+150,30.5)
	assert(is_zero_approx(tower.skyline.rotation.y))
	assert(p.interact_aimed() and p.position.y<34.)
	await walk(NX+146,25.5)
	await walk(NX+146,21.5)
	assert(p.interact_aimed() and tower.riding)
	for tick in 380: await physics_frame
	assert(not tower.riding and p.position.y<2. and p.is_on_floor())
	await walk(NX+100,21.5)
	enter()
	assert(city.travel(10) and city.night_city.progress==4)
	city.night_city.visit(1)
	assert(city.night_city.tower.bits==15)
	print("PASS: Noctis belfry, three decks, mirrored gates, bell, crown and independent save")

func lower_route():
	var night = city.night_city
	var streets = night.streets
	assert(streets.actors.size()==6 and streets.bits==0)
	for i in 3:
		night.visit(i)
		var x := NX+100.*i
		await walk(x+9,33)
		await walk(x+9,70)
		await walk(x,70)
		await walk(x,88)
		assert(city.status().contains(streets.JOBS[i]))
		tap("USE")
		assert(streets.bits==(1<<(i+1))-1)
		for k in 2:
			assert(streets.bridges[k].visible==(k<i))
			assert(streets.barriers[k*2].collision_layer==(0 if k<i else 1))
		if i==0:
			# Follow the walking keeper using ordinary movement until in conversation range.
			var keeper = streets.actors[0]
			for tick in 240:
				var gap: Vector3 = keeper.global_position-p.global_position
				gap.y = 0.
				if gap.length()<1.1: break
				var heading: Vector3 = p.global_basis.inverse()*gap.normalized()
				p.touch_move = Vector2(heading.x,heading.z)
				await physics_frame
			p.touch_move = Vector2.ZERO
			tap("USE")
			assert(streets.speaker==0 and city.status().contains("Фонарщица"))
			var start: Vector3 = keeper.position
			for tick in 25: await physics_frame
			assert(keeper.position==start)
		if i==2:
			assert(p.interact_aimed() and streets.delivery==1)
			assert(p.interact_aimed() and streets.delivery==1)
		await walk(x,70)
	for i in [1,0,1,2]:
		await walk(NX+100.*i,70)
		assert(p.is_on_floor() and night.court==i)
		if streets.delivery<3:
			await walk(NX+100.*i,88)
			tap("USE")
			assert(streets.delivery==3-i)
			await walk(NX+100.*i,70)
	assert(streets.lanterns.visible)
	await walk(NX+209,70)
	await walk(NX+209,33)
	assert(night.progress==4 and night.tower.bits==15)
	enter()
	assert(city.travel(10))
	var restored = city.night_city.streets
	assert(restored.delivery==3 and restored.lanterns.visible)
	assert(restored.bits==7 and restored.bridges[0].visible and restored.bridges[1].visible)
	print("PASS: Noctis lower workshops, conversation, delivery, cross-court bridges and resume")

func noctis_route():
	var weather = demo.world.progress.get("weather")
	demo.transit.toggle()
	await process_frame
	await process_frame
	var entry = demo.transit.entries[10]
	assert(entry.is_visible_in_tree())
	demo.transit.handle(entry.get_global_rect().get_center())
	assert(city.night_city and not city.line and not city.xinhai)
	assert(not city.basic.get_shader_parameter("canal"))
	assert(city.basic.get_shader_parameter("obsidian"))
	assert(city.fronts.cache.is_empty() and city.fronts.roofs.is_empty())
	assert(not city.canal.roofs.gates and not city.canal.roofs.landing)
	for part in ["CourtArcades","HangingCitadel","LanternHall"]:
		var meshes = city.night_city.find_children(part,"MeshInstance3D",true,false)
		assert(meshes.size()==3)
		for node in meshes:
			# The skyline stays visible up to the camera clip, even from upper bridges.
			assert(node.mesh.get_surface_count()==1)
			assert(node.visibility_range_end=={"CourtArcades":188., "HangingCitadel":0., "LanternHall":108.}[part])
			if part=="CourtArcades":
				check_shadow(node)
				assert(node.mesh.surface_get_array_index_len(0)<=3*6400)
			if part=="HangingCitadel":
				assert(node.is_visible_in_tree() and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				assert(node.mesh.surface_get_array_index_len(0)<=3*920)
	for channel in ["cement","cement_n","cement_arm"]:
		assert(city.basic.get_shader_parameter(channel).get_width()==2048)
	assert(not city.tower_material.get_shader_parameter("canal_city"))
	await physics_frame
	await physics_frame
	var spill = city.night_city.spill
	assert(spill.slots.size()==(3 if city.Visual.mobile() else 6))
	assert(spill.slots[0].visible and not spill.slots[0].shadow_enabled)
	assert(not demo.get_node("Snowfall").visible)
	for i in 3:
		var night = city.night_city
		assert(night.court==i and night.progress==i)
		assert(not night.bridges[i].visible and night.bridges[i].collision_layer==0)
		var x := NX+100.*i
		if i==0:
			await walk(x,1.)
			p.touch_move = Vector2(0,-1)
			for tick in 90:
				await physics_frame
				if p.position.z>28.: break
			p.touch_move = Vector2.ZERO
			assert(p.position.z>28. and night.progress==0)
		if i==1:
			await walk(x,38)
			tap("USE")
			assert(night.court==0)
			await walk(NX,-31)
			tap("USE")
			assert(night.court==1)
		var seal: Vector3 = Night.SEALS[i]
		await walk(x+seal.x,seal.z)
		assert(city.status().contains("Активировать"))
		tap("USE")
		assert(night.bridges[i].visible and night.bridges[i].collision_layer==1)
		await walk(x,6)
		await walk(x,-31)
		assert(p.is_on_floor())
		assert(p.interact_aimed())
		if i==0:
			enter()
			assert(city.travel(10))
	assert(city.night_city.progress==4 and not city.pin.visible)
	enter()
	demo.transit.toggle()
	var key := InputEventKey.new()
	key.keycode = KEY_N
	key.pressed = true
	demo.transit._input(key)
	assert(city.night_city.progress==4 and city.status().contains("Разлом закрыт"))
	assert(demo.world.progress.get("weather")==weather)
	await belfry_route()
	await lower_route()
	assert(city.travel(9) and not city.night_city and city.line.grid==7)
	assert(city.basic.get_shader_parameter("canal"))
	assert(not city.basic.get_shader_parameter("obsidian"))
	assert(city.basic.get_shader_parameter("cement_arm")==city.tower_material.get_shader_parameter("wall_arm"))
	assert(city.line.machines==3)
	print("PASS: Noctis unlock, fall, seals, solid spans, reverse passage, resume and return")

func _run():
	clear_slot()
	await open_city()
	await walk(X+8,32)
	assert(p.interact_aimed() and city.line.grid==0)
	# Play the canal instead of seeding a completed save. Cross the first
	# reach by ferry and return via the north pier bridge.
	await walk(X,32)
	await walk(X,18)
	assert(city.canal.step==1)
	await walk(X,14)
	await walk(X+26,14)
	await walk(X+26,32.6)
	tap("USE")
	assert(city.canal.enabled(1))
	await walk(X+26,12)
	tap("USE")
	assert(city.canal.riding)
	for tick in 315: await physics_frame
	assert(not city.canal.riding and p.position.z<0.)
	await walk(X+26,-14)
	await walk(X+100,-14)
	await walk(X+100,-18)
	assert(city.canal.step==2)
	await walk(X+100,14)
	await walk(X+200,14)
	await walk(X+200,18)
	assert(city.canal.step==3)
	await open_city()
	assert(city.canal.step==3 and city.canal.enabled(1))
	await walk(X+8,32)
	assert(p.interact_aimed() and city.line.grid==0)
	await walk(X+4.6,32)
	await ride(0)
	await walk(X+24,-300)
	assert(p.interact_aimed() and city.line.machines==0)
	await walk(X-25,-300)
	assert(city.status().contains("Подстанция"))
	await walk(X-20,-300)
	assert(p.interact_aimed() and city.line.grid==1)
	await yard_visit(0,-300)
	await ride(1)
	await open_city()
	assert(city.line.grid==1 and city.canal.step==3)
	await walk(X+11.4,32)
	await ride(2)
	await walk(X-20,300)
	tap("USE")
	assert(city.line.grid==3 and not city.travel(10))
	await yard_visit(1,300)
	# Leave the train in the south, then call it back without a passenger.
	demo.transit.toggle()
	var key := InputEventKey.new()
	key.keycode = KEY_T
	key.pressed = true
	demo.transit._input(key)
	assert(not demo.transit.opened)
	await walk(X+4.6,32)
	assert(p.interact_aimed() and city.line.moving() and not city.canal.riding)
	for tick in 620: await physics_frame
	assert(city.line.station==1 and not city.line.moving())
	await walk(X+8,32)
	tap("USE")
	assert(city.line.grid==7)
	await open_city()
	assert(city.canal.enabled(1) and city.canal.step==3)
	assert(city.line.grid==7 and city.status().contains("Сигнал передан"))
	assert(city.line.machines==3 and city.line.yards[0].running and city.line.yards[1].running)
	await noctis_route()
	assert(city.travel(8) and city.line==null and city.chapter.ending=="send")
	assert(not city.basic.get_shader_parameter("canal"))
	assert(city.travel(0))
	clear_slot()
	print("PASS: Xinhai express, passenger, streaming, substations, remote call, signal and resume")
	quit()

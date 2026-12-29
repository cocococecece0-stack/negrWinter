extends SceneTree
const Demo = preload("res://native/morozov_destructible_demo.tscn")
const Chapter = preload("res://native/aurelia.gd")
const SLOT := "aurelia_qa"
const PATH := "user://worlds/aurelia_qa/morozov_north_004.json"
var demo
var city
var touch
var p

func _initialize():
	call_deferred("_run")

func clear_slot():
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(PATH+suffix)

func enter():
	if is_instance_valid(demo): demo.free()
	demo = Demo.instantiate()
	demo.save_slot = SLOT
	root.add_child(demo)
	city = demo.districts
	p = demo.player
	touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	if not demo.mission.completed:
		demo.mission._set_stage(3)
		demo.mission._process(.016)
		city.signals = 255
		demo.world.progress["relays"] = 255
		demo.world.save_world()
	demo.transit.toggle()
	demo.transit.choose(8)
	assert(city.aurelia)

func tap(key: String):
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.index = 4
		e.position = root.get_visible_rect().size*touch.ACTIONS[key]
		e.pressed = down
		touch.handle_touch(e)

func walk(x: float,z: float):
	var dest := Vector3(x,0,z)+Chapter.HUB
	p.touch_sprint = true
	for i in 1300:
		var v: Vector3 = dest-p.position
		v.y = 0
		if v.length()<.26: break
		var d: Vector3 = p.global_basis.inverse()*v.normalized()
		p.touch_move = Vector2(d.x,d.z)
		await physics_frame
	p.touch_move = Vector2.ZERO
	p.touch_sprint = false
	await physics_frame
	print("Aurelia ",p.position-Chapter.HUB)
	assert(Vector2(p.position.x-dest.x,p.position.z-dest.z).length()<.4)

const Flow = preload("res://native/aurelia_flow.gd")

func verify_flow():
	var high := Vector3(0,48,0)
	for tick in 400:
		var t := tick*.1
		assert(Flow.phase(t,true)==Flow.RED or Flow.phase(t,false)==Flow.RED)
		for axis in [true,false]:
			if Flow.walk_allowed(t,axis): assert(Flow.phase(t,axis)==Flow.GREEN)
	var traffic := Flow.new(1)
	traffic.state[0] = Vector4(34,8.,0.,0.)
	for tick in 300: traffic.advance(1./60.,22.+tick/60.,high,false,false)
	assert(absf(traffic.state[0].x-Flow.CAR_STOP)<.02)
	assert(traffic.state[0].w==1.)
	for tick in 60: traffic.advance(1./60.,tick/60.,high,false,false)
	assert(traffic.state[0].x<Flow.CAR_STOP and traffic.state[0].y>2.)
	var player := Vector3(3.1,1,30)
	for wet in [false,true]:
		traffic.state[0] = Vector4(50.,0.,0.,0.)
		for tick in 300:
			traffic.advance(1./60.,tick/60.,player,wet,false)
			assert(traffic.state[0].x>=33.34)
		assert(traffic.state[0].y==0. and traffic.state[0].w==1.)
		var saved := traffic.state[0]
		for tick in 240: traffic.advance(1./60.,5.+tick/60.,high,wet,false)
		assert(traffic.state[0].x<saved.x-10.)
		for tick in 240: traffic.advance(1./60.,9.-tick/60.,high,wet,true)
		assert(traffic.state[0]==saved)
	# A pedestrian stranded on the zebra has priority even on vehicle green.
	var group := Flow.new(3)
	group.state[0] = Vector4(22.,7.,0.,0.)
	group.state[2] = Vector4(3.1,0.,0.,0.)
	for tick in 360:
		group.state[2] = Vector4(3.1,0.,0.,0.)
		group.advance(1./60.,tick/60.,high,false,false)
	assert(group.state[0].x<-5.4 and group.state[0].x> -5.6 and group.state[0].y==0.)
	group.state[2] = Vector4(15.,1.55,0.,0.)
	for tick in 240: group.advance(1./60.,8.+tick/60.,high,false,false)
	assert(absf(group.state[2].x-Flow.WALK_STOP)<.02)
	for tick in 120: group.advance(1./60.,20.+tick/60.,high,false,false)
	assert(group.state[2].x<Flow.WALK_STOP-1.)
	# A person sharing the pavement must not force a pedestrian into traffic.
	var bypass := Flow.new(2)
	bypass.state[1] = Vector4(32.,1.4,0.,0.)
	var witness := Vector3(-8.8,1,36.)
	var mid := Vector4.ZERO
	for tick in 240:
		bypass.advance(1./60.,tick/60.,witness,false,false)
		var walker := bypass.positions[1]
		assert(walker.x<=-8.79 and walker.distance_to(Vector2(witness.x,witness.z))>.8)
		if tick==119: mid = bypass.state[1]
	print("Sidewalk clearance ",mid," ",bypass.state[1])
	assert(bypass.state[1].x>36. and mid.w<-.6)
	for tick in 120: bypass.advance(1./60.,4.-tick/60.,witness,false,true)
	assert(bypass.state[1]==mid)
	var turn := Flow.new(1)
	turn.state[0] = Vector4(-65.,7.,0.,0.)
	for tick in 480:
		turn.advance(1./60.,tick/60.,Vector3(0,4,-70),false,false)
		assert(turn.positions[0].y > -81.)
	assert(turn.turns[0]==PI and turn.positions[0].x<0. and turn.positions[0].y> -70.)
	for count in [12,24]:
		var pool := Flow.new(count)
		for tick in 2700:
			pool.advance(1./60.,tick/60.,Vector3(400,4,400),false,false)
			if tick%6: continue
			for i in range(0,count,3):
				if pool.positions[i].distance_to(Vector2(400,400))>90.: continue
				for j in range(i+3,count,3):
					assert(pool.positions[i].distance_to(pool.positions[j])>3.)
		for i in range(0,count,3): assert(pool.state[i].z>60.)
	print("PASS: signal phases, dry/wet braking, pedestrian priority, replay, archive turn and 12/24 actor pools")

func verify_districts():
	clear_slot()
	enter()
	var chapter = city.chapter
	var sky = demo.weather_environment.environment.sky.sky_material
	var clear_horizon = city.tower_material.get_shader_parameter("horizon")
	chapter.set_rain(true)
	assert(chapter.rain.amount==(420 if city.Visual.mobile() else 900))
	assert(chapter.rain.draw_pass_1 is QuadMesh and chapter.rain.draw_pass_1.size.y<.25)
	assert(chapter.rain.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(city.tower_material.get_shader_parameter("horizon") != clear_horizon)
	chapter.lighting(true)
	assert(city.tower_material.get_shader_parameter("horizon") == sky.sky_horizon_color)
	assert(city.basic.get_shader_parameter("boulevard_night"))
	assert(city.tower_material.get_shader_parameter("zenith") == sky.sky_top_color)
	for i in 4:
		chapter.visit(i)
		for tick in 3: await physics_frame
		assert(chapter.traffic.is_visible_in_tree())
		assert(chapter.rain.is_visible_in_tree() and chapter.rain.emitting)
		assert(chapter.rain.global_position.distance_to(p.position+Vector3.UP*7)<.1)
		var visible_count := 0
		for actor in chapter.actors:
			if actor.is_visible_in_tree(): visible_count += 1
		assert(visible_count>0)
		var tile = city.tiles[city.center]
		assert(chapter.skyline.cells.size()==56 and city.tiles.size()==25)
		assert(is_equal_approx(p.camera.far,1350. if city.horizon.pc else 970.))
		for key in city.tiles: assert(not chapter.skyline.cells.has(key))
		assert(chapter.has_node("Summit%d"%i))
		var cover: Vector4 = chapter.rain_material.get_shader_parameter("shelter")
		var shelter = tile.get_node("TransitShelter")
		var stop: Vector3 = shelter.global_position
		assert(shelter.get_node("Canopy").mesh.get_aabb().size.x>6.)
		assert(shelter.get_node("SafetyGlass").mesh.surface_get_material(0).transparency==BaseMaterial3D.TRANSPARENCY_ALPHA)
		assert(shelter.find_children("*","Skeleton3D",true,false).size()==1)
		assert(Vector2(cover.x,cover.y).is_equal_approx(Vector2(stop.x,stop.z)))
		for label in ["TransitShelter","PromenadeLamp","Boulevard","Venue/RoomJoinery"]:
			assert(tile.has_node(label))
		var ring: MultiMesh = chapter.skyline.horizon.multimesh
		assert(ring.mesh.surface_get_array_index_len(0)==30)
		assert(ring.visible_instance_count>0 and ring.visible_instance_count<ring.instance_count)
		assert(chapter.skyline.exterior.size()<=104 and chapter.skyline.plants.size()<=100)
		var planting = tile.get_node("PlanterTrees").multimesh
		assert(planting==chapter.street.trees and planting.mesh.get_surface_count()==2)
		assert(planting.mesh.surface_get_array_index_len(0)+planting.mesh.surface_get_array_index_len(1)<3900)
		for prop in chapter.street.PROPS:
			var batch = tile.get_node(prop)
			assert(batch.multimesh.mesh == chapter.street.meshes[prop])
			assert(batch.material_override.normal_enabled)
		var found := false
		for cell in city.tiles.values():
			var room = cell.get_node_or_null("Gallery")
			if room and room.exhibit==i:
				assert(room.has_node("GalleryRelief"))
				found = true
				break
		assert(found)
	# Walk in from the boulevard, through the open doors and up to the plinth.
	chapter.visit(1)
	await walk(429,0)
	await walk(429,29)
	assert(p.is_on_floor())
	var gallery = chapter.nearby_gallery()
	assert(gallery and gallery.exhibit==1)
	# The same eye position must restore the skyline on rotation alone.
	var eye: Transform3D = p.camera.global_transform
	for direction in [Vector3.BACK,Vector3.FORWARD]:
		p.camera.look_at(eye.origin+direction)
		chapter.skyline.update_view(p.camera,city.tiles)
		assert(chapter.skyline.sealed==(direction==Vector3.BACK))
		assert(chapter.skyline.horizon.visible==(direction==Vector3.FORWARD))
		assert(chapter.skyline.horizon.multimesh.visible_instance_count>0 or chapter.skyline.sealed)
		assert(gallery.is_visible_in_tree())
	p.camera.global_transform = eye
	chapter.skyline.update_view(p.camera,city.tiles)
	assert(chapter.status().contains("Макет"))
	var sheltered := false
	for roof in chapter.roofs:
		if absf(p.position.x-roof.x)<roof.z and absf(p.position.z-roof.y)<roof.w:
			sheltered = true
	assert(sheltered)
	tap("USE")
	assert(gallery.exhibit==2 and chapter.stage==0)
	touch.set_enabled(false)
	assert(chapter.status().contains("E ·"))
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	p._unhandled_input(key)
	assert(gallery.exhibit==3)
	await walk(429,10)
	assert(chapter.nearby_gallery()==null)
	chapter.visit(3)
	await physics_frame
	chapter.visit(1)
	assert(city.tiles[city.center].get_node("Gallery").exhibit==3)
	enter()
	chapter = city.chapter
	assert(chapter.night and chapter.raining)
	chapter.visit(1)
	assert(city.tiles[city.center].get_node("Gallery").exhibit==3)
	# A streamed cell change must not move a nearby car by a block.
	p.position = Chapter.HUB+Vector3(0,1,49.9)
	chapter.flow.state[0] = Vector4(50.,0.,0.,1.)
	chapter.clock = 0.
	chapter._update_life(0.)
	var car = chapter.actors[0]
	var before: Vector3 = car.position
	assert(chapter.cars[0].visible and not chapter.proxies[0].visible)
	assert(chapter.cars[0].has_node("Cabin") and not chapter.proxies[0].has_node("Cabin"))
	assert(chapter.cars[0].mesh.surface_get_material(3).transparency==BaseMaterial3D.TRANSPARENCY_ALPHA)
	p.position.z = 50.1
	chapter._update_life(0.)
	assert(car.position.is_equal_approx(before))
	assert(chapter.axles[0].size()==2 and chapter.tails[0].emission_energy_multiplier>4.)
	var rig = chapter.walkers[1]
	assert(rig.rig.get_bone_count()==13 and rig.garment.skin.get_bind_count()==13)
	var knee: int = rig.rig.find_bone("shin_l")
	rig.pose(.76,1.55)
	rig._apply(.18)
	var moving: Quaternion = rig.rig.get_bone_pose_rotation(knee)
	rig.pose(.76,0.)
	rig._apply(.18)
	assert(moving.angle_to(rig.rig.get_bone_pose_rotation(knee))>.01)
	assert(city.tiles[city.center].get_node("Crossing").get_child(0).multimesh.instance_count==16)
	for tick in 24: chapter._update_life(1./60.)
	assert(chapter.axles[0][0].rotation.x<0. and chapter.tails[0].emission_energy_multiplier<1.)
	p.position.z = -20
	chapter._update_life(0.)
	assert(car.visible and not chapter.cars[0].visible and chapter.proxies[0].visible)
	assert(chapter.attire[1].get_parent()==rig)
	chapter.cycle_time()
	assert(chapter.daytime and not chapter.night and chapter.raining)
	chapter.set_rain(false)
	assert(chapter.daytime and not chapter.raining)
	enter()
	assert(city.chapter.daytime and not city.chapter.night and not city.chapter.raining)
	city.chapter.cycle_time()
	assert(not city.chapter.daytime and not city.chapter.night)
	assert(city.travel(0))
	assert(is_equal_approx(p.camera.far,1120. if city.horizon.pc else 760.))
	assert(is_zero_approx(city.basic.get_shader_parameter("rain_wetness")))
	assert(not city.basic.get_shader_parameter("boulevard_night"))
	assert(demo.get_node("Snowfall").visible)
	print("PASS: four districts, street continuity, gallery walk, touch and keyboard exhibits, weather persistence")

func _run():
	verify_flow()
	await verify_districts()
	for choice in ["send","rewind"]:
		clear_slot()
		enter()
		assert(city.chapter.stage==0)
		assert(not p.interact_aimed())
		await walk(-11,26)
		assert(city.chapter.stage==1)
		await walk(0,26)
		await walk(0,-94)
		tap("USE")
		assert(city.chapter.direction==1)
		demo.transit.toggle()
		assert(not demo.transit.opened)
		for tick in 250: await physics_frame
		assert(city.chapter.stage==2 and p.is_on_floor())
		assert(not p.rewind_aimed())
		enter()
		assert(city.chapter.stage==2)
		await walk(0,-103)
		await walk(99,-103)
		assert(p.position.y>48 and p.is_on_floor())
		await walk(100,-100)
		tap("USE" if choice=="send" else "REWIND")
		assert(city.chapter.ending==choice)
		await physics_frame
		assert(city.masonry.get_shader_parameter("reverse_echo")==(choice=="rewind"))
		assert(city.masonry.get_shader_parameter("echo_radius")==city.tower_material.get_shader_parameter("echo_radius"))
		await walk(100,-103)
		await walk(0,-103)
		await walk(0,-94)
		tap("USE")
		for tick in 250: await physics_frame
		assert(p.position.y<2 and p.is_on_floor())
		assert(not city.chapter.marker.visible)
		assert(city.travel(0))
		assert(city.masonry.get_shader_parameter("echo_radius")==-1.)
		assert(city.chapter==null and demo.get_node("Snowfall").visible)
		enter()
		assert(city.chapter.stage==3 and city.chapter.ending==choice)
		assert(city.tiles.size()==25)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root.content_scale_size = Vector2i(1559,720)
		for index in [1,2,3,0,4]:
			tap("SKY")
			await process_frame
			await process_frame
			assert(demo.transit.opened)
			assert(root.get_visible_rect().encloses(demo.transit.panel.get_global_rect()))
			var press := InputEventScreenTouch.new()
			press.index = 8
			press.position = demo.transit.local_stops[index].get_global_rect().get_center()
			press.pressed = true
			touch.handle_touch(press)
			assert(not demo.transit.opened)
			if index<4:
				assert(Chapter.zone(p.position-Chapter.HUB)==index)
		assert(city.chapter.night)
		enter()
		assert(city.chapter.night)
		assert(city.travel(0))
		assert(not city.tower_material.get_shader_parameter("after_dark"))
	clear_slot()
	print("PASS: Aurelia street, lift, rooftop checkpoint, both archive choices, descent and return")
	quit(0)

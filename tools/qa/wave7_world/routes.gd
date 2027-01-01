extends "res://tools/qa/world_detail_v4/routes.gd"
## Only initial stationing skips distance. From each arrival the player
## capsule, normal ground motion, flight controller and camera stay live.
const Beach=preload("res://native/world/streets/foreshore.gd")

var bindings:=0

func maps(mat:ShaderMaterial,keys:Array):
	assert(mat and mat.shader)
	for name:String in keys:
		var tex:=mat.get_shader_parameter(name) as Texture2D
		assert(tex and tex.get_width()>=512 and tex.get_height()>=512,str([name,tex]))
		bindings+=1
		print("BOUND ",name," ",tex.get_width(),"x",tex.get_height()," ",tex.resource_path)

func inspect():
	for stop in [[0,Vector3(0,1,-42)],[8,Vector3(6955,1,304.5)],[9,Vector3(11954,1,14)]]:
		await arrive(stop[0],stop[1])
		var batch=city.horizon
		for i in 90:
			if batch.skin: break
			await process_frame
		maps(batch.skin,["colour_plate","normal_plate","orm_plate","finish_base","finish_normal","finish_orm"])
		if stop[0]==8:
			var deck:MeshInstance3D=demo.find_child("Breakwater",true,false)
			assert(deck and deck.mesh.get_surface_count()==1)
			maps(deck.get_active_material(0),["stone_diff","stone_nor_gl","stone_arm","tile_diff","tile_nor_gl","tile_arm","oak_diff","oak_nor_gl","oak_arm"])
		elif stop[0]==9:
			var arch:MeshInstance3D=demo.find_child("TiedArch",true,false)
			assert(arch and arch.mesh.get_surface_count()==1)
			maps(arch.get_active_material(0),["timber","timber_n","timber_arm","brick","brick_n","brick_arm"])
	maps(city.country.formation,["street","street_n","street_arm","gravel","gravel_n","gravel_arm","mud","mud_n","mud_arm","drift"])
	assert(bindings==43)
	print("BOUND_PASS ",bindings)

func key_event(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func launch(i:int,at:Vector3,yaw:float):
	await arrive(i,at)
	assert(p.is_on_floor() and p.is_physics_processing(),str([i,p.position]))
	p.rotation.y=yaw
	var start:Vector3=p.position
	key_event(KEY_V,true)
	key_event(KEY_V,false)
	await physics_frame
	assert(p.flight.enabled,"V did not deploy wings")
	key_event(KEY_SPACE,true)
	var peak:=0.
	var hz:=Engine.physics_ticks_per_second
	for frame in hz*6:
		if frame==hz*3: key_event(KEY_SPACE,false)
		var radius:float=touch.stick_radius(root.get_visible_rect().size)
		if frame==hz:
			var press:=InputEventScreenTouch.new()
			press.index=4
			press.pressed=true
			press.position=touch.stick_center(root.get_visible_rect().size)
			assert(touch.handle_touch(press))
			var drag:=InputEventScreenDrag.new()
			drag.index=4
			drag.position=press.position-Vector2(0,radius*.93)
			assert(touch.handle_touch(drag))
		await physics_frame
		peak=maxf(peak,p.position.y-start.y)
		assert(p.flight.enabled and p.position.is_finite() and p.get_viewport().get_camera_3d()!=null)
	var release:=InputEventScreenTouch.new()
	release.index=4
	release.pressed=false
	assert(touch.handle_touch(release))
	var distance:=G.xz(p.position).distance_to(G.xz(start))
	print("FLIGHT ",i," from=",start," to=",p.position," rise=",peak," horizontal=",distance)
	assert(distance>20. and peak>5.)
	key_event(KEY_V,true)
	key_event(KEY_V,false)
	await physics_frame

func shoreline():
	await arrive(8,Vector3(6955.,1.,304.5))
	var pier:StaticBody3D=demo.find_child("WestLanding",true,false)
	var treads:StaticBody3D=pier.get_node("SurveyTreads")
	assert(treads.get_shape_owners().size()==42)
	var space:=p.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for z:float in Beach.SLIPS:
		for j in 10:
			var q:=Vector3(6950.-(j+.5)*2.1,1.,z)
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q,q-Vector3.UP*4.,1))
			assert(hit and hit.collider==treads,str([q,hit]))
			var shore:=G.floor_at(G.xz(q+G.SHIFT[1]))-G.SHIFT[1].y
			# Midpoint of a plane spanning the two surveyed joints. At
			# the waterline only the outer joint may be on the level deck.
			var design:=0.
			for dx:float in [-1.05,1.05]:
				var bank:=G.floor_at(G.xz(q+G.SHIFT[1])+Vector2(dx,0.))-G.SHIFT[1].y
				design+=maxf(bank+.058,G.SEA-G.SHIFT[1].y+.19)*.5
			assert(hit.position.y>shore and absf(hit.position.y-design)<.003,str([q,hit.position,design]))
	# Go through the street mouth before following the seaward side of the parapet.
	await _section("west slip",[[6954.,307.4],[6947.,307.4],[6947.,317.],[6924.,317.],[6947.,317.],[6947.,307.4],[6954.,307.4],[6955.,304.5]])
	assert(walked>78. and p.is_on_floor())
	for z:float in [278.,360.,390.]:
		await arrive(8,Vector3(6949.,1.,z))
		var west:=6924. if z==360. else 6930.
		await _section("landing %s"%z,[[west,z],[6949.,z]])
	assert(walked>200. and p.is_on_floor())
	print("SLIPS_PASS bearings=40 walked=",walked)

func pedal(button:String,index:int,down:bool):
	var finger:=InputEventScreenTouch.new()
	finger.index=index
	finger.pressed=down
	finger.position=touch.overlay.drive_layout.boxes[button].get_center()
	assert(touch.handle_touch(finger))

func motorway():
	await arrive(4,Vector3(-1998,1,6016))
	p.rotation.y=PI
	await _section("M-1 approach",[[-1998.,6033.2]])
	var w=city.country
	assert(w.call_car())
	assert(p.interact_aimed() and w.driving())
	for i in 3: await process_frame
	var t=w.tour
	var hz:=Engine.physics_ticks_per_second
	pedal("GAS",4,true)
	assert(p.touch_move.y<-.9)
	for i in hz*4: await physics_frame
	assert(t.metres>22. and t.position.z>6050. and w.outside)
	assert(not t.leave())
	pedal("VIEW",2,true)
	pedal("VIEW",2,false)
	assert(t.car.cockpit and p.touch_move.y<-.9)
	pedal("GAS",4,false)
	pedal("BRAKE",3,true)
	for i in hz*6:
		await physics_frame
		if absf(t.car.velocity)<.11: break
	pedal("BRAKE",3,false)
	assert(absf(t.car.velocity)<.12)
	var metres:float=t.metres
	pedal("EXIT",2,true)
	pedal("EXIT",2,false)
	assert(not w.driving() and p.camera.current and p.collision_mask==1)
	print("ROAD_UI_PASS ",hz," Hz ",metres,"m ",w.current())

func _run():
	if not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"): quit(2); return
	demo=Demo.instantiate()
	demo.sandbox_run=true
	root.add_child(demo)
	demo.world.transient=true
	city=demo.districts
	p=demo.player
	touch=demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals=255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	await process_frame
	await _select(0)
	var args:=OS.get_cmdline_user_args()
	if "--30" in args: Engine.physics_ticks_per_second=30
	if "--bindings" in args:
		await inspect()
	elif "--drive" in args:
		await motorway()
	elif "--shore" in args:
		await shoreline()
	else:
		await launch(0,Vector3(0,1,-42),0.)
		await launch(2,Vector3(2000,1,100),PI*.5)
		await launch(8,Vector3(6956,1,304.5),PI*.5)
		await launch(8,Vector3(8326,1,9.5),-PI*.5)
		await launch(9,Vector3(11954,1,14),-PI*.5)
		await launch(9,Vector3(12000,1,249),PI)
	demo.queue_free()
	for i in 5: await process_frame
	print("STREET_MOTION_PASS ",Engine.physics_ticks_per_second)
	quit()

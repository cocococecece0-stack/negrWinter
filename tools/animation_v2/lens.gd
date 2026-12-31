extends "res://tools/animation_v2/street.gd"
const Walker=preload("res://native/aurelia_walker.gd")
const Guard=preload("res://native/animation_v2/clearance.gd")

func check_wall(space,origin:Vector3,forward:Vector3,label:String):
	var ray:=PhysicsRayQueryParameters3D.create(origin,origin+forward*2.,1)
	var wall:Dictionary=space.intersect_ray(ray)
	check(not wall.is_empty(),label+" hit")
	if not wall: return
	var probe:=Guard.new()
	root.add_child(probe.proxy)
	var focus:Vector3=wall.position-forward*.183
	var t:=Transform3D(Basis.looking_at(forward),focus)
	var out:=probe.first(space,t,1./hz)
	var stop:=probe.third(space,origin,origin+forward*1.75,1./hz)
	var gap:float=(wall.position-out).dot(forward)
	var shoulder_gap:float=(wall.position-stop).dot(forward)
	var worst:=0.
	var last:=out
	for i in hz:
		var eye:=t
		eye.origin-=forward*minf(.58,float(i)*1.1/hz)
		var pos:=probe.first(space,eye,1./hz)
		worst=maxf(worst,last.distance_to(pos))
		last=pos
	print("LENS ",label," at=",wall.position," gap=",gap," shoulder=",shoulder_gap," peak_step_m=",worst)
	check(gap>.34 and shoulder_gap>.32 and worst<.066,label+" gap")
	probe.proxy.queue_free()

func run():
	assert(args.has("--disposable") and not FileAccess.file_exists("user://tide.cfg"))
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(6)
	game=current_scene
	game.ui.toggle("")
	var car=game.car
	var guard=game.get_node("MotionV2").safety
	var car_t:Transform3D=car.global_transform
	var pivot:Vector3=car_t*Vector3(0,0,-car.spec.extent.z-1.1)
	var before:Transform3D=game.cam.global_transform
	game.hero.position=pivot
	game.cam.global_position=car_t*Vector3(0,.62,-car.spec.extent.z+.64)
	guard.pacific(game,root.world_3d.direct_space_state,1./hz,Vector2.ZERO)
	var hood:Vector3=car.to_local(guard.proxy.global_position)
	check(hood.z< -car.spec.extent.z,"hood")
	print("HOOD ",hood," nose=",-car.spec.extent.z)
	game.cam.global_transform=before
	game.ui.touch.press(KEY_M)
	game.ui.touch.press(KEY_8)
	await ticks(hz)
	game=current_scene
	p=game.player
	pad=game.get_node("TouchControls")
	v=game.get_node("MotionV2")
	var space:=root.world_3d.direct_space_state
	var fixture:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(3,3,.18)
	collision.shape=box
	fixture.add_child(collision)
	fixture.position=Vector3(0,1.6,17.)
	game.add_child(fixture)
	await ticks(4)
	var origin:=Vector3(0,1.5,18.)
	check_wall(space,origin,Vector3.FORWARD,"control")
	var t:=Transform3D(Basis.IDENTITY,Vector3(0,1.5,17.))
	var position:Vector3=v.safety.first(space,t,1./hz)
	print("OVERLAP ",position)
	check(position.z>17.09,"recover")
	fixture.queue_free()
	await ticks(3)
	check_wall(space,Vector3(-1.1,1.27,4.),Vector3.LEFT,"rail")
	var door:Dictionary=v.hands.targets(p)[-1]
	var start:Vector3=door.point+door.normal*.94
	check_wall(space,start,-door.normal,"14")
	await place(Vector3(start.x,1.1,start.z))
	p.look_at(Vector3(door.point.x,p.position.y,door.point.z),Vector3.UP)
	key(KEY_W,true)
	await ticks(hz)
	key(KEY_W,false)
	await ticks(3)
	var eye:Camera3D=root.get_camera_3d()
	var ray:=PhysicsRayQueryParameters3D.create(eye.global_position,eye.global_position-door.normal,1)
	var hit:=space.intersect_ray(ray)
	var clearance:float=eye.global_position.distance_to(hit.position) if hit else -1.
	print("LIVE_DOOR ",eye.global_position," gap=",clearance)
	check(clearance>=.37,"live door")
	var trees:Array=v.motion.feet.edges.trees
	check(trees.size()==16,"trees")
	if trees:
		var at:Vector3=trees[0]+Vector3.UP*1.45
		v.safety.scan(game,at)
		var bound:float=v.safety.people(at+Vector3.BACK*1.4,Vector3.FORWARD,0.,3.)
		print("FIR at=",at," stop=",bound)
		check(bound<1.4,"fir envelope")
	var actor:=Walker.new()
	actor.setup(Color.WHITE,3,"Winter")
	game.add_child(actor)
	actor.global_position=p.position+Vector3.BACK*.55-Vector3.UP*.9
	await ticks(5)
	v.safety.scan(game,p.position)
	check(v.safety.crowd.size()>=1 and v.safety.people(p.camera.global_position,Vector3.BACK,0.,2.)<.55,"actor")
	print("NEAR npc=",v.safety.crowd.size()," errors=",errors)
	assert(errors.is_empty())
	game.queue_free()
	await ticks(9)
	print("LENS_PASS")
	quit()

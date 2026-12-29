extends "res://native/tests/test_aurelia.gd"
## Start each walk outside an existing entrance. Use actual Player motion and input.
const Layout = preload("res://native/interior_world/layout.gd")
const QA_SLOT := "interior_world_qa"
var stream
var visited := []
var issues := []
var actions := 0
var seats := 0
var checks := 0
var trades := {}

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		issues.append(label)
		print("FAIL ",label," ",stream.zone," ",p.position)

func ticks(count: int):
	for i in count: await physics_frame

func spawn(at: Vector3):
	p.position = at+Vector3.UP*.98
	p.velocity = Vector3.ZERO
	p.rotation = Vector3.ZERO
	p.camera.rotation = Vector3.ZERO
	city.stream(p.position)
	await ticks(14)

func go(at: Vector3):
	for k in 320:
		var delta: Vector3 = at-p.position
		delta.y = 0.
		if delta.length()<.11: break
		var local: Vector3 = p.global_basis.inverse()*delta.normalized()
		p.touch_move = Vector2(local.x,local.z)
		await physics_frame
	p.touch_move = Vector2.ZERO
	await ticks(2)
	check(Vector2(at.x,at.z).distance_to(Vector2(p.position.x,p.position.z))<.19,"walk "+str(at))

func keyboard(code):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	p._unhandled_input(event)

func aim_at(at: Vector3):
	p.camera.look_at(at)
	p.ray.force_raycast_update()

func inspect(expected: String):
	check(stream.zone==expected and stream.inside,"zone "+expected)
	if not stream.active: return
	var f = stream.active
	print("ROOM ",expected," ",f.global_position," ",p.position)
	visited.append(expected)
	check(not f.far and f.desk.mesh.get_surface_count()==1,"close LOD")
	check(absf(f.desk.mesh.get_aabb().position.y)<.004,"feet")
	var exhibit = f.prop.get_child(0)
	var bounds: AABB = exhibit.transform*exhibit.mesh.get_aabb()
	check(absf(bounds.position.y)<.002,"exhibit pivot")
	var probe := PhysicsShapeQueryParameters3D.new()
	trades[f.desk.name] = trades.get(f.desk.name,0)+1
	check(f.housing.get_child_count()==2,"carcass and side unit")
	var space = p.get_world_3d().direct_space_state
	probe.exclude = [f.housing.get_rid()]
	probe.collision_mask = 1
	for part in f.housing.get_children():
		probe.shape = part.shape.duplicate()
		probe.shape.size -= Vector3.ONE*.038
		probe.transform = part.global_transform
		for hit in space.intersect_shape(probe):
			check(false,"overlap "+str(part.name)+" "+str(hit.collider.get_path()))
	var initial: int = demo.world.events.size()
	for i in 4:
		aim_at(f.to_global(f.point(i)))
		await ticks(2)
		check(f.aim(p)==i,"aim %d"%i)
		check(stream.hint!=null and stream.hint.visible,"prompt")
		if i==1: keyboard(KEY_E)
		else: tap("USE")
		await ticks(31)
		check(f.target[i] and is_equal_approx(f.progress[i],1.),"state %d"%i)
		check(demo.world.events.size()==initial+i+1,"event count")
		actions += 1
	check(f.bulb.visible and f.inspected and f.slide.position.z>.3,"physical change")
	keyboard(KEY_X)
	await ticks(15)
	check(p.shoulder.enabled and p.shoulder.view.current,"shoulder view")
	aim_at(f.to_global(f.point(2)))
	tap("REWIND")
	await ticks(32)
	check(not f.inspected and not f.target[2],"local rewind")
	keyboard(KEY_X)
	check(p.camera.current,"eye")
	if f.seat:
		var bound: AABB = f.seat.model.transform*f.seat.model.mesh.get_aabb()
		check(bound.size.x<.46 and bound.size.z<.46 and absf(bound.end.y-.455)<.003,"seat envelope")
		check((f.seat.transform*bound).position.z>.4 and absf(bound.position.y)<.002,"seat clearance")
		aim_at(f.seat.global_position+Vector3.UP*.32)
		check(f.aim(p)==4,"seat aim")
		tap("USE")
		await ticks(36)
		check(f.seat.sitting and p.camera.position.y<.32,"sit")
		check(absf(p.shoulder.actor.sit_fraction-1.)<.01,"seated pose")
		p.camera.rotation = Vector3(.32,0,0)
		keyboard(KEY_E)
		await ticks(36)
		check(not f.seat.sitting and not f.seat.user and is_equal_approx(p.camera.position.y,.65),"stand")
		seats += 1
	# Drive against the occupied footprint. The player may not enter the bench.
	var front: Vector3 = f.global_basis.z
	var d: Vector3 = p.global_basis.inverse()*-front
	p.touch_move = Vector2(d.x,d.z)
	await ticks(19)
	p.touch_move = Vector2.ZERO
	var z: float = f.to_local(p.position).z
	check(z>.76 and z<.86,"solid "+str(z))
	await go(f.to_global(Vector3(0,0,1.52)))
	for i in [0,1,3]:
		aim_at(f.to_global(f.point(i)))
		keyboard(KEY_R)
		await ticks(25)
	check(demo.world.events.size()==initial and not f.target.has(true),"restore")

func visit_path(key: String, path: Array):
	await spawn(path[0])
	for j in range(1,path.size()): await go(path[j])
	await inspect(key)
	for j in range(path.size()-2,-1,-1): await go(path[j])
	check(not stream.inside,"left "+key)

func counter_at(key: String, point: Vector3, front: Vector3):
	await spawn(point+front*2.42-Vector3.UP*point.y)
	await go(point+front*1.38)
	check(stream.zone==key and stream.active!=null,"counter "+key)
	if not stream.active: return
	var f = stream.active
	check(f.counter and f.global_position.distance_to(point)<.012,"countertop")
	check(f.prop.position==Vector3.ZERO,"resting")
	aim_at(f.to_global(f.point(2)))
	check(f.aim(p)==2,"inspectable")
	tap("USE")
	await ticks(33)
	check(f.target[2] and f.inspected and f.prop.position.y>.32,"lift")
	aim_at(f.to_global(f.point(2)))
	keyboard(KEY_E)
	await ticks(31)
	check(f.inspected and not f.target[2] and f.prop.position==Vector3.ZERO,"replace")
	demo.world.rewind_sector()
	check(not f.inspected,"counter rewind")
	actions += 1
	await go(point+front*2.42)

func walk_landings():
	await spawn(Vector3(0,.13,2.5))
	for j in 5:
		await go(Vector3(-1.1,0,2.5))
		check(absf(p.position.y-(1.03+2.9*j))<.12,"landing %d"%j)
		check(stream.zone=="morozov/stairs" and stream.inside,"stairs")
		aim_at(Vector3(-2.19,1.31+2.9*j,2.5))
		tap("USE")
		await ticks(24)
		var id := "interior_v1/morozov/stairs/%d"%j
		check(demo.world.states.get(id,{}).get("active",false),"mail %d"%j)
		aim_at(Vector3(-2.05,1.22+2.9*j,2.5))
		keyboard(KEY_R)
		await ticks(24)
		check(not demo.world.states.get(id,{}).get("active",false),"mail reset")
		actions += 1
		if j==4: break
		await go(Vector3(-1.1,0,7.26))
		await go(Vector3(1.1,0,7.26))
		await go(Vector3(1.1,0,2.5))
	for j in 4:
		await go(Vector3(1.1,0,2.5))
		await go(Vector3(1.1,0,7.26))
		await go(Vector3(-1.1,0,7.26))
		await go(Vector3(-1.1,0,2.5))
		check(absf(p.position.y-(1.03+2.9*(3-j)))<.12,"descent %d"%j)
	await go(Vector3(0,0,2.5))

func _run():
	demo = Demo.instantiate()
	demo.save_slot = QA_SLOT
	demo.sandbox_run = true
	root.add_child(demo)
	p = demo.player
	city = demo.districts
	stream = p.interior_world
	touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,
		"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	var count := 0
	var selection := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): selection = arg.trim_prefix("--only=")
	for key in ["morozov","aurelia","xinhai","noctis"]:
		if selection!="" and key!=selection: continue
		match key:
			"morozov": await morozov()
			"aurelia": await aurelia()
			"xinhai": await xinhai()
			"noctis": await noctis()
		count += {"morozov":4,"aurelia":5,"xinhai":5,"noctis":3}[key]
	check(city.travel(0),"return")
	await ticks(6)
	for id in demo.world.objects: check(not id.begins_with("interior_v1/"),"stale registration")
	check(count>0 and visited.size()==count,"count")
	print("PROFILES ",trades)
	print("INTERIOR_ROUTES rooms=",visited.size()," inputs=",actions," seats=",seats," checks=",checks," fails=",issues.size())
	demo.free()
	quit(0 if issues.is_empty() else 1)

func morozov():
	check(city.travel(0),"morozov")
	await spawn(Vector3(0,0,-7.98))
	await go(Vector3(0,0,-4.22))
	check(stream.zone=="morozov/entrance" and stream.inside,"vestibule")
	aim_at(Vector3(-1.31,1.19,-4.22))
	tap("USE")
	await ticks(24)
	check(demo.world.states.get("interior_v1/morozov/entrance/0",{}).get("active",false),"entrance mail")
	demo.world.rewind_sector()
	actions += 1
	await go(Vector3(0,0,-7.98))
	check(not stream.inside,"vestibule exit")
	await walk_landings()
	for key in Layout.MOROZOV:
		var origin: Vector3 = demo.interiors.suites[key].get_parent_node_3d().global_position
		var id: String = "morozov/north/demo/"+key+"/door"
		await spawn(origin+Vector3(0,0,4.66))
		check(not stream.inside,"yard")
		aim_at(origin+Vector3(0,1.35,3.5))
		keyboard(KEY_E)
		await ticks(19)
		check(demo.interiors.door_colliders[id].position.x>1.,"door "+key)
		await go(origin+Vector3(0,0,1.1))
		await go(origin+Vector3(1.8,0,1.1))
		check(not demo.get_node("Snowfall").particles.visible,"shelter")
		await inspect("morozov/"+key)
		await go(origin+Vector3(0,0,1.1))
		# The sliding leaf is on the inner face of the wall.
		aim_at(origin+Vector3(1.52,1.35,3.25))
		keyboard(KEY_E)
		await ticks(21)
		check(demo.interiors.door_colliders[id].position.x<1.,"close "+key)
		check(stream.inside and stream.active!=null,"occupancy")
		aim_at(origin+Vector3(0,1.35,3.5))
		tap("USE")
		await ticks(19)
		await go(origin+Vector3(0,0,4.66))
		demo.world.rewind_sector()
		await ticks(21)
		check(stream.active==null,"closed culling")
		check(not stream.inside and demo.get_node("Snowfall").particles.visible,"outdoors")

func aurelia():
	check(city.travel(8),"aurelia")
	for i in 4:
		city.chapter.visit(i)
		var venue = city.chapter.nearby_venue()
		var o: Vector3 = venue.global_position
		var z: float = venue.front
		var path := [o+Vector3(0,0,z-2.4),o+Vector3(0,0,z+2.64)]
		if i==1:
			path.append(o+Vector3(-2.98,0,z+2.64))
		else:
			path.append(o+Vector3(2.14,0,z+2.64))
			path.append(o+Vector3(2.14,0,venue.back-2.22))
			path.append(o+Vector3(0,0,venue.back-2.22))
		await visit_path("aurelia/%d"%i,path)
	for tile in city.tiles.values():
		var g = tile.get_node_or_null("Gallery")
		if not g: continue
		var o: Vector3 = g.global_position
		var z: float = -g.title.position.z-.32
		var side := 1. if g.save_key.hash()%2 else -1.
		await visit_path("aurelia/"+g.save_key,[o+Vector3(0,0,z-2),o+Vector3(0,0,z+2.62),o+Vector3(side*4.65,0,z+2.62)])
		break

func xinhai():
	check(city.travel(9),"xinhai")
	for i in 4:
		var origin := Vector3(11926.+100.*i,0,0)
		var b := 1. if i%2 else -1.
		await visit_path("xinhai/%d"%i,[origin+Vector3(0,0,23.9*b),origin+Vector3(0,0,28*b),
			origin+Vector3(2.4,0,28*b),origin+Vector3(2.4,0,42.23*b)])
	await visit_path("xinhai/tea",[Vector3(11988,0,-303.68),Vector3(11980,0,-303.68)])
	for side in [-1.,1.]:
		await counter_at("xinhai/yard_%d"%side,Vector3(11980.-side*4.16,.901,300.+side*5.64),Vector3.FORWARD*side)

func noctis():
	check(city.travel(10),"noctis")
	for i in 3:
		city.night_city.visit(i)
		var origin := Vector3(16000.+100.*i,0,0)
		await visit_path("noctis/%d"%i,[origin+Vector3(0,0,77),origin+Vector3(0,0,82.67),origin+Vector3(3.9,0,82.67)])
		for side in [-1.,1.]:
			for j in 3:
				var key := "noctis/%d/market_%d_%d"%[i,side,j]
				await counter_at(key,origin+Vector3(17.19*side,1.086,78.+j*8.+side*.61),Vector3.LEFT*side)

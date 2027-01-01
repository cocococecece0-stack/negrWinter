extends "res://tools/interior_world/qualification.gd"
## Real Field controller from the landing through the shop, up and back down.
## A straight sweep complements go(): a wall-slide is not a clear aisle.
func cross_room(r,dest:Vector3):
	var delta:Vector3=r.to_global(dest)-p.global_position
	delta.y=0.
	var hit:=KinematicCollision3D.new()
	var blocked:bool=p.test_move(p.global_transform,delta,hit)
	if blocked:
		print("CONTACT ",r.id," from=",r.to_local(p.global_position)," toward=",dest," by=",hit.get_collider().get_path()," at=",r.to_local(hit.get_position()))
	check(not blocked,"capsule sweep "+str(dest))
	await go(r.to_global(dest))
	check(p.is_on_floor() and stream.active==r,"floor and lease during walk")

func passage(id:String):
	var landing:String=A.DOORS.find_key(id)
	if not await visit_home(id):
		check(false,"entrance "+id)
		return
	var r=stream.active
	var start:=Vector3(2.58,0,6.04)
	var seat:=Vector3(2.793,0,2.53)
	var window:=Vector3(2.87,0,1.18)
	check(stream.lease==id and demo.world.progress.get(A.SLOT)==id,"address")
	await cross_room(r,seat)
	await use_at(r.to_global(r.point(10)))
	await ticks(19)
	check(r.sofa.sitting and p.seat_owner==r.sofa,"sit")
	tap("USE")
	await ticks(45)
	check(not p.seat_owner and not r.sofa.sitting,"stand")
	await cross_room(r,window)
	await use_at(r.to_global(r.point(9)))
	await ticks(33)
	check(r.on(9) and r.blind.scale.y>.99,"curtain")
	check(demo.world.save_world(),"write from window")
	await cross_room(r,start)
	await cross_room(r,window)
	aim_at(r.to_global(r.point(9)))
	await ticks(3)
	tap("REWIND")
	await ticks(54)
	check(not r.on(9) and r.blind.scale.y<.1,"curtain rewind")
	await cross_room(r,start)
	await leave_home(r,landing)
	check(demo.world.save_world() and not demo.world.progress.has(A.SLOT),"save after release")
	print("PASSAGE ",id," end=",stream.zone," lease=",stream.lease," problems=",issues.size())

func _run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	Engine.physics_ticks_per_second=30 if "--30hz" in args else 60
	seed(16407)
	if not await launch_field(true):
		quit(1)
		return
	await unlock_for_route()
	for id in ["canal","workshop"]:
		await passage(id)
		if stream.lease: break
	print("PASSAGES hz=",Engine.physics_ticks_per_second," checks=",checks," issues=",issues)
	quit(int(not issues.is_empty()))

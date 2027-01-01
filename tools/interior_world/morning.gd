extends "res://tools/interior_world/front_door.gd"
## New slot via BootShell, repeated walks in and out, no position override
## after reaching the yard. The production light, lock and pastry encounter
## remain authoritative. No image capture.
const Bar=preload("res://native/interior_world/homes/espresso.gd")
const DOOR="morozov/north/demo/shop/door"

func _run():
	if not OS.is_debug_build() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	if not await launch_field(true):
		quit(1)
		return
	var origin:Vector3=demo.interiors.suites.shop.get_parent_node_3d().global_position
	await spawn(origin+Vector3(0,0,4.66))
	var stats:=[]
	var times:=1 if "--once" in OS.get_cmdline_user_args() else 10
	for i in times:
		await use_at(origin+Vector3(0,1.35,3.5))
		check(demo.interiors.door_colliders[DOOR].position.x>1.,"open shop")
		await go(origin+Vector3(0,0,2.308))
		check(stream.inside and stream.zone=="morozov/shop" and is_instance_valid(stream.espresso),"leased counter")
		if not stream.espresso: break
		var bar:Bar=stream.espresso
		var ref:WeakRef=weakref(bar)
		check(bar.global_position.distance_to(origin)<.002 and bar.get_node("PastryFronts").visible,"case in room coordinates")
		await go(origin+Vector3(-2.864,0,2.228))
		aim_at(origin+Bar.SWITCH)
		await ticks(4)
		var entry:Dictionary=stream.residence_action()
		check(entry.get("history","")==Bar.KEY,"bar in existing HUD")
		var before=demo.world.states.get(Bar.KEY,{}).get("active",false)
		check(not before,"empty on arrival")
		tap("USE")
		await ticks(25)
		check(bar.filled and bar.pour.visible and bar.crema.visible and bar.fill<1.,"espresso in progress")
		if i==0:
			await ticks(128)
			check(bar.fill==1. and bar.rising.visible and not bar.pour.visible,"full and steaming")
		aim_at(origin+Bar.SWITCH)
		await ticks(3)
		tap("REWIND")
		await ticks(8)
		check(not bar.filled and not bar.crema.visible and not bar.pour.visible and not bar.rising.visible,"cup rewind")
		await go(origin+Vector3(0,0,2.261))
		# The open slab is stowed behind the wall. Close it from indoors.
		await use_at(origin+Vector3(1.52,1.35,3.25))
		check(demo.interiors.door_colliders[DOOR].position.x<1.,"leaf shut")
		await use_at(origin+Vector3(0,1.35,3.5))
		await go(origin+Vector3(0,0,4.66))
		demo.world.rewind_sector()
		await ticks(17)
		check(demo.interiors.door_colliders[DOOR].position.x<1.,"close shop")
		check(not stream.active and not ref.get_ref() and not demo.world.objects.has(Bar.KEY),"release machine")
		check(demo.get_node("Snowfall").particles.visible,"back outdoors")
		stats.append([int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),OS.get_static_memory_usage()])
		print("MORNING ",i+1," ",stats[-1]," failures=",issues.size())
		if not issues.is_empty(): break
	if stats.size()>1:
		check(stats[-1][1]<=stats[1][1],"stable orphan count")
	print("MORNING_DONE visits=",stats.size()," checks=",checks," issues=",issues)
	quit(int(not issues.is_empty() or stats.size()!=times))

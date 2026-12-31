extends "res://tools/living_v4/scene.gd"
## Enter through the scenic BootShell. Approach is shortened to the outside
## of the real flat door. No unlocks or inventory are injected on this route.
const A=preload("res://native/interior_world/homes/addresses.gd")

func until(condition:Callable)->bool:
	var deadline:=Time.get_ticks_msec()+75000
	while Time.get_ticks_msec()<deadline:
		if condition.call(): return true
		OS.delay_msec(2)
		await process_frame
	return false

func button(front,key):
	await ticks(3)
	var b:Button=front.buttons[key]
	check(b.is_visible_in_tree() and not b.disabled,"title button "+key)
	var center:=b.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=1
		e.position=center
		e.pressed=down
		root.push_input(e,true)
		await process_frame

func launch_field(fresh:bool)->bool:
	if change_scene_to_file("res://native/core/boot/BootShell.tscn")!=OK: return false
	if not await until(func():return current_scene and current_scene.name=="BootShell" and is_instance_valid(current_scene.front)): return false
	var front=current_scene.front
	if fresh:
		check(front.active_record.state=="empty","unused slot")
		await button(front,"new")
		await button(front,"confirm")
		if not await until(func():return current_scene and current_scene.scene_file_path=="res://native/main.tscn" and current_scene.ready_to_play and current_scene.ui.menu==""): return false
		print("REAL_ENTRY ",current_scene.scene_file_path)
		await ticks(6)
		current_scene.ui.touch.press(KEY_M)
		check(current_scene.ui.menu=="map","native travel menu")
		current_scene.ui.touch.press(KEY_8)
	else:
		await button(front,"continue")
	if not await until(func():return current_scene and current_scene.has_node("Mission")): return false
	demo=current_scene
	p=demo.player
	city=demo.districts
	stream=p.interior_world
	touch=demo.get_node("TouchControls")
	manager=demo.causal.get_node("Neighborhood")
	await ticks(42)
	print("FIELD ",demo.scene_file_path," ",demo.save_slot," fresh=",fresh," zone=",stream.zone)
	return not demo.world.transient

func use_at(at:Vector3):
	aim_at(at)
	await ticks(3)
	tap("USE")
	await ticks(26)

func _run():
	if not OS.is_debug_build() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	if not await launch_field(true):
		push_error("BootShell new game did not reach the expedition")
		quit(1)
		return
	var origin:Vector3=demo.interiors.suites.flat01.get_parent_node_3d().global_position
	await spawn(origin+Vector3(0,0,4.66))
	await use_at(origin+Vector3(0,1.32,3.5))
	check(demo.interiors.door_colliders["morozov/north/demo/flat01/door"].position.x>1.,"street door")
	await go(origin+Vector3(0,0,1.1))
	await go(origin+Vector3(1.8,0,1.1))
	await go(origin+Vector3(1.89,0,2.722))
	await use_at(stream.active.to_global(A.entrance("panel")+Vector3(0,1.38,.12)))
	await ticks(19)
	if stream.zone!="home/panel":
		push_error("No bedroom "+str(issues))
		quit(1)
		return
	check(perform("panel","coffee"),"coffee request")
	await ticks(35)
	check(manager.kitchen.liquid.visible,"liquid shown")
	var room=stream.active
	await go(room.to_global(Vector3(3.57,0,5.25)))
	await use_at(room.to_global(room.LAMP))
	check(not room.lounge.visible,"switch")
	var slot:String=demo.save_slot
	check(demo.world.save_world(),"save")
	var previous:WeakRef=weakref(room)
	if not await launch_field(false) or stream.zone!="home/panel":
		push_error("Continue failed to restore the bedroom")
		quit(1)
		return
	room=stream.active
	check(previous.get_ref()==null and demo.save_slot==slot,"old room released, slot preserved")
	check(not room.lounge.visible and manager.kitchen.liquid.visible,"lamp and coffee persisted")
	await go(room.to_global(Vector3(3.57,0,5.25)))
	aim_at(room.to_global(room.LAMP))
	await ticks(4)
	tap("REWIND")
	await ticks(12)
	check(room.lounge.visible,"local rewind after load")
	await go(room.to_global(Vector3(2.58,0,6.01)))
	await use_at(room.to_global(room.EXIT))
	check(stream.zone=="morozov/flat01","downstairs")
	await go(origin+Vector3(1.8,0,1.1))
	await go(origin+Vector3(0,0,1.1))
	await go(origin+Vector3(0,0,4.66))
	check(not stream.inside and not demo.world.progress.has(A.SLOT),"street")
	check(demo.world.save_world(),"street save")
	if not await launch_field(false): check(false,"street continue")
	check(not stream.lease and not stream.inside,"no stale resume")
	print("FRONT_DOOR checks=",checks," issues=",issues)
	quit(int(not issues.is_empty()))

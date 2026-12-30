extends "res://tools/campaign/journey.gd"
## One uninterrupted run. Only input events ever affect the world.
var metres := 0.

func drag(index: int, point: Vector2, delta:=Vector2.ZERO):
	var motion := InputEventScreenDrag.new()
	motion.index=index
	motion.position=point
	motion.relative=delta
	root.push_input(motion,true)

func face(target: Vector3):
	var center: Vector2 = ui.size*Vector2(.78,.4)
	finger(center,true,4)
	assert(pad.look_index==4)
	for i in 24:
		var dir: Vector3 = (target-p.camera.global_position).normalized()
		var turn := Vector2(wrapf(p.rotation.y-atan2(-dir.x,-dir.z),-PI,PI),p.camera.rotation.x-asin(dir.y))
		if turn.length()<.003: break
		drag(4,center,turn.limit_length(.32)/(p.mouse_sensitivity*1.35*[.67,1.,1.42][ui.sense]))
		await process_frame
	finger(center,false,4)
	await sync()

func step_to(x: float,z: float,radius:=.23) -> bool:
	var target := Vector2(x,z)
	var here := Vector2(p.position.x,p.position.z)
	var anchor := here
	var run: Vector2=pad.ACTIONS.RUN*ui.size
	finger(ui.stick_pos,true,3)
	finger(run,true,2)
	for tick in rate*60:
		here=Vector2(p.position.x,p.position.z)
		var delta := target-here
		if delta.length()<radius: break
		if tick%18==17:
			if here.distance_to(anchor)<.15: break
			anchor=here
		if tick%15==0:
			var yaw: float=wrapf(p.rotation.y-atan2(-delta.x,-delta.y),-PI,PI)
			var point: Vector2=ui.size*Vector2(.78,.4)
			finger(point,true,4)
			drag(4,point,Vector2(yaw,p.camera.rotation.x).limit_length(.5)/(p.mouse_sensitivity*1.35*[.67,1.,1.42][ui.sense]))
			finger(point,false,4)
		var local: Vector3=p.global_basis.inverse()*Vector3(delta.x,0,delta.y).normalized()
		drag(3,ui.stick_pos+Vector2(local.x,local.z)*pad.stick_radius(ui.size))
		await process_frame
		var distance := here.distance_to(Vector2(p.position.x,p.position.z))
		assert(distance<1.0,"unexpected relocation")
		metres+=distance
	finger(ui.stick_pos,false,3)
	finger(run,false,2)
	await sync()
	var arrived := here.distance_to(target)<radius
	print("WALK ",p.global_position," -> ",target," ok=",arrived," offer=",story.cached.event," mission=",game.mission.stage)
	return arrived

func map_button(id: int):
	if not game.transit.opened:
		if c.active: await act("SKY")
		else: await tap(game.get_node("MissionHUD").explore_label.get_global_rect().get_center())
	assert(game.transit.opened)
	await tap(game.transit.entries[id].get_global_rect().get_center())
	await frames(8)
	await sync()
	print("MAP ",id," ",p.position," relay=",c.relay(id) if id<=8 else Vector3.ZERO)
	assert(c.district==id and not game.transit.opened)

func perform(cmd: PackedStringArray) -> bool:
	match cmd[0]:
		"go": return await step_to(float(cmd[1]),float(cmd[2]),float(cmd[3]) if cmd.size()>3 else .23)
		"look": await face(Vector3(float(cmd[1]),float(cmd[2]),float(cmd[3])))
		"crew":
			assert(story.companion.landed and story.companion.along>5.)
			print("QUAY passenger ",story.companion.along," m from ramp")
		"map": await map_button(int(cmd[1]))
		"relay":
			var goal: Vector3 = c.relay(c.district)
			return await step_to(goal.x,goal.z,1.)
		"use": await act(cmd[1] if cmd.size()>1 else "USE")
		"wait": await frames(int(float(cmd[1])*rate))
		"talk": await say(cmd[1],int(cmd[2]) if cmd.size()>2 else 0,cmd.size()>3)
		"person":
			for i in 20:
				var who=ui.book.person(int(cmd[1]))
				if not who: return false
				if story.cached.actor==who: return true
				var goal: Vector3=who.global_position
				print("PERSON ",goal)
				if not await step_to(goal.x,goal.z,1.8): return false
				await face(who.global_position+Vector3.UP*1.5)
				if story.cached.actor==who: return true
			return false
		"desk": await face(p.interior_world.active.to_global(p.interior_world.active.point(int(cmd[1]))))
		"station":
			for i in rate*40:
				if c.chapter.clock-c.chapter.exchange.arrival>=6.5: break
				await process_frame
			assert(story.aisle.active)
			await face(p.camera.global_position+Vector3.BACK*3.)
			finger(ui.stick_pos,true,3)
			drag(3,ui.stick_pos+Vector2.UP*pad.stick_radius(ui.size))
			await frames(rate)
			finger(ui.stick_pos,false,3)
			print("AISLE ",story.aisle.offset)
			assert(absf(story.aisle.offset.y-1.62)<.3)
			await tap(pad.ACTIONS.USE*ui.size)
			await frames(rate)
			assert(story.aisle.sit>.99)
			await face(p.camera.global_position+Vector3.LEFT*1.5+Vector3.BACK*.2)
		"home":
			assert(story.aisle.sitting)
			await tap(pad.ACTIONS.USE*ui.size)
			await frames(rate)
			assert(story.aisle.sit==0.)
			for i in rate*40:
				if c.chapter.direction==0: break
				await process_frame
			assert(c.chapter.direction==0 and p.is_physics_processing() and not story.aisle.active)
		_: return false
	return true

func _run():
	root.disable_3d=true
	await enter()
	assert(save.data.is_empty() and game.mission.stage==0)
	var steps = FileAccess.get_file_as_string("res://tools/campaign/footsteps.txt").strip_edges().split("\n")
	for instruction in steps:
		if instruction.is_empty() or instruction.begins_with("#"): continue
		print("NEXT ",instruction)
		var ok: bool=await perform(instruction.split(" ",false))
		assert(ok,instruction)
	assert(save.id()=="free" and save.ending()=="chorus" and entries==1)
	print("PASS continuous ",roundi(metres)," m ",save.ending()," loads=",entries)
	quit()

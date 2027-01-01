extends "res://tools/interior_world/residences.gd"
## Additional actions on the production route. Same prerequisites, doors,
## movement, trigger ray and HUD history as residences.gd.
func action(r,index:int):
	aim_at(r.to_global(r.point(index)))
	await ticks(2)
	var entry:Dictionary=stream.residence_action()
	check(entry.get("history","")==r.prefix+r.ACTIONS[index],r.id+" HUD "+str(index))
	await interact()
	check(r.on(index),r.id+" active "+str(index))

func back(r,index:int):
	aim_at(r.to_global(r.point(index)))
	await ticks(2)
	reverse()
	await ticks(5)
	check(not r.on(index),r.id+" targeted rewind "+str(index))

func furniture(r):
	var path:=[Vector3(1.46,0,4.85),Vector3(.033,0,4.618),Vector3(-.665,0,3.61)]
	if r.area==2:
		path=[Vector3(3.68,0,6.026),Vector3(5.86,0,6.026),Vector3(5.86,0,5.38)]
	for a in path: await go(r.to_global(a))
	aim_at(r.to_global(r.point(11)))
	await ticks(3)
	check(stream.residence_action().get("history","")==r.stock.id,"storage history")
	await interact()
	await ticks(38)
	check(r.stock.opened and r.stock.amount==1.,"leaf or drawer extended")
	aim_at(r.to_global(r.point(11)))
	await ticks(3)
	reverse()
	await ticks(40)
	check(not r.stock.opened and r.stock.amount==0.,"storage rewind")
	path.reverse()
	for a in path: await go(r.to_global(a))
	await go(r.to_global(Vector3(3.57,0,5.25)))

func visit(id:String):
	var landing:String=A.DOORS.find_key(id)
	await spawn(A.LANDINGS[id]-Vector3.UP*.93)
	await ticks(19)
	check(stream.zone==landing and stream.inside,"landing "+id)
	if stream.zone!=landing: return
	var origin:Transform3D=stream.active.global_transform
	var entry:=A.entrance(id)
	await go(origin*(entry+Vector3(0,0,1.94)))
	aim_at(origin*(entry+Vector3(0,1.37,.12)))
	await ticks(3)
	await interact()
	await ticks(36)
	check(stream.zone=="home/"+id,"entrance "+id)
	if stream.zone!="home/"+id: return
	var r=stream.active
	if id in ["panel","depot"]:
		var sample=preload("qualification.gd").roof_probe(demo,p,r)
		check(sample.present and sample.clear,"winter roof clearance "+id)
	await go(r.to_global(Vector3(3.57,0,5.25)))
	# A real opening, retaining the guard collider. The actual street geometry
	# behind the glass is streamed by the city, no second camera.
	check(r.find_children("*","SubViewport",true,false).is_empty(),"no reflection viewport")
	check(r.shell.material_override==r.finish and r.blind.material_override==r.finish,"shared material")
	if r.id=="attic":
		var board=resident.kitchen.attic_corner
		check(board.has_node("ArchivistJoinery") and board.cards.size()==6,"anchors frames")
		check(board.actual_ids.size()==demo.causal.db.anchors.size(),"no forged memories")
	await furniture(r)
	if r.id in ["panel","studio","bay"]:
		var work:=Vector3(5.62,0,5.17) if id=="studio" else Vector3(5.88,0,5.655)
		await go(r.to_global(work))
		await action(r,8)
		check(r.task_light.visible,"kitchen light")
		await back(r,8)
		check(not r.task_light.visible,"worktop dark")
		await action(r,12)
		check(r.kitchen_jet.visible and not r.running.visible,"independent kitchen mixer")
		await back(r,12)
		check(not r.kitchen_jet.visible,"kitchen water rewind")
		await go(r.to_global(Vector3(3.57,0,5.25)))
	if r.area==2:
		await action(r,8)
		check(r.task_light.visible,"reading lamp")
		await back(r,8)
	if r.area==3:
		var approach:=Vector3(5.94,0,1.43) if id=="attic" else Vector3(5.86,0,3.472)
		await go(r.to_global(Vector3(3.81,0,3.472)))
		await go(r.to_global(approach))
		await action(r,8)
		check(r.task_light.visible,"candle or wall lamp")
		await back(r,8)
		await go(r.to_global(Vector3(3.81,0,3.472)))
	await go(r.to_global(Vector3(3.81,0,4.15)))
	await go(r.to_global(Vector3(3.75,0,2.53)))
	await go(r.to_global(Vector3(2.793,0,2.53)))
	var eye:Vector3=p.camera.position
	aim_at(r.to_global(r.point(10)))
	await ticks(3)
	check(r.aim(p)==10 and stream.residence_action().get("history","!")=="","rest target")
	await interact()
	await ticks(35)
	check(p.seat_owner==r.sofa and r.sofa.sitting and p.camera.position.y<eye.y-.24,"settled")
	await interact()
	await ticks(35)
	check(not p.seat_owner and p.camera.position.distance_to(eye)<.03,"stand and eye")
	await go(r.to_global(Vector3(2.87,0,1.18)))
	await action(r,9)
	await ticks(55)
	check(r.blind.scale.y>.99 and r.sky_fill.light_energy<.20,"shade and window bounce")
	await back(r,9)
	await ticks(55)
	check(r.blind.scale.y<.1 and is_equal_approx(r.sky_fill.light_energy,r.bounce),"reopen")
	await go(r.to_global(Vector3(3.73,0,1.64)))
	if id=="depot":
		await action(r,8)
		check(r.task_light.visible,"bench light")
		await back(r,8)
	if not r.door:
		await go(r.to_global(Vector3(3.78,0,4.39)))
		await go(r.to_global(Vector3(3.57,0,5.25)))
	if r.door:
		await go(r.to_global(Vector3(3.62,0,1.64)))
		await action(r,4)
		check(r.strip.visible and r.mirror.get_shader_parameter("circuit")==1.,"illuminated trim")
		await action(r,2)
		await ticks(46)
		await go(r.to_global(Vector3(5.72,0,1.608)))
		await action(r,3)
		await ticks(22)
		check(r.running.visible and r.damp>.4 and r.lever.rotation.z>.5,"flow and handle")
		await back(r,3)
		check(not r.running.visible and r.film.visible and r.damp>0.,"residual film")
		await go(r.to_global(Vector3(6.87,0,1.48)))
		await action(r,7)
		await ticks(28)
		check(r.spray.visible and r.tray>.38 and r.screen.get_shader_parameter("wet")>0.,"screen and shower")
		sample(id+"_shower")
		await back(r,7)
		var wet:float=r.tray
		await ticks(12)
		check(r.spray_on==0. and r.tray>0. and r.tray<wet,"water off, screen drying")
		await go(r.to_global(Vector3(5.72,0,1.608)))
		await go(r.to_global(Vector3(3.62,0,1.64)))
		await back(r,2)
		await ticks(46)
		await back(r,4)
		check(not r.strip.visible and r.slide==0.,"closed, dark")
		await go(r.to_global(Vector3(3.81,0,4.15)))
		await go(r.to_global(Vector3(3.57,0,5.25)))
	var old:WeakRef=weakref(r)
	await go(r.to_global(Vector3(2.58,0,6.04)))
	aim_at(r.to_global(r.EXIT))
	await interact()
	await ticks(26)
	check(stream.zone==landing and not old.get_ref(),"return "+id)
	print("DOMESTIC ",id," ",issues)
	visited_homes+=1

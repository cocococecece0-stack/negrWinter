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
	await go(r.to_global(Vector3(3.57,0,5.25)))
	if r.door:
		await go(r.to_global(Vector3(3.81,0,4.15)))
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

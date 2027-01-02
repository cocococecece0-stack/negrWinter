extends "res://tools/qa/wave9_slot3/wave9_slot3_entry.gd"
## Disposable travel unlocks and initial approaches only. Never move an actor or
## set a meeting/rewind result. The walking leg uses the real movement axis.
var p
var field
var city
var contacts
var issues:=[]
var played:=[]
var slot:=""

func ticks(n:int):
	for i in n: await physics_frame

func bind_field():
	field=current_scene
	city=field.districts
	p=field.player
	contacts=p.life.citizens

func touch(name:String):
	var pad=field.get_node("TouchControls")
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.index=4
		event.position=root.get_visible_rect().size*pad.ACTIONS[name]
		event.pressed=down
		pad.handle_touch(event)

func aim(actor):
	p.camera.look_at(actor.global_position+Vector3.UP*1.34)
	p.ray.force_raycast_update()

func approach(where:Vector3):
	p.position=where+Vector3.UP*.98
	p.rotation=Vector3.ZERO
	p.camera.rotation=Vector3.ZERO
	p.velocity=Vector3.ZERO
	city.stream(p.position)
	await ticks(hz/2+4)

func problem(id:String,why:String):
	issues.append(id)
	print("FAIL ",id," ",why," at=",p.position," prompt=",p.life.prompt," live=",contacts.live.keys()," now=",contacts.now)

func guide(id:String):
	if not contacts.live.has(id):
		problem(id,"no actor")
		return
	var actor=contacts.live[id]
	var old:Dictionary=contacts.describe(id).memory
	for j in hz/3:
		aim(actor)
		await physics_frame
	aim(actor)
	var start:Vector3=actor.global_position
	print("INVITE ",id," ",p.global_position," -> ",start," ",contacts.select()," t=",contacts.now," rain=",p.life.climate.rainfall)
	touch("USE")
	await ticks(3)
	var record:Dictionary=contacts.describe(id).memory
	if not record.has("walk_v1"):
		problem(id,"no invitation "+str(record))
		return
	var dest:Vector3=contacts.sites[id].work if record.to_work else contacts.sites[id].home
	var dist:=0.
	var maximum:=0.
	var arrived:=false
	var min_space:=INF
	var stamp:=Engine.get_physics_frames()
	var last:Vector3=start
	var previous:Vector3=p.position
	for i in hz*39:
		if not is_instance_valid(actor):break
		var at:Vector3=actor.global_position
		if "--trace" in OS.get_cmdline_user_args() and i%(hz*3)==0:
			if id.begins_with("north"):
				var r=contacts.crowd
				var samples:=[]
				for x in [-.84,0.,.84]:
					var origin:Vector3=at+Vector3(x,.88,0.)
					var query:=PhysicsRayQueryParameters3D.create(origin,origin+Vector3.BACK*r.direction[0]*1.35,1)
					var hit:Dictionary=actor.get_world_3d().direct_space_state.intersect_ray(query)
					samples.append([hit.collider.get_path(),hit.position] if hit else [])
				print("LANE ",i," ",at," dir=",r.direction[0]," pause=",r.pause[0]," event=",actor.life_pause," shelter=",r.shelter[0]," yaw=",actor.rotation.y," rays=",samples)
			elif id.begins_with("plaza"):
				var flow=city.chapter.flow
				print("PLAZA ",i," ",at," ",p.position," ",flow.state[11]," aperture=",flow.visit.aperture)
		maximum=maxf(maximum,last.distance_to(at))
		last=at
		dist+=p.position.distance_to(previous)
		previous=p.position
		var rel:Vector3=at-p.position
		rel.y=0.
		min_space=minf(min_space,rel.length())
		aim(actor)
		# Stay between the door jambs until through the vestibule. Following
		# the guest's shoulder around the corner cuts across the wall.
		var wish:=rel
		if id.begins_with("plaza") and p.position.z>dest.z-12.5 and p.position.z<dest.z-3.7:
			wish.x=dest.x+1.85-p.position.x
			if i==hz*22 and "--trace" in OS.get_cmdline_user_args():
				for k in p.get_slide_collision_count():
					var hit=p.get_slide_collision(k)
					print("CONTACT ",hit.get_position()," ",hit.get_collider().get_path())
				for ix in range(-5,6):
					var o:=Vector3(dest.x+1.85+ix*.45,.52,dest.z-7.5)
					var probe:=PhysicsRayQueryParameters3D.create(o,o+Vector3.BACK*8.,1)
					var hit:Dictionary=p.get_world_3d().direct_space_state.intersect_ray(probe)
					print("FOYER ",ix," ",[hit.position,hit.collider.get_path()] if hit else [])
		var local:Vector3=p.global_basis.inverse()*wish.normalized()
		p.touch_move=Vector2(local.x,local.z)*clampf((rel.length()-1.48)*1.4,0.,1.)
		if i>hz*5 and at.distance_to(dest)<.45 and rel.length()<2.42 and contacts.select() and contacts._arrival():
			arrived=true
			break
		await physics_frame
	p.touch_move=Vector2.ZERO
	print("LEG ",id," ",record.walk_v1," m=",dist," max_step=",maximum," gap=",min_space," actor=",last," goal=",dest," s=",float(Engine.get_physics_frames()-stamp)/hz)
	if not arrived or start.distance_to(last)<.76 or maximum>1. or min_space<.6:
		problem(id,"physical arrival")
		return
	aim(actor)
	touch("USE")
	await ticks(7)
	if not contacts.describe(id).memory.get("shared",false):
		problem(id,"missing outcome")
		return
	played.append(id)
	if id=="north/0/0":
		var prior:WeakRef=weakref(field)
		var saved:Dictionary=contacts.describe(id).memory
		if not field.world.save_world() or not await boot(false):
			problem(id,"save/continue")
			return
		bind_field()
		var loaded:Dictionary=contacts.describe(id).memory
		if prior.get_ref()!=null or slot!=field.save_slot or saved.get("walk_v1")!=loaded.get("walk_v1") or not loaded.get("shared",false):
			problem(id,"Continue lost state "+str(loaded))
			return
		print("CONTINUED ",id," ",loaded," pos=",p.position)
		if not contacts.live.has(id):
			problem(id,"return contact")
			return
		actor=contacts.live[id]
		await approach(actor.global_position+Vector3.BACK*1.58)
	# Re-approach may be needed on Continue, never to complete the walking leg.
	aim(actor)
	await ticks(4)
	aim(actor)
	touch("REWIND")
	await ticks(6)
	var undone:Dictionary=contacts.describe(id).memory
	if undone.get("shared",true) or undone.get("walk_v1")!=record.walk_v1:
		problem(id,"undo reply "+str(undone))
		return
	aim(actor)
	touch("REWIND")
	await ticks(6)
	if contacts.describe(id).memory.get("time")!=old.get("time"):
		problem(id,"undo invitation")
		return
	print("REVERSED ",id," twice")

func run():
	if not OS.is_debug_build() or not "--disposable" in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	if not await boot(true): return
	bind_field()
	slot=field.save_slot
	field.mission._set_stage(3)
	field.mission._process(.016)
	field.get_node("MissionHUD").explore()
	city.signals=255
	field.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	assert(city.travel(0))
	await ticks(hz/2)
	var commuter=contacts.crowd.get_child(0)
	var pos:Vector3=commuter.global_position
	await approach(pos+Vector3.BACK*(1.6 if pos.z>28.5 else -1.65))
	await guide("north/0/0")
	if "--north-all" in OS.get_cmdline_user_args():
		for area in range(1,8):
			assert(city.travel(area))
			await ticks(hz/2)
			var side:=int(city.STOPS[area].x>0.)
			var guest=contacts.crowd.get_child(side)
			await approach(guest.global_position+Vector3.BACK*1.63)
			await guide("north/%d/%d"%[area,side])
		print("W11_NORTH ",hz," played=",played," issues=",issues)
		quit(int(not issues.is_empty() or played.size()!=8))
		return
	if "--north-only" in OS.get_cmdline_user_args():
		quit(int(not issues.is_empty()))
		return
	assert(city.travel(8))
	city.chapter.visit(1)
	await ticks(hz/2)
	var guest=city.chapter.walkers[11]
	await approach(guest.global_position+Vector3.RIGHT*1.05)
	await guide("plaza/1")
	assert(city.travel(9))
	await approach(Vector3(11980.,0.,-296.9))
	await ticks(hz/2)
	await guide("garden")
	assert(city.travel(10))
	for i in [1,2]:
		var bank:=-1. if i==1 else 1.
		await approach(Vector3(16000.+100.*i+14.8*bank,0.,78.+i*8.))
		await ticks(hz/2)
		await guide("court/%d"%i)
	assert(city.travel(0))
	await ticks(hz)
	if is_instance_valid(contacts.crowd.patrons.actor) or contacts.crowd.get_child_count()!=2: issues.append("unload")
	print("W11_MOMENTS ",hz," played=",played," issues=",issues)
	if issues.is_empty() and played.size()==5: print("W11_MOMENTS_PASS ",hz)
	quit(int(not issues.is_empty() or played.size()!=5))

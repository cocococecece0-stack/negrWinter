extends SceneTree
## Controlled placements in the real Atlas driveway. The resident uses the
## production walker, but this does not simulate an unscripted encounter.
func _initialize():call_deferred("run")

func run():
	assert("--disposable" in OS.get_cmdline_user_args() and not FileAccess.file_exists("user://tide.cfg"))
	root.disable_3d=true
	var g=load("res://native/main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.ui.toggle("")
	g.music.stop()
	var c=g.car
	var actor=preload("res://native/aurelia_walker.gd").new()
	actor.setup(Color("374955"),1,"Winter")
	g.add_child(actor)
	var count:=0
	for spec in c.Catalog.Fleet:
		c.Catalog.mount(c,c.Catalog.lookup(spec.key))
		for hz:int in [30,60]:
			var dt:=1./hz
			for sign_z:int in [-1,1]:
				c.park()
				c.position=Vector3(3.5,-.007,23.)
				c.heading=0.
				c.rotation=Vector3.ZERO
				c.occupied=true
				actor.global_position=c.global_position+Vector3(spec.extent.x-.03,0,sign_z*(spec.extent.z+1.19))
				c.velocity=sign_z*(-22. if sign_z<0 else -6.)
				for i in hz/2:
					c.step(dt,Vector3.ZERO,false,false)
					if c.handling.yielding:break
				var gap:float=absf(c.global_position.z-actor.global_position.z)-spec.extent.z
				print("STOP ",spec.key," ",hz," dir=",sign_z," gap=",gap," yielding=",c.handling.yielding," nearby=",c.walkers.nearby.size())
				assert(c.handling.yielding and c.velocity==0. and gap>=.299 and gap<.31)
				c.step(dt,Vector3(0,0,-sign_z),false,false)
				assert(absf(c.velocity)>.001 and not c.handling.yielding)
				count+=1
			actor.global_position=c.to_global(Vector3(-2.35,0,spec.seat.z-.064))
			c.velocity=0.
			assert(c.corridor(-1,c.position,false).is_empty())
			assert(not c.corridor(1,c.position,false).is_empty())
			actor.global_position.y+=4.
			assert(not c.corridor(-1,c.position,false).is_empty())
			for i in hz*4:c.step(dt,Vector3.ZERO,true,false)
			assert(not c.status().motor_on and not c.audio.active)
			for i in hz:c.step(dt,Vector3.FORWARD,false,false)
			assert(c.status().motor_on and c.velocity>1. and c.handling.rpm>200.)
			print("PRIORITY ",spec.key," ",hz," restart_mps=",c.velocity," rpm=",c.handling.rpm)
	actor.free()
	assert(not c.walkers.nearby.has(null))
	g.free()
	await process_frame
	print("PRIORITY_PASS stops=",count)
	quit()

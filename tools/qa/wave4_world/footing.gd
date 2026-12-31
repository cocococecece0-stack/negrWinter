extends SceneTree
const W=preload("res://native/world/wave4/geography.gd")
func _initialize(): call_deferred("run")
func run():
	var scene=load("res://native/morozov_destructible_demo.tscn").instantiate()
	scene.sandbox_run=true
	root.add_child(scene)
	scene.world.transient=true
	scene.mission._set_stage(3)
	scene.mission._process(.016)
	scene.transit.toggle()
	scene.transit.choose(0)
	var reach=scene.districts.country
	var p=scene.player
	p.position=Vector3(180.,-30.,7160.)-W.Geo.SHIFT[reach.frame]
	for j in 12: await physics_frame
	var count:=0
	for rate in [30,60]:
		Engine.physics_ticks_per_second=rate
		for deck in reach.sites.live.values():
			if not str(deck.name).begins_with("fish_stage_"): continue
			p.position=deck.to_global(Vector3(16.,1.4,0.))
			p.velocity=Vector3.ZERO
			p.rotation.y=deck.rotation.y
			for j in rate/2: await physics_frame
			var contacts:=0
			var exposure:=0
			var step_max:=0.
			for side:float in [-1.,1.]:
				for i in rate*6:
					var old:float=p.position.y
					p.touch_move=Vector2(side,0.)
					await physics_frame
					var q:Vector3=deck.to_local(p.position)
					assert(absf(q.z)<.27 and q.y>.51 and not p.touch_jump)
					step_max=maxf(step_max,absf(p.position.y-old))
					if absf(q.x)<8.:
						exposure+=1
						contacts+=int(p.is_on_floor())
					if q.x*side>(7. if side<0 else 15.9): break
				p.touch_move=Vector2.ZERO
				assert(deck.to_local(p.position).x*side>(7. if side<0 else 15.9))
			print("CONTACT ",rate," ",deck.name," ",contacts,"/",exposure," max ",step_max)
			assert(contacts==exposure and exposure>0 and step_max<.17)
			count+=1
	assert(count==4)
	scene.queue_free()
	for j in 5: await process_frame
	quit()

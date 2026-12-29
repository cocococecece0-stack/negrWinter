extends SceneTree
const G=preload("res://native/country/geo.gd")
func _initialize(): call_deferred("go")
func go():
	var d=load("res://native/morozov_destructible_demo.tscn").instantiate()
	d.sandbox_run=true
	root.add_child(d)
	d.mission._set_stage(3)
	d.mission._process(.016)
	d.transit.toggle()
	d.transit.choose(0)
	var p=d.player
	var c=d.districts
	var w=c.country
	var train=w.rail
	c.signals=255
	d.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_grid":7,"xinhai_canal":3},true)
	G.prepare()
	for i in [11,12]:
		var path:=G.tracks[i]
		for reverse in [false,true]:
			var j:=-5 if reverse else 4
			var dir:Vector3=(path[j+1]-path[j-1]).normalized()
			p.position=path[j]+Vector3.UP.cross(dir)*4.12+Vector3.UP*1.48-G.SHIFT[w.frame]
			for a in 4: await physics_frame
			assert(train.near,str(w.current()))
			assert(p.interact_aimed() and train.riding)
			assert(p.interact_aimed() and not train.riding)
			for a in 3: await physics_frame
			assert(p.interact_aimed() and train.riding)
			var start:Vector3=w.current()
			for a in 42:
				train.step(train.duration/43.)
				await physics_frame
				if a==20:
					w.snapshot()
					assert(d.world.progress.has(train.KEY))
			assert(train.riding and w.current().distance_to(start)>4400.)
			train.step(7.)
			for a in 5: await physics_frame
			assert(not train.riding and p.collision_mask==1 and p.passenger==null)
			assert(w.current().distance_to(path[4 if reverse else -5])<6.)
			print("TRAIN ",i," ",reverse," ",start," to ",w.current()," ",train.duration)
	d.queue_free()
	for i in 4: await process_frame
	print("REGIONAL PASS")
	quit()

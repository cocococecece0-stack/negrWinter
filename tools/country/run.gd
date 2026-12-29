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
	c.signals=255
	d.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_grid":7,"xinhai_canal":3},true)
	G.prepare()
	for line in [0,2,3,1,5,4]:
		var path:=G.tracks[line]
		for i in range(0,path.size(),21):
			p.position=path[i]+Vector3.UP*1.04-G.SHIFT[w.frame]
			p.velocity=Vector3.ZERO
			for j in 3: await physics_frame
			var q:Vector3=w.current()
			assert(G.xz(q).distance_to(G.xz(path[i]))<1.1,str([line,i,path[i],q]))
			var ray:=PhysicsRayQueryParameters3D.create(p.position,p.position-Vector3.UP*1.7,1)
			var hit=p.get_world_3d().direct_space_state.intersect_ray(ray)
			assert(not hit.is_empty(),str([line,i,q]))
			assert(w.cells.size()<=240)
		print("LINE ",line," ",w.frame," ",w.current()," sectors ",w.cells.size()," peak ",w.peak)
	d.queue_free()
	for i in 4: await process_frame
	print("ROAD PASS")
	quit()

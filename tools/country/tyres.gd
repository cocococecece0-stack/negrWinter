extends SceneTree
## Continuous geometric sweep, not an autopilot or a frame-rate benchmark.
## Advance the production road solver in <= 45 cm steps with its normal hull.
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
	w._vehicle()
	var t=w.tour
	var failures:=0
	var n:=0
	for line in [0,2,3,1,4,6,7,8,9]:
		var path:PackedVector3Array=G.tracks[line].duplicate()
		if "--return" in OS.get_cmdline_user_args(): path.reverse()
		var start:=0
		var end:=path.size()-1
		if line==1:
			if "--return" in OS.get_cmdline_user_args(): start=4
			else: end-=4
		p.position=path[start]+Vector3.UP*1.-G.SHIFT[w.frame]
		for j in 4: await physics_frame
		t.position=path[start]
		var last_update:Vector3=t.position
		for i in range(start,end):
			if last_update.distance_to(t.position)>48.:
				p.position=t.global_position+Vector3.UP*.94
				p.velocity=Vector3.ZERO
				for j in 2: await physics_frame
				last_update=t.position
			var v:=path[i+1]-path[i]
			v.y=0.
			var pieces:=ceili(v.length()/.45)
			for step in pieces:
				var delta:Vector3=path[i].lerp(path[i+1],float(step+1)/pieces)-t.position
				delta.y=0.
				if not t._advance(delta,atan2(-v.x,-v.z)):
					if failures<25: print("BLOCK ",line," ",i," ",t.position," frame ",w.frame," ",t.get_world_3d().direct_space_state.intersect_shape(t.probe,1))
					failures+=1
					t.position=path[i+1]
					break
				n+=1
		print("SWEEP ",line," ",n," samples ",failures," blocks, frame ",w.frame)
	d.queue_free()
	for i in 4: await process_frame
	print("TYRES ",n," tests, ",failures," obstructions")
	quit(1 if failures else 0)

extends SceneTree
## Reproducible 150 km/h contact & streaming stress. Guide the real four-wheel
## contact solver at a constant stationing speed; do not change GT top speed.
const G=preload("res://native/country/geo.gd")
const SPEED=150./3.6

func _initialize(): call_deferred("run")
func run():
	var d=load("res://native/morozov_destructible_demo.tscn").instantiate()
	d.sandbox_run=true
	root.add_child(d)
	d.mission._set_stage(3)
	d.mission._process(.016)
	d.transit.toggle()
	d.transit.choose(0)
	var c=d.districts
	var w=c.country
	var p=d.player
	p.set_physics_process(false)
	c.signals=255
	d.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_grid":7,"xinhai_canal":3},true)
	G.prepare()
	w._vehicle()
	var gt=w.tour
	var runs:=0
	var peak:=0
	var before:=0
	var tick_times:=[]
	# Four crossings, alternating east and west bridge and direction.
	for rate:int in [30,60]:
		Engine.physics_ticks_per_second=rate
		for lane in [0,4]:
			var path:PackedVector3Array=G.tracks[lane].duplicate()
			if rate==60: path.reverse()
			p.position=path[0]+Vector3.UP-G.SHIFT[w.frame]
			p.velocity=Vector3.ZERO
			for i in 12: await physics_frame
			gt.position=path[0]
			var metres:=0.
			var station:=0
			var end:=0.
			var samples:=0
			var peak_delta:=0.
			var initial:int=w.frame
			var ground:int=0
			var times:=[]
			var total:=0.
			for j in range(1,path.size()): total+=path[j].distance_to(path[j-1])
			var old_sector:Vector2i=w.center
			var handoffs:=0
			while metres<total-.002:
				metres=minf(total,metres+SPEED/rate)
				while station+2<path.size() and metres-end>path[station+1].distance_to(path[station]):
					end+=path[station+1].distance_to(path[station])
					station+=1
				var a:=path[station]
				var v:=path[station+1]-a
				var expected:=a+v*((metres-end)/v.length())
				var delta:Vector3=expected-gt.position
				delta.y=0.
				var y0:float=gt.position.y
				assert(gt._advance(delta,atan2(-v.x,-v.z)),str([lane,rate,station,expected,gt.position]))
				peak_delta=maxf(peak_delta,absf(gt.position.y-y0))
				assert(absf(gt.position.y-expected.y)<.38,str([expected,gt.position]))
				p.position=gt.global_position+Vector3.UP*.95
				p.velocity=v.normalized()*SPEED
				var tic:=Time.get_ticks_usec()
				await physics_frame
				times.append(Time.get_ticks_usec()-tic)
				if old_sector!=w.center:
					old_sector=w.center
					handoffs+=1
				assert(G.xz(w.current()).distance_to(G.xz(expected))<.08)
				var key:=G.key(G.xz(expected))
				assert(w.cells.has(key) and w.cells[key].step==5)
				assert(w.jobs.size()<=3 and w.cells.size()<=240)
				peak=maxi(w.cells.size(),peak)
				var ray:=PhysicsRayQueryParameters3D.create(p.position,p.position-Vector3.UP*1.53,1)
				var result=p.get_world_3d().direct_space_state.intersect_ray(ray)
				assert(not result.is_empty())
				if absf(result.position.y-gt.global_position.y)<.26: ground+=1
				samples+=1
			assert(ground==samples and w.frame!=initial and handoffs>=4)
			assert(peak_delta<.31,str(peak_delta))
			runs+=1
			times.sort()
			tick_times.append_array(times)
			print("ROAD150 ",rate," Hz road=",lane," m=",snappedf(total,.1)," contacts=",ground," sectors=",handoffs," max_dy=",snappedf(peak_delta,.001)," tick_p95_ms=",times[floori(times.size()*.95)]*.001)
			assert(c.travel(0))
			p.position=Vector3(40,.93,30)
			p.velocity=Vector3.ZERO
			for j in 90:
				await physics_frame
				if w.jobs.is_empty() and w.cells.is_empty(): break
			assert(w.cells.is_empty() and w.flora.plots.is_empty() and w.flora.floor_cover.bank.is_empty() and w.jobs.is_empty())
			assert(w.sites.live.is_empty() and not w.water.visible and not w.ridges.visible)
			var after:int=c.get_child_count()
			if before>0: assert(after<=before+2,str([before,after]))
			before=after
	print("STREAM PASS runs=",runs," contacts=",tick_times.size()," peak_cells=",peak," uploads=",w.uploads," max_mesh_upload_us=",w.peak)
	d.queue_free()
	for i in 5: await process_frame
	quit()

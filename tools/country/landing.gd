extends SceneTree
## At both ends use the real character capsule, fixed-step movement, floor snap
## and active country colliders. No jumping, velocity overrides or per-step warp.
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
	var w=d.districts.country
	var p=d.player
	G.prepare()
	p.position=Vector3(180.,-30.,7160.)-G.SHIFT[w.frame]
	for j in 12: await physics_frame
	var count:=0
	for rate in [30,60]:
		Engine.physics_ticks_per_second=rate
		for id in w.sites.live:
			var deck=w.sites.live[id]
			if not str(deck.name).begins_with("fish_stage_"): continue
			var start:Vector3=deck.to_global(Vector3(16.,1.4,0.))
			p.velocity=Vector3.ZERO
			p.position=start
			p.rotation.y=deck.rotation.y
			for j in rate/2: await physics_frame
			var lowest:=100.
			var highest_change:=0.
			var on_deck:=0
			for direction:float in [-1.,1.]:
				for step in rate*6:
					var prev:=float(p.position.y)
					p.touch_move=Vector2(direction,0.)
					await physics_frame
					var q:Vector3=deck.to_local(p.position)
					lowest=minf(lowest,q.y)
					highest_change=maxf(highest_change,absf(p.position.y-prev))
					assert(absf(q.z)<.27 and q.y>.51 and not p.touch_jump,str([id,rate,q]))
					if absf(q.x)<8. and p.is_on_floor(): on_deck+=1
					if (q.x<-7. and direction<0.) or (q.x>15.9 and direction>0.): break
				p.touch_move=Vector2.ZERO
				var end:Vector3=deck.to_local(p.position)
				assert(end.x<-7. if direction<0. else end.x>15.9,str([rate,id,direction,end]))
			assert(on_deck>rate*4 and highest_change<.17)
			count+=1
			print("LANDING ",id," Hz ",rate," floor ticks ",on_deck," minimum centre ",lowest," max step ",highest_change)
	assert(count==4)
	d.queue_free()
	for j in 4: await process_frame
	print("LANDINGS PASS ",count," walks, both directions")
	quit()

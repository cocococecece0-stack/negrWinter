extends "res://tools/rendering_v4/civil_boot.gd"
## One blank slot per case. Select the reproducible world seed, not the
## weather mode, hour or optics. Advance the QA ledger only between events.
const CASES=preload("synoptic_playback.gd").EXAMPLES
var thunder_hooks:=0
var delayed:=0
var displaced:=false
var lifted:=false
var fell:=false

func journey():
	var name:=arg("case")
	var selected:=[]
	for r in CASES:
		if r[3]==name:selected=r
	assert(not selected.is_empty())
	unlock()
	var band:int=selected[0]
	var key:int=selected[2]
	var slot:int=selected[1]
	var db=game.causal.db
	var c=director.climate
	game.world.progress.front_seed=key
	c.state.sequence=float(key)*TAU/65536.
	c.clock.worker.sequence=c.state.sequence
	var district:int=[0,8,9,10][band]
	assert(city.travel(district))
	var p=game.player
	if band==2:
		p.position=city.point(9)+Vector3(-144,1.08,15)
		p.rotation=Vector3.ZERO
		city.stream(p.position)
	await wait(10)
	director.thunder_strike.connect(func(delay,at):assert(delay>0. and at.is_finite());thunder_hooks+=1)
	c.daylight.thunder.connect(func(_point):delayed+=1)
	var peak:=0.
	var reached:=false
	var time:=0.
	var stop:=false
	var probe:=-1
	var fx=director.fx
	var prev_id:=""
	var start:=slot*Plan.WINDOW
	var first:=0
	var blade:=0.
	while float(db.tick)/60.<start+107.:
		time=float(db.tick)/60.-start
		# Sample the solar shoulder and the lightning window at 30 Hz.
		var close:bool=(time>70. and time<104. and name in ["storm","chrono_storm"]) or (time>39. and time<76. and name=="sunshower")
		if not close and not fx.hold and fx.release_time<=0.:db.advance(.43)
		await wait(1)
		first+=1
		assert(first<4200 and not paused)
		var info:Dictionary=director.air_sample()
		if info.preset!=prev_id:
			print("NATURAL ",db.tick," ",info.region_id," ",info.preset," manual=",info.manual)
			prev_id=info.preset
		if time<0. or info.preset!=name:continue
		assert(not info.visual_only and not info.manual and info.outlook.slot==slot and director.photo.token==0)
		reached=true
		var m:Dictionary=director.light.mix_state
		match name:
			"storm","chrono_storm":
				peak=maxf(peak,m.pulse)
				blade=maxf(blade,m.gold if name=="chrono_storm" else m.air.y)
			"aurora":peak=maxf(peak,m.aurora)
			"sunshower":peak=maxf(peak,m.rainbow)
			"eclipse":peak=maxf(peak,m.eclipse)
			"blizzard":peak=maxf(peak,m.air.z)
			"held_rain":
				if info.chrono_stop:
					stop=true
					assert(c.showers.current.speed_scale==0.)
					peak=maxf(peak,float(fx.visible_drops))
					if probe<0:
						var eye:Vector3=p.camera.global_position
						var dist:=INF
						for j in fx.limit:
							if fx.particles[j].y==7. and fx.particles[j].w>0. and eye.distance_to(fx.positions[j])<dist:
								probe=j
								dist=eye.distance_to(fx.positions[j])
						assert(probe>=0)
						# Bring the actual camera close to one of the simulated drops.
						p.set_physics_process(false)
						p.position+=fx.positions[probe]-eye+Vector3.RIGHT*.36
					displaced=displaced or fx.diverted>0
				elif stop and probe>=0:
					lifted=lifted or fx.momentum[probe].y>.1
					fell=fell or (lifted and fx.momentum[probe].y<-.1)
	print("NATURAL_RESULT ",name," key=",key," slot=",slot," peak=",peak," second=",blade," av=",thunder_hooks,"/",delayed," drop=",[displaced,lifted,fell])
	assert(reached and peak>.05)
	if name in ["storm","chrono_storm"]:assert(peak>.72 and blade>.05 and thunder_hooks>0 and delayed==thunder_hooks)
	if name=="held_rain":assert(stop and displaced and lifted and fell)
	finished=true

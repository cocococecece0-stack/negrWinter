extends "res://tools/interface/journey.gd"
## Two independent starts. After boarding, feed only the stock GT input axes.
## No position, heading, physics, collision or streamed-world edits en route.
const B=preload("res://native/country/geo.gd")
var c
var field
var reach
var path:=PackedVector2Array()
var index:=0
var bend:=INF
var lateral:=0.
var remaining:=INF

func pursuit(point:Vector2,look:float) -> Vector2:
	var at:=Vector2.INF
	var nearest:=INF
	for i in range(index,mini(path.size()-1,index+5)):
		var p:=Geometry2D.get_closest_point_to_segment(point,path[i],path[i+1])
		var dist:=point.distance_to(p)
		if dist<nearest:
			index=i
			at=p
			nearest=dist
	lateral=maxf(lateral,nearest)
	bend=INF
	var goal:=path[-1]
	var along:=0.
	var heading:=path[index].direction_to(path[index+1])
	for i in range(index+1,path.size()):
		var seg:=at.distance_to(path[i])
		if along<look and along+seg>=look: goal=at.move_toward(path[i],look-along)
		along+=seg
		if i+1<path.size() and heading.dot(path[i].direction_to(path[i+1]))<.79:
			bend=minf(bend,along)
		at=path[i]
		if along>72.: break
	remaining=along
	return goal

func run():
	assert("--interactive" in OS.get_cmdline_user_args() and "--disposable" in OS.get_cmdline_user_args())
	var render:bool="--draw-world" in OS.get_cmdline_user_args()
	var canal:bool="--x" in OS.get_cmdline_user_args()
	root.disable_3d=true
	await boot()
	await press("new")
	await press("confirm")
	await frames(6)
	game=current_scene
	pad=game.ui.touch
	pad.press(KEY_M)
	pad.press(KEY_8)
	await frames(10)
	game=current_scene
	pad=game.get_node("TouchControls")
	field=pad.overlay
	c=field.chart
	var d=game.districts
	reach=d.country
	var p=game.player
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.transit.toggle()
	game.transit.choose(0)
	d.signals=255
	game.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	if canal:
		assert(d.travel(9,Vector3(12002.1,1,32)))
		p.rotation.y=PI
	else:
		p.position=Vector3(-1998,1,6033)
		p.rotation.y=PI
	await frames(20)
	assert(reach.call_car())
	assert(p.interact_aimed() and reach.driving())
	var t=reach.tour
	var gap:=Rect2(11994,-6,12,12)
	var target:=Vector2(12000,-48) if canal else B.xz(B.tracks[2][12])
	var finish:=target+B.xz(B.SHIFT[2]) if canal else target
	field.open("ATLAS")
	await frames()
	assert(paused)
	field.choose("FIND")
	field.atlas.search.text="Синьхай 12000 -48" if canal else ("%.3f %.3f"%[target.x,target.y])
	await frames()
	assert(field.atlas.visible_rows.size()==1)
	await tap(field.regions.POI0.get_center())
	assert(c.route.size()>1,c.gps.why)
	if canal:
		assert(c.gps.metres<82.)
		assert(field.hub.publish([],[],[gap]))
		assert(c.gps.metres>500.)
		for i in range(1,c.route.size()):
			assert(not c.overland.intersects(c.route[i-1],c.route[i],gap.grow(1.2)))
	for q in c.overland.world:
		if path.is_empty() or path[-1].distance_to(q)>.1: path.append(q)
	print("START ",reach.current()," → ",finish," ",c.gps.metres," m ",path.size()," ",path.slice(-14))
	assert(path[-1].distance_to(finish)<2.)
	await frames()
	assert(field.regions.has("START"))
	var button:Vector2=field.regions.START.get_center()
	touch(1,button,true)
	touch(1,button,false)
	assert(not paused and reach.driving() and not field.atlas)
	if render:
		root.disable_3d=false
		p.touch_move=Vector2.UP
		await frames(12)
		var calls:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		print("HOST_VIEW ",root.size," ",RenderingServer.get_current_rendering_method()," GT ",t.metres," calls ",calls," ",c.gps.cue)
		assert(t.metres>0. and t.camera.current and not field.atlas and not paused and calls>10)
		game.queue_free()
		await frames(7)
		quit()
		return
	var prev:=B.xz(reach.current())
	var stall:=0
	var frames_seen:={}
	var furthest:=0.
	var audited:=false
	for tick in 13800:
		await physics_frame
		var q:=B.xz(reach.current())
		furthest=maxf(furthest,q.distance_to(prev))
		assert(furthest<.6,str([tick,prev,q]))
		prev=q
		frames_seen[reach.frame]=true
		assert(reach.driving() and t.camera.current)
		if tick%8==0:
			assert(c.overland.destination.distance_to(finish)<.02)
			assert(c.overland.world and c.overland.world[-1].distance_to(finish)<1.,c.gps.why)
			assert(c.route and c.gps.why.is_empty(),c.gps.why)
			var latest:=B.xz(reach.current())
			# Field sync is at 8 Hz. Compare world metres, never a stale chart.
			assert(c.overland.world[0].distance_to(latest)<8.,str([tick,latest,c.overland.world[0]]))
		if not audited and (reach.outside and t.metres>155. and (reach.jobs or t.metres>500.) or canal and t.metres>155. and (reach.jobs or t.metres>360.)):
			audited=true
			await pause_on_route()
		if canal: assert(not gap.grow(1.2).has_point(q-B.xz(B.SHIFT[2])))
		var v:float=t.car.velocity
		var look:=clampf(6.+.32*v,6.,14.)
		var dir:=pursuit(q,look)-q
		var err:=wrapf(atan2(-dir.x,-dir.y)-t.car.heading,-PI,PI)
		var steer:=clampf(-2.*sin(err)*6.6/look*maxf(1.,v/7.)*1.27,-1.,1.)
		var speed:=minf(16.,minf(sqrt(24.+13.*maxf(0.,bend-9.)),sqrt(12.*maxf(0.,remaining-1.5))))
		var throttle:=clampf((sqrt(.1296+.128*speed)-.36)/1.28,0.,1.)
		if v>speed+.45: throttle=-1.
		if tick%300==0: print("GT ",tick," ",q," v=",snappedf(v,.1)," yaw=",t.car.heading," ",index," ",c.gps.metres," ",c.gps.why)
		if q.distance_to(finish)<4. and v<.3: break
		stall=stall+1 if v<.1 else 0
		assert(stall<55,str(["stalled",q," heading ",t.car.heading," index ",index, " ",path.slice(index,index+4)]))
		p.touch_move=Vector2(steer,-throttle)
	pad.reset_touches()
	assert(prev.distance_to(finish)<4. and t.car.velocity<.3)
	assert(frames_seen.has(2) if canal else frames_seen.has(0) and frames_seen.has(1))
	var gps=c.overland
	assert(audited and gps.path_builds<=8 and gps.trims>120)
	print("REUSE paths=",gps.path_builds," graphs=",gps.graph_builds," advances=",gps.trims," deviations=",gps.deviations)
	print("TRIP_PASS ",prev," GT metres=",t.metres," frames=",frames_seen," max step=",furthest," max lateral=",lateral)
	game.queue_free()
	await frames(8)
	quit()

func pause_on_route():
	field.open("PAUSE")
	await frames()
	assert(paused and field.atlas.wide)
	field.choose("HOME")
	await frames()
	var at:Vector2=field.map_start
	var a:=at-Vector2(78,0)
	var b:=at+Vector2(78,0)
	var samples:=[]
	touch(4,a,true)
	touch(7,b,true)
	for i in 24:
		var t:=Time.get_ticks_usec()
		var shift:=Vector2(4.,cos(i*.25)*2.)
		b+=shift
		drag(7,b,shift)
		await process_frame
		samples.append(Time.get_ticks_usec()-t)
	touch(4,a,false)
	touch(7,b,false)
	assert(field.atlas.fingers.is_empty())
	samples.sort()
	print("IN_ROUTE world=",reach.current()," cells=",reach.cells.size()," jobs=",reach.jobs.size()," gesture_us=",samples[11],"/",samples[22],"/",samples[-1])
	var button:Vector2=field.regions.CLOSE.get_center()
	touch(1,button,true)
	touch(1,button,false)
	assert(not paused and reach.driving() and not field.atlas)

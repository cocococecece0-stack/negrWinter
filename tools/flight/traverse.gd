extends "res://tools/flight/pilot.gd"
## Closed-loop replay. Only keyboard events after the normal Noctis departure.
var keys:={}
var ram_peak:=0
var frame_order:=[]
var physics_us:Array[int]=[]
var start_time:=0
var last_tick:=0
var lift:=false

func set_key(code:int,down:bool):
	if keys.get(code,false)==down:return
	key(code,down)
	keys[code]=down

func leg(id:String,target:Vector3)->bool:
	var radius:=55.
	var started:=steps
	var distance:=Geo.xz(at()-target).length()
	var timeout:=int((distance/25.+35.)*hz)
	for tick in timeout:
		var p:=at()
		var offset:=Geo.xz(target-p)
		if offset.length()<radius:
			print("REACHED ",id," at=",p," within=",offset.length()," t=",steps/float(hz)," AGL=",f.agl," cells=",game.districts.country.cells.size())
			return true
		var course:=atan2(-offset.x,-offset.y)
		var error:=angle_difference(f.heading+f.turn_rate*.139,course)
		set_key(KEY_A,error>.034)
		set_key(KEY_D,error<-.034)
		if p.y<319.: lift=true
		if p.y>336.: lift=false
		set_key(KEY_SPACE,lift)
		set_key(KEY_SHIFT,absf(error)<.9)
		set_key(KEY_W,absf(error)<1.9)
		await process_frame
		sample()
		var chart:int=game.districts.country.frame
		if frame_order.is_empty() or frame_order.back()!=chart:
			frame_order.append(chart)
			print("SHIFT ",chart," ",at()," t=",steps/float(hz)," v=",f.measured.length())
		var now:=Time.get_ticks_usec()
		if last_tick: physics_us.append(now-last_tick)
		last_tick=now
		if tick%hz==0:
			ram_peak=maxi(ram_peak,OS.get_static_memory_usage())
			if tick%(hz*30)==0: print("LEG ",id," ",p," static=",OS.get_static_memory_usage()," wind=",wind)
		if not air() or failed>4: break
	print("LOST ",id," at=",at()," frame=",frame_order," ticks=",steps-started)
	return false

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	await prepare()
	assert(scene_id==10)
	Geo.prepare()
	launch()
	key(KEY_SPACE,true)
	await hold(7.)
	key(KEY_SPACE,false)
	start_time=Time.get_ticks_usec()
	var list:=[1,8,12,3,9,2,6,11,88,0,7,-1]
	var extended:bool="--long" in OS.get_cmdline_user_args()
	if extended: list.append_array([4,9,3,8,10])
	if "--short" in OS.get_cmdline_user_args(): list=[1,10]
	for i in list:
		var spot:=Vector3.ZERO
		var label:=""
		if i==-1:
			spot=Vector3(-2000,0,5800)
			label="Морозов"
		elif i in [9,88,10]:
			var index:=2 if i==9 else 1 if i==88 else 3
			var centre:Vector2=Geo.CITY[index].get_center()
			spot=Vector3(centre.x,0.,centre.y)
			label=["","Аурелия","Синьхай","Ноктис"][index]
		else:
			var path:PackedVector3Array=Geo.tracks[i]
			spot=path[path.size()/2]
			if i in [6,8]:spot=path[-1]
			label=Geo.LANDMARKS[i]
		if not await leg(label,spot):
			check(false,"continuity")
			break
	if not "--short" in OS.get_cmdline_user_args() and not failed:
		var expected:=[3,0,2,0,1,0]
		if extended:
			expected.append_array([2,0,3])
			check(flying_time>=600.,"10 min")
		check(frame_order==expected,"charts")
	for k in keys.keys():set_key(k,false)
	check(max_step<79./hz+.08,"no position reset")
	physics_us.sort()
	if physics_us.size()>10:
		print("HEADLESS wall_us p50=",physics_us[physics_us.size()/2]," p95=",physics_us[int(.95*physics_us.size())]," p99=",physics_us[int(.99*physics_us.size())]," peak_static=",ram_peak," chart=",frame_order," wall_s=",(Time.get_ticks_usec()-start_time)/1e6)
	if air():await land()
	print("DIVERT ",f.diversions)
	check(max_step<79./hz+.08,"no position reset through flare")
	await finish()

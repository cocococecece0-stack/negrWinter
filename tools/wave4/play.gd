extends SceneTree
## Interaction/collider probes at authored coordinates. Unlock fixtures isolate
## coverage from story traversal; this is not a claim of a full story playthrough.
const G=preload("res://native/country/geo.gd")
var miss:=[]
var hits:=0
var checks:=0
var game
var core
var actor
var city
var pad

func _initialize():
	Engine.physics_ticks_per_second=30 if "--hz30" in OS.get_cmdline_user_args() else 60
	call_deferred("run")

func step(n:int):
	for i in n: await physics_frame

func tap(key:String):
	pad.overlay.sync()
	var point:Vector2=pad.ACTIONS[key]*root.get_visible_rect().size
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=3
		e.position=point
		e.pressed=down
		pad.handle_touch(e)

func probe(id:String):
	var row:Dictionary=core.network.zones[id]
	var axis:Vector3=row.along
	var p:Vector3=row.point
	if row.chart==-1:
		city.country.resume({"version":1,"x":p.x,"z":p.z,"frame":0,"gt":false,"yaw":0.})
		await step(7)
		p-=G.SHIFT[city.country.frame]
	else:
		city.stream(p)
	actor.position=p+Vector3.UP*1.04+axis.cross(Vector3.UP)*(-2.35 if id=="corridors.axis.05" else 2.35)
	actor.velocity=Vector3.ZERO
	await step(15)
	core.refresh()
	checks+=1
	if not core.live.has(id):
		print("ABSENT ",id," world ",row.point," actor ",actor.position," active ",core.region)
		miss.append(id)
		return
	var obj=core.live[id]
	actor.camera.look_at(obj.position+Vector3.UP*.98)
	await step(2)
	if actor.aimed_id()!=id:
		print("OCCLUDED ",id," by ",actor.ray.get_collider()," actor ",actor.position," obj ",obj.position)
		miss.append(id)
		return
	if id=="morozov.stop.0": tap("BREAK")
	else: actor.damage_aimed()
	await step(3)
	if obj.stage!=1:
		print("NO EVENT ",id," hit ",actor.aimed_id()," stage ",obj.stage)
		miss.append(id)
		return
	assert(obj.panels[0].disabled and not obj.panels[1].disabled)
	assert(core.get_projection("dispatch",id).phase=="dispatch")
	assert(not pad.overlay.chart.gps.closures.is_empty())
	assert(core.responders.has(id))
	var seq0:int=core.db.seq
	assert(core.inspect(id) and core.db.seq==seq0)
	core.clear_preview()
	var event:String=core.last_hit(id)
	if id=="morozov.stop.0":
		var start:Vector3=core.responders[id].position
		await step(Engine.physics_ticks_per_second*3)
		assert(start.distance_to(core.responders[id].position)>3.)
		assert(game.world.save_world() and game.world.load_world())
		assert(core.last_hit(id)==event)
		await step(3)
		actor.camera.look_at(obj.position+Vector3.UP*.97)
		tap("REWIND")
	elif id=="xinhai.pier.0":
		core.db.advance(120.)
	else: assert(actor.rewind_aimed())
	await step(3)
	assert(obj.stage==0 and not obj.panels[0].disabled and core.responders.is_empty())
	assert(core.get_projection("dispatch",id).is_empty())
	assert(core.live.size()<=core.MAX_LIVE)
	hits+=1
	print("ZONE ",id," y=",obj.position.y," tick=",core.db.tick)

func run():
	assert("--disposable" in OS.get_cmdline_user_args() and OS.get_environment("XDG_DATA_HOME")!="")
	root.disable_3d=true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await step(6)
	game=current_scene
	assert(game.causal.network.zones.size()==6)
	game.command(KEY_M)
	game.command(KEY_8)
	await step(9)
	game=current_scene
	core=game.causal
	actor=game.player
	city=game.districts
	pad=game.get_node("TouchControls")
	assert(get_nodes_in_group("causal_v4").size()==1)
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	city.signals=255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	print("SURVEY ",core.network.regions)
	for i in 11:
		assert(city.travel(i))
		await step(4)
		if i<8: await probe("morozov.stop.%d"%i)
		else:
			for id in core.network.regions[core.current_region()]:
				await probe(id)
	assert(city.travel(0))
	await step(6)
	for id in core.network.regions.CORRIDORS:
		await probe(id)
		if "--all" not in OS.get_cmdline_user_args(): break
	print("COVERAGE ",hits,"/",checks," missing ",miss)
	assert(miss.is_empty() and hits==checks and hits== (31 if "--all" in OS.get_cmdline_user_args() else 20))
	assert(city.travel(0))
	await step(5)
	assert(core.responders.is_empty() and core.live.size()<=1)
	game.queue_free()
	await step(12)
	OS.delay_msec(150)
	print("PASS scene zones, touch, restore, arrival, release at ",Engine.physics_ticks_per_second)
	quit()

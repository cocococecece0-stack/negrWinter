extends SceneTree
## Debug staging only, on disposable progress. A single native map is resident.
const Trailer=preload("res://tools/cinematics_v2/trailer_director.gd")
var tool:=Trailer.new()
var film
var game
var sha:String
var only:=""
var vertical:=false
var original:=[]
var count:=0
var args:=OS.get_cmdline_user_args()
var bakery:Transform3D
var clip_time:=5.

func _initialize():
	if not tool.allowed():
		tool.free()
		quit(2)
		return
	sha=OS.get_environment("CINE_SHA")
	if sha.length()!=40 or not sha.is_valid_hex_number():
		tool.free()
		quit(2)
		return
	vertical=args.has("--portrait")
	for a in args:
		if a.begins_with("--shot="): only=a.trim_prefix("--shot=")
		if a.begins_with("--duration="): clip_time=clampf(a.trim_prefix("--duration=").to_float(),1.,35.)
	Engine.physics_ticks_per_second=60
	seed(Trailer.SEED)
	call_deferred("run")

func wait_frames(n:int):
	for i in n: await process_frame

func ready_scene(ticket:bool):
	for f in 600:
		if current_scene and current_scene.has_node("CutsceneDirector") and current_scene.has_node("Campaign")==ticket:
			game=current_scene
			film=game.get_node("CutsceneDirector")
			if film.mode!="": film.stop()
			return
		await process_frame
	assert(false,"missing live director")

func weather(sector:int, state:String, token:int):
	assert(film.valid(token))
	if not film.story:
		original=[game.weather,game.day]
		game.weather=2 if state=="rain" else 0
		game.day=false
		game.atmosphere()
	elif sector==8:
		var a=game.districts.chapter
		original=[a.raining,a.night]
		a.set_rain(false,false)
		a.lighting(state=="night",false)
	elif sector==10:
		var climate=game.get_node("Climate")
		original=[climate.noctis_mode]
		climate.noctis_mode=1
	elif sector==9:
		var sky=game.districts.line.sky
		original=[sky.mode]
		sky.select(3)
	else:
		var sky=game.get_node("Weather")
		# Existing weather_changed also creates progress.weather on a pristine slot.
		# Suppress just the autosave listener for this reversible dev preview.
		original=[sky.mode,sky.weather_changed.is_connected(game._save_weather)]
		if original[1]: sky.weather_changed.disconnect(game._save_weather)
		sky.set_weather(2)

func restore_weather(_id,_reason):
	if original.is_empty() or not is_instance_valid(game): return
	if not film.story:
		game.weather=original[0]
		game.day=original[1]
		game.atmosphere()
	elif game.districts.aurelia:
		game.districts.chapter.set_rain(original[0],false)
		game.districts.chapter.lighting(original[1],false)
	elif game.districts.xinhai: game.districts.line.sky.select(original[0])
	elif game.districts.night_city: game.get_node("Climate").noctis_mode=original[0]
	else:
		var sky=game.get_node("Weather")
		sky.set_weather(original[0])
		if original[1]: sky.weather_changed.connect(game._save_weather)
	original=[]

func north_shop():
	# Center cell (-20,0), negative X and positive Z = corner variant 0, face 0.
	var tile=game.districts.tiles[Vector2i(-20,0)]
	for n in tile.get_children():
		if n is MeshInstance3D and n.position.x<0 and n.position.z>0 and is_equal_approx(n.position.y,-.09) and n.visibility_range_end==76.:
			bakery=n.global_transform.orthonormalized()
			return n.to_global(Vector3(0,2.57,10.62))
	return Vector3.INF

func subject(id:String) -> Vector3:
	match id:
		"yard": return Vector3(-3.8,1.59,1.1)
		"bread": return north_shop()
		"noctis": return Vector3(16000,1,33)
		"bay": return Vector3(7986.75,2,36.96)
		"ferry": return game.districts.canal.port(game.districts).boat.global_position
		"canal": return Vector3(12026,1.68,31)
		"beacon": return game.get_node("ExtractionBeacon").global_position+Vector3.UP*.64
		"wings": return game.hero.global_position+Vector3.UP*1.14
		"train": return game.districts.chapter.train.global_position+Vector3.UP
		"hero": return game.hero.global_position+Vector3.UP*1.58
		"cab": return game.car.to_global(Vector3(-.35,1.302,.065))
		"gate": return game.city.gates[0]+Vector3.UP*2.5
	return Vector3.INF

func take(id:String):
	if only!="" and id!=only: return
	var pos:Vector3=subject(id)
	assert(pos.is_finite(),id+" anchor unavailable")
	var previous=root.get_camera_3d()
	var clock:=Engine.time_scale
	var model=game.world.progress.duplicate(true) if film.story else game.seconds
	var results:=[]
	var directions:=[vertical] if only!="" else [false,true]
	var facing:=Basis.IDENTITY
	if id=="bread": facing=bakery.basis
	if id=="cab": facing=game.car.global_basis
	for portrait in directions:
		film.released.connect(restore_weather,CONNECT_ONE_SHOT)
		assert(tool.begin(film,id,pos,portrait,clip_time,sha))
		tool.paths=tool.paths.duplicate(true)
		for i in [2,3,4,5,6]:
			var v:Vector3=facing*tool.lens.point(tool.paths[0][i])
			tool.paths[0][i]=[v.x,v.y,v.z]
		var pose:=Transform3D.IDENTITY
		for phase in [0.,.5,.95,.5]:
			assert(tool.sample(clip_time*phase),id+" invalid sightline")
			if phase==.5:
				if pose!=Transform3D.IDENTITY: assert(pose.is_equal_approx(tool.last_pose))
				pose=tool.last_pose
		results.append(pose)
		print("SHOT ",id," portrait=",portrait," source=",sha," seed=",Trailer.SEED," scale=",Engine.time_scale," eye=",pose.origin," focal=",tool.paths[0][1]," clipped=",tool.lens.clipped)
		if only!="":
			assert(tool.sample(0.))
			print("IN ",Engine.get_process_frames()," ",id)
			# Assert state at the release boundary before the next live physics step.
			await film.released
			print("OUT ",Engine.get_process_frames()," ",id)
		else: tool.abort()
		assert(Engine.time_scale==clock and root.get_camera_3d()==previous and film.mode=="" and original.is_empty())
		if film.story: assert(game.world.progress==model)
		else: assert(is_equal_approx(game.seconds,model))
		count+=1
	if only=="": assert(not results[0].is_equal_approx(results[1]))

func run():
	root.add_child(tool)
	tool.weather_requested.connect(weather)
	if only=="": root.disable_3d=true
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await wait_frames(4)
	await ready_scene(false)
	assert(not tool.begin(film,"yard",Vector3.ZERO,false,1.,sha))
	for id in ["hero","cab","gate","wings"]:
		if id=="wings" and (only=="" or only==id):
			# Isolated posed study of the existing glider, no invented mountain.
			game.hero.position=game.city.gates[0]+Vector3.UP*6.
			for frame in 40: game.hero.animate(.016,Vector3.FORWARD*9.,true,false,0.,false)
		await take(id)
	if only=="" or count==0:
		game.command(KEY_M)
		game.command(KEY_8)
		await wait_frames(10)
		await ready_scene(true)
		# Positioning is confined to temporary test progress.
		game.world.transient=true
		for id in ["yard","beacon"]: await take(id)
		var city=game.districts
		game.mission._set_stage(3)
		game.mission._process(.016)
		game.get_node("MissionHUD").explore()
		city.signals=255
		game.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,
			"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
		for zone in [1,8,9,10]:
			if only!="" and Trailer.SHOTS.get(only,[-1])[0]!=zone: continue
			assert(city.travel(zone))
			for i in 180:
				await process_frame
				if i>5 and city.horizon.pending.is_empty(): break
			assert(city.horizon.pending.is_empty() and city.tiles.size()==25)
			for id in Trailer.SHOTS:
				if Trailer.SHOTS[id][0]==zone: await take(id)
	assert(count==(24 if only=="" else 1))
	current_scene.queue_free()
	tool.queue_free()
	await wait_frames(10)
	print("PASS trailer samples ",count)
	quit()

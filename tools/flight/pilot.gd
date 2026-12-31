extends "res://tools/interface/journey.gd"
## One live scene, retained body, real InputEvents. --district uses existing
## travel after unlocking the ticket. No transforms assigned during the replay.
const Geo=preload("res://native/country/geo.gd")
var hz:=60
var scene_id:=-1
var before:Vector3
var wind:=0.
var max_speed:=0.
var high:=0.
var seen:={}
var crossings:=[]
var phases:=[]
var flying_time:=0.
var cam_min:=1000.
var max_step:=0.
var failed:=0
var f
var motion
var origin:Vector3
var air_dist:=0.
var steps:=0
var authorizations:=0

func arg(key:String,default_value:int)->int:
	for opt in OS.get_cmdline_user_args():
		if opt.begins_with("--"+key+"="): return int(opt.get_slice("=",1))
	return default_value

func check(ok:bool,what:String):
	if not ok:
		print("FAIL ",what)
		failed+=1

func key(code:int,down:bool):
	var input:=InputEventKey.new()
	input.keycode=code
	input.physical_keycode=code
	input.pressed=down
	Input.parse_input_event(input)
	Input.flush_buffered_events()

func at()->Vector3:
	return game.districts.country.current() if scene_id>=0 else game.hero.position

func air()->bool:
	return game.player.flight.enabled if scene_id>=0 else game.flying

func sample():
	var p:=at()
	var d:=before.distance_to(p)
	before=p
	max_step=maxf(max_step,d)
	var frame:int=game.districts.country.frame if scene_id>=0 else -1
	if not seen.has(frame):
		seen[frame]=1
		print("CHART ",frame," at=",p," v=",f.measured)
	if not air(): return
	if phases.is_empty() or phases.back()!=f.phase:
		phases.append(f.phase)
		print("MODE ",steps," ",f.phase," at=",p," agl=%.2f kmh=%.2f bank=%.2f"%[f.agl,3.6*f.measured.length(),f.bank])
	air_dist+=d
	flying_time+=1./hz
	wind=maxf(wind,f.wind.length())
	high=maxf(high,f.agl)
	max_speed=maxf(max_speed,f.measured.length())
	var cam:=root.get_camera_3d()
	if cam:
		var pivot:Vector3=game.player.position+Vector3.UP*.34 if scene_id>=0 else game.hero.position+Vector3.UP*1.24
		cam_min=minf(cam_min,pivot.distance_to(cam.global_position))
		check(cam.global_transform.is_finite() and cam.fov>39. and cam.fov<92.,"camera")
	if steps>2 and absf(f.measured.length()-d*hz)>.45:
		check(false,"instrument "+str([steps,f.measured.length(),d*hz]))
	steps+=1

func hold(t:float):
	for i in roundi(t*hz):
		await process_frame
		sample()

func point(key_id:String) -> Vector2:
	return pad.ACTIONS[key_id]*root.get_visible_rect().size

func prepare():
	root.disable_3d=not "--watch" in OS.get_cmdline_user_args()
	hz=arg("hz",60)
	Engine.physics_ticks_per_second=hz
	scene_id=arg("district",-1)
	seed(5933)
	check(change_scene_to_file("res://native/main.tscn")==OK,"atlas entry")
	await frames(8)
	game=current_scene
	if game.ui.hub.visible: game.ui.hub.close()
	await frames(4)
	if scene_id>=0:
		game.command(KEY_M)
		game.command(KEY_8)
		await scene_changed
		game=current_scene
		await frames(10)
		var d=game.districts
		if scene_id!=0:
			d.signals=255
			game.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
		check(d.travel(scene_id),"station")
		await frames(26)
		pad=game.get_node("TouchControls")
		f=game.player.flight
		hub=pad.overlay.hub
	else:
		f=game.flight
		pad=game.ui.touch
		hub=game.ui.hub
		await frames(5)
	motion=game.get_node("MotionV2")
	game.get_node("RenderV4").cloud_layer_crossed.connect(func(up):crossings.append(up))
	origin=at()
	before=origin

func launch():
	if scene_id<0:
		pad.press(KEY_V)
	else:
		touch(5,point("WING"),true)
		touch(5,point("WING"),false)
	check(air(),"deploy")

func land():
	key(KEY_Z,true)
	for step in 16*hz:
		await process_frame
		sample()
		if not air(): break
	key(KEY_Z,false)
	await frames(5)
	check(not air() and (game.player.is_on_floor() if scene_id>=0 else game.grounded),"touchdown")
	check(motion.body.actor.is_inside_tree(),"actor released")

func finish():
	print("SUMMARY hz=",hz," district=",scene_id," origin=",origin," end=",at()," air_m=",snappedf(air_dist,.1)," peak_agl=",snappedf(high,.1)," top_mps=",snappedf(max_speed,.1)," wind=",wind," min_arm=",cam_min," max_step=",max_step," air_s=",flying_time," events=",crossings," failed=",failed)
	unload_current_scene()
	OS.delay_msec(260)
	await frames(10)
	check(get_node_count()==1,"teardown")
	if failed==0: print("PILOT_PASS")
	quit(int(failed>0))

func run():
	assert(OS.get_environment("XDG_DATA_HOME").contains("campaign-") and "--disposable" in OS.get_cmdline_user_args())
	await prepare()
	launch()
	if not air():
		await finish()
		return
	key(KEY_SPACE,true)
	await hold(5.25)
	key(KEY_SPACE,false)
	check(air() and high>80.,"climb")
	check(motion.body.wings and motion.body.wings.visible and motion.body.actor.visible,"wing rig")
	check(motion.last_capture.get("camera_owner")=="flight","optics")
	await hold(.95)
	key(KEY_D,true)
	await hold(.8)
	check(absf(f.bank)>.18,"bank")
	key(KEY_D,false)
	key(KEY_W,true)
	await hold(5.7)
	key(KEY_CTRL,true)
	await hold(1.25)
	key(KEY_CTRL,false)
	await hold(1.2)
	key(KEY_W,false)
	check("dive" in phases and "recover" in phases,"recovery")
	check(air_dist>300. and max_step<79./hz+.08,"continuous motion")
	await land()
	var p:=at()
	key(KEY_W,true)
	await frames(18)
	key(KEY_W,false)
	check(p.distance_to(at())>.08,"walk after landing")
	await finish()

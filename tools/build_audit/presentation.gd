extends SceneTree
## Caller fixtures supply live anchors, never campaign facts or payment.
const Tracks=preload("res://assets/cinematics_v2/tracks.gd")
var film
var serial:=0
var releases:=0
var subtitles:=0
class Conditions extends Node:
	signal weather_changed(preset:String,seconds:float)
	signal wind_updated(direction:Vector3,strength:float)
	signal cloud_layer_crossed(up:bool)
	signal cabin_shelter_changed(amount:float)
	signal thunder_strike(delay:float,point:Vector3)
	signal footstep(surface:String,side:String,where:Vector3,pressure:float,id:String)

func _initialize():
	if not OS.is_debug_build() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	call_deferred("test")

func wait(n:int):
	for i in n: await process_frame

func control(kind:int, down:bool):
	var e:InputEvent
	match kind:
		0:
			e=InputEventScreenTouch.new()
			e.index=2
			e.position=Vector2(250,200)
		1:
			e=InputEventJoypadButton.new()
			e.button_index=JOY_BUTTON_A
		_:
			e=InputEventKey.new()
			e.physical_keycode=KEY_SPACE
			e.keycode=KEY_SPACE
	e.pressed=down
	root.push_input(e,true)

func summary(id:String,reason:String):
	assert(not id.is_empty() and not reason.is_empty())
	releases+=1

func subtitle(id:String,who:String,line:String):
	assert(id!="" and who!="" and line!="")
	subtitles+=1

func play(name:String,marker:Node3D,kind:int):
	var camera:=root.get_camera_3d()
	var old:=camera.global_transform
	var speed:=Engine.time_scale
	var actor=film.game.player if film.story else film.game.hero
	var physics:bool=actor.is_physics_processing()
	var event:="story.test."+str(serial)
	serial+=1
	var start:int=film.releases
	var lines:=subtitles
	var token:int=film.generation
	assert(not film.present(name,marker,event,token-1))
	assert(film.present(name,marker,event,token))
	assert(not film.present(name,marker,event,token))
	assert(film.lens.camera.current)
	await wait(220)
	assert(film.lens.camera.current and film.game.get_node("MotionV2").borrowed)
	assert(subtitles>lines)
	film.seek(1.1)
	var pose:Vector3=film.lens.camera.global_position
	await wait(6)
	assert(film.lens.camera.global_position.distance_to(pose)>.00001)
	film.seek(2.6)
	# Seek does not re-fire old audio, the active line remains readable.
	assert(film.t>=2.)
	if kind<3:
		control(kind,true)
		await wait(37)
		control(kind,false)
		assert(film.mode=="")
	elif kind==3:
		film.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	elif kind==4:
		paused=true
		await wait(3)
		paused=false
	elif kind==5:
		film.seek(film.track.duration-.02)
		await wait(5)
	else: film.stop("rollback")
	film.stop("skip")
	assert(film.releases==start+1 and film.mode=="" and film.held.is_empty())
	assert(not film.present(name,marker,event,token))
	assert(root.get_camera_3d()==camera and Engine.time_scale==speed and actor.is_physics_processing()==physics)
	assert(camera.global_transform.origin.is_finite() and old.origin.is_finite())
	assert(not film.audio.phone.playing and not film.audio.phone.stream)
	print("RELEASE ",name," kind=",kind," t=",film.t," event=",event)

func test():
	var buses:=AudioServer.bus_count
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await scene_changed
	await wait(5)
	var game=current_scene
	film=game.get_node("CutsceneDirector")
	film.scene_done.connect(summary)
	film.subtitle.connect(subtitle)
	var ext:=Conditions.new()
	game.add_child(ext)
	var a=film.audio
	film.ports.connect_live(film,ext,null,ext)
	ext.weather_changed.emit("storm",.5)
	ext.wind_updated.emit(Vector3.RIGHT,.7)
	ext.thunder_strike.emit(.3,game.hero.position)
	ext.cloud_layer_crossed.emit(true)
	ext.cabin_shelter_changed.emit(1.)
	for i in 2: ext.footstep.emit("metal","left",game.hero.position,.8,"1")
	assert(a.variations.metal==1 and a.thunder_left<0.)
	await wait(60)
	assert(a.lpf.cutoff_hz<1800 and a.height_mix>.6)
	ext.cloud_layer_crossed.emit(false)
	ext.cabin_shelter_changed.emit(0.)
	var level:=AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Radio"))
	assert(a.call_cue("echo.tomorrow","a"))
	await wait(2)
	assert(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Radio"))<level)
	a.mute(true,false)
	assert(not a.phone.playing and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Radio")),level))
	a.mute(false,false)
	film.ports.detach()
	ext.footstep.emit("metal","left",game.hero.position,.8,"2")
	assert(a.variations.metal==1 and a.shelter<0.)
	ext.queue_free()
	var rails=preload("res://tools/cinematics_v2/trailer_director.gd").new()
	root.add_child(rails)
	assert(rails.POI.size()==12 and rails.SHOTS.size()==12)
	for vertical in [false,true]:
		var prior_view:=root.get_camera_3d()
		var motion=game.get_node("MotionV2")
		assert(prior_view==game.cam or prior_view==motion.safety.proxy)
		var saved:=Engine.time_scale
		var bus:=AudioServer.is_bus_mute(0)
		var sha:=OS.get_environment("W4_SHA")
		assert(rails.begin_anchor(film,"hero",{"courier.contact":game.hero},vertical,4.,sha))
		var first:Transform3D=rails.last_pose
		assert(rails.sample(2.) and first!=rails.last_pose)
		rails.abort()
		print("CAMERA_RETURN ",game.cam.current," ",game.get_viewport().get_camera_3d()," times ",Engine.time_scale,"/",saved," sound ",AudioServer.is_bus_mute(0),"/",bus)
		assert(not motion.borrowed and root.get_camera_3d()==prior_view and prior_view.current and Engine.time_scale==saved and AudioServer.is_bus_mute(0)==bus)
	rails.queue_free()
	await play("cloud_gate",game.hero,1)
	await play("titan_forge",game.boss,2)
	var old:Vector3=game.hero.position
	var pad=game.ui.touch
	pad.simulate(1,pad.center,true)
	pad.stick(pad.center+Vector2.UP*68.)
	await wait(38)
	pad.simulate(1,Vector2.ZERO,false)
	assert(old.distance_to(game.hero.position)>.1)
	game.command(KEY_M)
	game.command(KEY_8)
	await scene_changed
	await wait(8)
	game=current_scene
	film=game.get_node("CutsceneDirector")
	film.scene_done.connect(summary)
	film.subtitle.connect(subtitle)
	var prior:=JSON.stringify(film.story.memory.data)
	var caller=game.player
	var marker:=Node3D.new()
	game.add_child(marker)
	marker.global_position=caller.global_position+Vector3(0,1,-1)
	assert(not film.present("not-a-finale",marker,"unknown",film.generation))
	film.audio.media_available=false
	await play("winter_entry",marker,0)
	film.audio.media_available=true
	await play("door_14",marker,3)
	await play("blizzard_stop",marker,4)
	await play("first_rewind",marker,5)
	for id in Tracks.FINALS: await play(id,marker,serial%7)
	await play("echo_loop",marker,5)
	assert(film.after_credits(film.generation))
	film.screen.licenses()
	assert(film.screen.pages.size()>45 and "OFL.txt" in JSON.stringify(film.screen.pages))
	film.screen.close_reader()
	film.stop("skip")
	assert(film.mode=="" and game.get_node("TouchControls").visible)
	assert(film.present("door_14",marker,"lost",film.generation))
	marker.queue_free()
	await wait(4)
	assert(film.mode=="" and film.held.is_empty())
	assert(prior==JSON.stringify(film.story.memory.data))
	assert(serial==12 and releases==13 and subtitles>0)
	assert(game.world.save_world())
	var ref:WeakRef=weakref(film)
	unload_current_scene()
	OS.delay_msec(240)
	await wait(10)
	assert(not ref.get_ref() and get_node_count()==1 and AudioServer.bus_count==buses)
	print("PASS presentation releases=",releases," subtitles=",subtitles," buses=",buses)
	quit()

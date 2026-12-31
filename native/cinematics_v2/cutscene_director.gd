extends Node3D
## The active scene owns this node. It cannot load a city or commit a quest.
signal pose(version:int, action:String, socket:String, strength:float, event_id:String)
signal light_cue(anchor:String, intensity:float, event_id:String)
signal released(key:String, reason:String)
signal request_continue(slot:String, generation:int)
const Tracks=preload("res://assets/cinematics_v2/tracks.gd")
const Slots=preload("res://native/campaign/slots.gd")
const Walker=preload("res://native/aurelia_walker.gd")
const Wall="morozov/north/demo/floor_00/section_00"
const OPTIONS="user://cinematics_options.cfg"
var cuts:=preload("commits.gd").new()
var ports:=preload("ports.gd").new()
var audio:=preload("audio_director.gd").new()
var lens:=preload("shot_camera.gd").new()
var screen:=preload("screen.gd").new()
var memory:=preload("memory.gd").new()
var layer:=CanvasLayer.new()
var lamp:=OmniLight3D.new()
var game
var story
var actor
var actor_restore:=[]
var witness_id:=""
var mode:=""
var key:=""
var event:=""
var anchor:=Vector3.ZERO
var origin:Transform3D
var track:={}
var fired:={}
var consumed:={}
var generation:=0
var held:=[]
var mouse:=Input.MOUSE_MODE_VISIBLE
var t:=0.
var hold:=0.
var hand:=-1
var fast:=false
var frozen:=false
var reduced:=false
var no_intro:=false
var bars:=false
var waiting:=false
var ready_slot:=""
var selected:=""
var fallback:=true
var preview_only:=false
var finale_label:=""
var hand_device:=-1
signal subtitle(speaker_id:String, speaker:String, text:String)
signal scene_done(event_id:String, reason:String)
const SPEAKERS={"Курьер":"courier","Эхо":"echo","Семён":"semyon","Телефон":"phone","Радио":"radio","Эфир":"broadcast"}
var releases:=0
var previous_space:=[]
var old_zone:=-1
var headlight:=SpotLight3D.new()
var foot_low:=[false,false]
var flying:=false
var serial:=0
var gate_count:=0
var was_open:=false
var ambience:=0.
var licence:=ConfigFile.new()
var bound_node:Node
var bound:=false
var motion_parts:=[]
const VIEW_ORDER:=["","morozov","m1","aurelia","xinhai","spire","atlas",""]
var credit_views:={}
var setting:=false
var action_clock:=0.
var start_fov:=60.
var moving:={}
var start_pos:=Vector3.INF

# №6 sends an already committed cue with a live POI. Do not infer it from the hero position.
func present(cue_id:String, marker:Node3D, event_id:String, token:int, who=null) -> bool:
	if not valid(token) or mode!="" or event_id.is_empty() or event_id.length()>100: return false
	if not is_instance_valid(marker) or not marker.is_inside_tree() or not game.is_ancestor_of(marker) or marker.is_queued_for_deletion(): return false
	if who!=null and (not is_instance_valid(who) or not game.is_ancestor_of(who)): return false
	if not story and game.ui.menu!="": return false
	var id:String=Tracks.CUES.get(cue_id,cue_id if cue_id in Tracks.FINALS else "")
	if id.is_empty(): return false
	var point:=marker.global_position
	preview_only=true
	if not start(id,event_id,point,token,"",who,"",0,marker):
		preview_only=false
		return false
	if id in Tracks.FINALS:
		finale_label=Tracks.FINALS[id][0]
		if id=="echo_loop": audio.call_cue("echo.tomorrow",event_id)
	return true

func after_credits(token:int) -> bool:
	if not valid(token) or mode!="" or (story and not story.opened.is_empty()): return false
	if not borrow("credits"): return false
	preview_only=true
	origin=lens.camera.global_transform
	return true

func _ready():
	name="CutsceneDirector"
	process_mode=Node.PROCESS_MODE_ALWAYS
	game=get_parent()
	story=game.get_node_or_null("Campaign")
	selected=game.save_slot if story else preload("res://native/interface/session.gd").slot(preload("res://native/interface/session.gd").active)
	generation=int(get_tree().get_meta("film_generation",0))+1
	get_tree().set_meta("film_generation",generation)
	add_child(audio)
	audio.bind(game)
	add_child(lens)
	lamp.omni_range=6.
	lamp.shadow_enabled=false
	lamp.light_color=Color("ffd698")
	add_child(lamp)
	lamp.hide()
	headlight.shadow_enabled=false
	headlight.spot_range=23.
	headlight.spot_angle=23.
	headlight.light_color=Color("ffdfa8")
	headlight.hide()
	add_child(headlight)
	layer.layer=108
	add_child(layer)
	screen.host=self
	layer.add_child(screen)
	audio.caption.connect(screen.notice)
	if licence.load(OPTIONS)==OK:
		no_intro=licence.get_value("cinema","intro",false)==true
		reduced=licence.get_value("cinema","reduced",false)==true
		bars=licence.get_value("cinema","bars",false)==true
	if story:
		memory.read(game.world.progress)
		game.world.history_step.connect(_history)
		story.changed.connect(cuts.observe.bind(self))
		story.line_started.connect(func(_id,_speaker,duration): audio.duck=duration)
	else:
		gate_count=game.seals.size()
	# BootShell can opt out of the existing scene-ready fallback before insertion.
	if fallback: _ready_fallback.call_deferred(generation)

func _ready_fallback(token:int):
	if not valid(token): return
	if story:
		if story.memory.locked:
			cancelled(token)
			screen.notice("Слот недоступен для записи")
			return
		world_ready(game.save_slot,game.player.global_position,token)
		var pending=get_tree().get_meta("film_continue","")
		if pending!="":
			get_tree().remove_meta("film_continue")
			if pending==selected:
				play_requested(selected,token)
				return
		await get_tree().physics_frame
		if valid(token): welcome()
	else:
		await get_tree().process_frame
		if not valid(token): return
		world_ready(selected,game.hero.global_position,token)
		if not get_tree().has_meta("film_arrived"): first_frame_ready(token)

func valid(token:int) -> bool:
	return is_inside_tree() and token==generation and int(get_tree().get_meta("film_generation",-1))==token

func _known_slot(slot:String) -> bool:
	if slot in Slots.KEYS: return true
	var session=preload("res://native/interface/session.gd")
	for i in session.MAX_SLOTS:
		if session.slot(i)==slot: return true
	return false

func slot_label() -> String:
	return "Слот %d"%(Slots.KEYS.find(selected)+1 if selected in Slots.KEYS else int(selected.right(2)))

func first_frame_ready(token:int):
	if not valid(token) or mode!="" or story: return
	if not borrow("menu" if no_intro else "intro"): return
	get_tree().set_meta("film_arrived",true)
	if not no_intro:
		audio.critical("bell",lens.camera.global_position-lens.camera.global_basis.z,.55,"intro")
		audio.critical("wing",lens.camera.global_position-lens.camera.global_basis.z,.6,"wind")
	_menu_view()

func world_ready(slot:String, position:Vector3, token:int):
	if not valid(token): return
	if slot!=selected or not _known_slot(slot) or not position.is_finite() or (story and story.memory.locked):
		cancelled(token)
		return
	ready_slot=slot
	start_pos=position
	if waiting: play_requested(slot,token)

func play_requested(slot:String, token:int):
	if not valid(token): return
	if slot!=selected or not _known_slot(slot):
		cancelled(token)
		return
	if mode not in ["intro","menu",""]: return
	if ready_slot!=slot:
		waiting=true
		return
	waiting=false
	if mode=="" and not borrow("descent"): return
	mode="descent"
	audio.end_track()
	lamp.hide()
	audio.space(previous_space[0],previous_space[1])
	start_fov=lens.camera.fov
	t=0.
	if story:
		var view:=lens.previous.global_transform
		lens.camera.global_transform=view.translated(Vector3(0,1.25,.95))
	else:
		# Same world, with the menu camera already looking into the loaded avenue.
		lens.camera.global_transform=lens.previous.global_transform.translated(Vector3(0,2.,1.4))
	if reduced: lens.camera.global_transform=lens.previous.global_transform
	origin=lens.camera.global_transform

func cancelled(token:int):
	if not valid(token): return
	waiting=false
	ready_slot=""
	if get_tree().has_meta("film_continue"): get_tree().remove_meta("film_continue")
	_restore("cancel")
	ports.detach()
	generation+=1
	get_tree().set_meta("film_generation",generation)

func welcome():
	if is_inside_tree() and story and story.memory.id()=="spool" and not story.memory.locked and not game.world.transient:
		start("arrival","arrival/"+selected,Vector3(-3.8,1.59,1.1),generation)

func _menu_view():
	if story or not is_instance_valid(lens.previous): return
	if not is_instance_valid(game.car) or not game.car.is_inside_tree():
		lens.camera.global_transform=lens.previous.global_transform
		return
	# Pacific driver's eye from Tide's cockpit path. The car never changes state.
	var tilt:=0. if reduced else sin(t*.34)*.045
	lens.camera.global_position=game.car.to_global(Vector3(-.35,1.302,.065))
	lens.camera.global_rotation=Vector3(-.095,game.car.heading+tilt-.07,0.)
	lens.camera.fov=68.
	lamp.global_position=game.car.to_global(Vector3(.27,1.41,-.26))
	lamp.omni_range=1.32
	lamp.light_energy=.24
	lamp.show()
	audio.space("cabin")

func _reset():
	if story:
		game.get_node("TouchControls").reset_touches()
		story.aisle.reset_input()
	elif game.ui.touch: game.ui.touch.reset()

func borrow(next:String) -> bool:
	if mode!="" or get_tree().paused or not is_inside_tree(): return false
	if not lens.acquire(get_viewport().get_camera_3d(),45.): return false
	var motion=game.get_node_or_null("MotionV2")
	if motion and not motion.borrow_camera("film."+str(get_instance_id())):
		lens.release()
		return false
	cuts.cancel()
	mode=next
	var control=game.get_node("TouchControls") if story else game.ui
	_reset()
	mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	previous_space=[audio.snapshot,audio.opening,audio.duck]
	# Suspend script clocks locally. Never detach collision shapes or pause the scene tree.
	_suspend(game)
	if control and control.visible: control.hide()
	t=0.
	hold=0.
	hand=-1
	fast=false
	frozen=false
	lens.reduced=reduced or (story and story.book.steady)
	screen.queue_redraw()
	return true

func _suspend(n:Node):
	if n==self or n.name in [&"MotionV2",&"MediaBudget"]: return
	var visible_layer:bool=n is CanvasLayer and n.visible
	var bits:=int(n.is_processing())+2*int(n.is_physics_processing())+4*int(n.is_processing_input())+8*int(n.is_processing_unhandled_input())+16*int(visible_layer)
	if bits:
		held.append([weakref(n),bits])
		if bits&1: n.set_process(false)
		if bits&2: n.set_physics_process(false)
		if bits&4: n.set_process_input(false)
		if bits&8: n.set_process_unhandled_input(false)
		if bits&16: n.hide()
	for child in n.get_children(): _suspend(child)

func _restore(reason:String):
	if mode=="": return
	var prior:=mode
	var id:=key
	var finished_event:=event
	mode=""
	key=""
	waiting=false
	hand=-1
	hold=0.
	# Release the optical lock while the shot still owns the viewport.
	# Then return exactly the camera that was active before the cut.
	if is_instance_valid(game):
		var motion=game.get_node_or_null("MotionV2")
		if motion:motion.release_camera("film."+str(get_instance_id()))
	lens.release()
	if not event.is_empty():
		pose.emit(1,"cancel","all",0.,event)
		light_cue.emit(track.get("anchor",""),0.,event)
	if is_instance_valid(actor) and actor_restore:
		actor.looking=actor_restore[0]
		actor.gesture=actor_restore[1]
		actor.speaking=actor_restore[2]
		if actor.is_inside_tree(): actor._apply(.016)
	actor=null
	actor_restore=[]
	bound_node=null
	bound=false
	for part in motion_parts:
		if is_instance_valid(part[0]):
			part[0].transform=part[1]
			part[0].visible=part[2]
	motion_parts.clear()
	audio.end_track()
	lamp.hide()
	headlight.hide()
	lamp.omni_range=6.
	setting=false
	screen.line=""
	screen.signal_time=0.
	screen.close_reader()
	event=""
	track.clear()
	for entry in held:
		var n=entry[0].get_ref()
		if not is_instance_valid(n) or n.is_queued_for_deletion(): continue
		var bits:int=entry[1]
		if bits&1: n.set_process(true)
		if bits&2: n.set_physics_process(true)
		if bits&4: n.set_process_input(true)
		if bits&8: n.set_process_unhandled_input(true)
		if bits&16: n.show()
	held.clear()
	Input.mouse_mode=mouse
	if is_instance_valid(game) and game.is_inside_tree() and reason!="unload": _reset()
	audio.silence(0.)
	audio.space(previous_space[0],previous_space[1])
	audio.duck=previous_space[2]
	# Presentation never answers the campaign or saves, including credit skips.
	preview_only=false
	hand_device=-1
	audio.end_call()
	if prior=="credits": finale_label=""
	releases+=1
	released.emit(id if id!="" else prior,reason)
	if finished_event!="": scene_done.emit(finished_event,reason)

func stop(reason:="abort"):
	cuts.cancel()
	if mode=="": return
	if not preview_only and mode=="scene" and reason in ["complete","skip"]:
		memory.finish(witness_id,game.world if story else null)
	_restore(reason)

func start(id:String, event_id:String, point:Vector3, token:int, qualifier:="", who=null, ending:="", choice:=0, owner=null) -> bool:
	if not valid(token) or mode!="" or event_id.is_empty() or consumed.has(event_id) or not point.is_finite(): return false
	if story and (story.memory.locked or not story.opened.is_empty()): return false
	var data:=Tracks.build(id,qualifier,ending,choice)
	if data.is_empty(): return false
	var unique:=id+"/"+ending+"/"+qualifier
	if not preview_only and memory.played.has(unique) and qualifier not in ["echo","macro"]: return false
	if not borrow("scene"): return false
	key=id
	event=event_id
	witness_id=unique
	consumed[event_id]=true
	if consumed.size()>256: consumed.erase(consumed.keys()[0])
	track=data
	anchor=point
	old_zone=game.districts.district if story else -1
	bound=is_instance_valid(owner)
	bound_node=owner if is_instance_valid(owner) else null
	actor=who
	if not ports.rig and is_instance_valid(actor) and actor is Walker: actor_restore=[actor.looking,actor.gesture,actor.speaking]
	fired.clear()
	if key=="arrival": audio.space("cabin" if preview_only else "street")
	if key=="answer": audio.silence(1.)
	if not preview_only and not story and (id=="guardian" or (id=="gate" and not ports.rig)):
		var parts:Array=game.hero.frames+game.hero.tips if id=="gate" else game.boss.get_children()
		for part in parts:
			if part is Node3D: motion_parts.append([part,part.transform,part.visible])
	_render()
	return true

func seek(seconds:float):
	if mode!="scene" or not is_finite(seconds): return
	t=clampf(seconds,0.,track.duration)
	lens.seek(t)
	for i in track.cues.size():
		if track.cues[i][0]<t: fired[i]=true
	_render()

func _render():
	var target:Vector3=anchor
	if key=="gate" and not preview_only and not story and t>=10.: target=game.hero.global_position+Vector3.UP*1.2
	_animate_props()
	lens.frame(track.shots,target,track.duration)
	screen.line=""
	var intensity:=0.
	for i in track.cues.size():
		var row:Array=track.cues[i]
		var age:float=t-row[0]
		if age<0.: continue
		screen.line=row[2] if age<4.55 else ""
		screen.who=row[1]
		intensity=float(row[4])*exp(-age*1.55)
		if fired.has(i): continue
		fired[i]=true
		var id:=event+"/"+str(i)
		if row[2]!="":
			audio.duck=maxf(audio.duck,minf(4.55,1.+row[2].length()*.065))
			subtitle.emit(SPEAKERS.get(row[1],"caption"),row[1],row[2])
		if row[3]!="": audio.critical(row[3],anchor,.83,id)
		light_cue.emit(track.anchor,row[4],id)
		if row[5]!="":
			var socket:String={"blink":"blink","turn":"head","aim":"aim","gesture":"gesture","wings":"wing","letter":"hand_r"}.get(row[5],"pose")
			pose.emit(1,row[5],socket,1.,id)
			if row[5]=="gesture": pose.emit(1,"speak","jaw",.55,id+"/jaw")
			if not ports.rig and is_instance_valid(actor) and actor is Walker:
				actor.looking=-.49 if row[5]=="turn" else .32
				actor.gesture=1. if row[5]=="gesture" else .23
				actor.speaking=row[5]=="gesture"
	var motion:=0. if lens.reduced else t
	if preview_only and key=="arrival":
		audio.space("cabin" if t<6. else "street")
		if t>=.75 and not fired.has("wiper"):
			fired["wiper"]=true
			audio.critical("wiper",anchor,.72,event+"/wiper")
	if key in ["memory_price","seam","gate"] and preview_only:
		var fade:float={"memory_price":1.-smoothstep(4.,10.,t),"seam":1.-smoothstep(1.,5.,t),"gate":smoothstep(6.,10.,t)}[key]
		audio.silence(fade)
	if key=="warm_morning": intensity+=.39*smoothstep(.1,6.,t)
	if key=="arrival":
		headlight.visible=t<8.
		headlight.global_position=anchor+Vector3(1.26,.24,8.) if preview_only else Vector3(1.26,1.08,18.7)
		headlight.light_energy=(.75 if lens.reduced else 3.4)*(1.-smoothstep(5.,8.,t))
		var focus:=anchor if preview_only else Vector3(0,.96,12).lerp(anchor,smoothstep(0.,5.,motion))
		headlight.look_at(focus)
	if key=="signal" and t>5.55 and t<6.65:
		headlight.visible=true
		headlight.global_position=anchor+Vector3(-1.7,2.6,-3.1)
		headlight.look_at(anchor)
		headlight.light_energy=(.44 if lens.reduced else 3.1)*(1.-smoothstep(5.65,6.65,t))
	elif key!="arrival": headlight.hide()
	if key=="answer":
		audio.silence(1.-smoothstep(2.4,4.6,t))
		intensity+=.33*pow(.5+.5*cos(motion*3.),4.) if t>5. else 0.
		audio.duck=1.
	if not ports.rig and is_instance_valid(actor) and actor is Walker and actor.is_inside_tree(): actor._apply(.016)
	lamp.visible=intensity>.02
	lamp.light_energy=minf(intensity,.37 if lens.reduced else 2.3)
	lamp.global_position=anchor+Vector3(sin(motion*1.65)*(.95 if key=="gate" else .16),.45,.32)
	screen.queue_redraw()

func _animate_props():
	if lens.reduced or motion_parts.is_empty(): return
	for i in motion_parts.size():
		var node=motion_parts[i][0]
		if not is_instance_valid(node): continue
		var rest:Transform3D=motion_parts[i][1]
		node.transform=rest
		if key=="guardian":
			var u:=1.-smoothstep(4.2,10.+.23*i,t)
			node.position=rest.origin*(1.+.63*u)
			node.rotate_z(u*.52)
		elif key=="gate":
			var spread:=smoothstep(9.45,11.53,t)*(1.-smoothstep(14.3,16.,t))
			node.visible=spread>.025 or motion_parts[i][2]
			if i<2:
				node.scale=rest.basis.get_scale().lerp(Vector3.ONE,spread)
				node.rotation.z+=(-1. if i==0 else 1.)*.32*spread
			else: node.rotation.z*=1.-spread*.92

func _history(action:StringName,item:Dictionary):
	if action in [&"object",&"restore",&"sector"]:
		stop("rollback")
		serial+=1
		audio.action_impact("rewind",game.player.position,.76,"undo/"+str(serial))
		if fallback and action==&"sector" and story.memory.flag("under"):
			committed.call_deferred("macro",0,null,generation)
	elif action==&"record":
		var id:String=item.get("object_id","")
		if "power" in id or "door" in id:
			serial+=1
			audio.action_impact("switch" if "power" in id else "door",game.player.position,.56,"act/"+str(serial))

func committed(id:String, number:int, who, token:int):
	if not valid(token) or not story or game.leaving or game.get_node_or_null("Campaign")!=story: return
	var m=story.memory
	var tag:=selected+"/"+id+"/"+str(m.data.get("log",[]).size())
	match id:
		"under","breach","macro":
			if not game.world.states.has(Wall): return
			var restored:bool=not game.world.states[Wall].destroyed
			if not m.flag("under"): return
			var at:=Vector3(-3.8,1.59,1.1) if restored else Vector3(-4.57,.23,1.24)
			start("breach",tag,at,token,"macro" if id=="macro" else ("restored" if restored else ""),story.gallery.actor)
		"passenger":
			var at:Vector3=who.global_position+Vector3.UP*1.46 if is_instance_valid(who) else Vector3(-13.44,.77,27.216)
			start("signal",tag,at,token,"",who,"",number)
		"answer":
			var end:String=m.ending()
			var at:Vector3=game.player.global_position+Vector3.UP*.49
			if end=="stay":
				var room=game.player.interior_world.active
				if not is_instance_valid(room) or not is_instance_valid(room.get("seat")): return
				at=room.seat.global_position+Vector3.UP*.9
			if end=="chorus":
				var city=game.districts.night_city
				if not is_instance_valid(city) or not is_instance_valid(city.tower): return
				at=city.tower.to_global(city.tower.ROOF+Vector3(0,1,-6))
			start("answer",tag,at,token,"",story.gallery.actor,end)
		"replay":
			if m.flag("under"): start("breach",tag,game.player.global_position+Vector3.UP*.7,token,"echo")

func begin_credits() -> bool:
	if not story or story.opened.get("event")!="credits" or story.memory.id()!="credits": return false
	if not borrow("credits"): return false
	origin=lens.camera.global_transform
	return true

# The integrator may register passive Camera3D markers from resident segments only.
# They never become current. At most one transform is sampled on a page.
func credit_view(id:String, marker:Camera3D, token:int) -> bool:
	if not valid(token) or id=="" or not id in VIEW_ORDER: return false
	if not is_instance_valid(marker) or not marker.is_inside_tree() or marker.get_viewport()!=get_viewport(): return false
	credit_views[id]=weakref(marker)
	return true

func _credits_camera():
	var index:=clampi(int(t/4.),0,7)
	var name_id:String=VIEW_ORDER[index]
	var marker=credit_views[name_id].get_ref() if name_id in credit_views else null
	var view:=origin
	var focal:=lens.previous.fov
	if is_instance_valid(marker) and marker.is_inside_tree() and marker.is_visible_in_tree():
		view=marker.global_transform
		focal=marker.fov
	var u:=0. if lens.reduced else smoothstep(0.,4.,fposmod(t,4.))
	var direction:=1. if index%2==0 else -1.
	# Missing segments use the current ending's own location, with a cut to a tighter lens.
	lens.camera.global_transform=view.rotated_local(Vector3.UP,direction*.14*u)
	lens.camera.fov=clampf(focal*(1.-.12*(index%3)-.055*u),12.,150.)

func ending_label() -> String:
	if not finale_label.is_empty(): return finale_label
	return {"stay":"ОСТАТЬСЯ","depart":"ОТПРАВЛЕНИЕ","chorus":"ТРЕТЬЯ ЧАСТОТА"}.get(story.memory.ending(),"22:37") if story else "22:37"

func _process(dt):
	if screen.signal_time>0:
		screen.signal_time-=dt
		screen.queue_redraw()
	if mode=="":
		if not get_tree().paused:
			cuts.advance(self,dt)
			if mode=="": _live(dt)
		return
	if get_tree().paused or not is_instance_valid(lens.previous) or not lens.previous.is_inside_tree():
		stop("pause")
		return
	if screen.manual or frozen: return
	if mode=="scene":
		if (story and (game.leaving or old_zone!=game.districts.district)) or (bound and (not is_instance_valid(bound_node) or not bound_node.is_inside_tree() or bound_node.is_queued_for_deletion())):
			stop("sector")
			return
		if preview_only and bound: anchor=bound_node.global_position
		if hand>=0:
			hold+=dt
			if hold>=.55:
				stop("skip")
				return
		lens.animator.advance(dt)
		t=lens.elapsed
		if t>=track.duration: stop("complete")
		else: _render()
		return
	t+=dt*(3. if fast else 1.)
	match mode:
		"intro":
			if t>=2.25: _menu()
		"menu": _menu_view()
		"descent":
			lens.camera.fov=lerpf(start_fov,lens.previous.fov,smoothstep(0.,1.65,t))
			lens.camera.global_transform=origin.interpolate_with(lens.previous.global_transform,smoothstep(0.,1.65,t))
			if t>=1.65 or reduced:
				stop("complete")
				if story: welcome.call_deferred()
		"credits":
			if t>=32.: stop("complete")
			else: _credits_camera()
	screen.queue_redraw()

func _live(dt:float):
	ports.poll()
	ambience-=dt
	if not story:
		if game.ui.menu!="" or not game.ready_to_play: return
		if fallback and game.seals.size()>gate_count:
			gate_count=game.seals.size()
			start("gate","seal/"+str(gate_count),game.city.gates[int(game.seals[-1])]+Vector3.UP*2.5,generation)
			return
		if fallback and game.stage==3 and game.hero.position.distance_to(game.boss.position)<94. and game.boss.visible:
			if start("guardian","forge",game.boss.global_position,generation,"",null,"",0,game.boss): return
		if not ports.has_wings and flying!=game.flying:
			flying=game.flying
			serial+=1
			audio.wing_motion("open" if flying else "fold",.85,"wing/"+str(serial))
		audio.field.cabin(game.car,audio)
		action_clock-=dt
		if not ports.has_impacts and game.car.occupied and action_clock<=0.:
			action_clock=1.42
			serial+=1
			if absf(game.car.velocity)>6.: audio.action_impact("tire",game.car.to_global(Vector3(-.7,.16,-1.)),.41,"tyre/"+str(serial))
		if not ports.has_impacts and game.car.swinging!=0 and not was_open:
			serial+=1
			audio.action_impact("door",game.car.position,.64,"car/"+str(serial))
		was_open=game.car.swinging!=0
		var aperture:=0.
		if game.car.swinging:
			aperture=absf(game.car.leaves[game.car.swinging].rotation.y)
		audio.space("cabin" if game.car.occupied else "street",aperture)
		if not ports.has_contacts and game.grounded and not game.car.occupied and "legs" in game.hero and game.hero.legs.size()==2:
			for i in 2:
				var point:Vector3=game.hero.legs[i][2].global_position
				var low:bool=point.y-game.hero.global_position.y<.16
				if low and not foot_low[i] and game.vel.length()>1.:
					serial+=1
					audio.footstep("puddle" if game.weather==2 else "asphalt","L" if i==0 else "R",point,.8,"sole/"+str(serial))
				foot_low[i]=low
		if ambience<=0.:
			ambience=.32
			audio.environment(1,not game.day,1. if game.weather==2 else 0.,1. if flying else .22,.6)
		return
	var c=game.districts
	var cl=game.get_node("Climate")
	audio.field.cabin(c.country.tour.car if c.active and c.country.driving() else null,audio)
	if ambience<=0.:
		ambience=.32
		var dark:bool=c.chapter.night if c.aurelia else (c.line.sky.mode!=0 if c.xinhai else (true if c.night_city else game.get_node("Weather").mode==1))
		audio.environment(3 if c.night_city else (2 if c.xinhai else (1 if c.aurelia else 0)),
			dark,cl.rainfall,cl.gust,cl.wetness,cl.state.mist)
		var riding:bool=story.aisle.active or is_instance_valid(c.journey.cabin) or (c.active and c.country.driving())
		audio.space("hall" if cl.indoors else ("cabin" if riding else "street"))
	if not fallback: return
	if c.aurelia and story.aisle.active and story.aisle.sitting:
		_mini("07",game.player.global_position,"rail","07   ·   Стекло дрожит")
	if c.xinhai:
		var port=c.canal.port(c)
		if port and port.index==1 and port.aboard and port.elapsed>1.1 and port.elapsed<port.DURATION-.65:
			_mini("ferry",port.boat.global_position,"water","Паром   ·   Вода под настилом")

func _mini(id:String, at:Vector3, sound:String, text:String):
	if moving.has(id):
		if OS.is_debug_build() and moving[id]!=Vector3.INF and at.distance_to(moving[id])>.45:
			print("MOTION ",id," metres=",at.distance_to(moving[id])," mode=",mode)
			moving[id]=Vector3.INF
		return
	if memory.played.has("mini/"+id): return
	moving[id]=at
	memory.finish("mini/"+id,game.world)
	screen.notice(text)
	audio.action_impact(sound,at,.56,selected+"/"+id)
	if OS.is_debug_build(): print("MINI ",id," ",at)

func _menu():
	mode="menu"
	t=0.
	screen.queue_redraw()

func _button(id:String):
	if id in audio.LEVELS:
		var value:float=audio.profile.get_value("mix",id,1.)
		audio.set_level(id,fposmod(value+.25,1.25))
	match id:
		"levels": setting=not setting
		"bars":
			bars=not bars
			licence.set_value("cinema","bars",bars)
			licence.save(OPTIONS)
		"play": play_requested(selected,generation)
		"continue":
			if not _known_slot(selected): cancelled(generation)
			else:
				request_continue.emit(selected,generation)
				if fallback:
					get_tree().set_meta("film_continue",selected)
					stop("transfer")
					game.enter_morozov.call_deferred()
		"intro","reduce":
			if id=="intro": no_intro=not no_intro
			else: reduced=not reduced
			licence.set_value("cinema",id,no_intro if id=="intro" else reduced)
			licence.save(OPTIONS)
		"mute": audio.mute(not audio.muted)
		"radio": audio.select_radio((audio.station+2)%4-1)
		"licenses": screen.licenses()
		"prev","next": screen.page(1 if id=="next" else -1)
		"back": screen.close_reader()
		"leave": stop("skip")
		"fast": fast=not fast
		"pause": frozen=not frozen
	screen.queue_redraw()

func _input(e):
	if mode=="":
		cuts.input(e)
		return
	if e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]:
		get_viewport().set_input_as_handled()
		if e.pressed and hand<0:
			hand=102+e.button_index
			hand_device=e.device
			if mode=="credits" or mode=="descent": stop("skip")
		elif not e.pressed and e.device==hand_device and hand==102+e.button_index:
			hold=0.
			hand=-1
		return
	if screen.manual and e is InputEventScreenDrag:
		screen.reader.get_v_scroll_bar().value-=e.relative.y
		get_viewport().set_input_as_handled()
		return
	if screen.manual and (e is InputEventMouseMotion or (e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT)): return
	if e is InputEventKey and (e.echo or e.physical_keycode not in [KEY_ESCAPE,KEY_ENTER,KEY_SPACE,KEY_P]):
		get_viewport().set_input_as_handled()
		return
	var k:int=e.physical_keycode if e is InputEventKey else 0
	var pointer:bool=e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT)
	if mode=="credits" and e is InputEventScreenDrag and not screen.manual:
		t=clampf(t-e.relative.y*.033,0.,31.99)
		screen.queue_redraw()
	get_viewport().set_input_as_handled()
	if not pointer and not k: return
	var id:int=e.index if e is InputEventScreenTouch else (100 if k else 101)
	if not e.pressed or e.is_canceled():
		if hand==id:
			hold=0.
			hand=-1
		return
	if k==KEY_ESCAPE:
		if screen.manual: screen.close_reader()
		elif setting: setting=false
		elif mode=="intro": _menu()
		elif mode=="credits": stop("skip")
		else: stop("cancel")
	elif mode=="descent": stop("skip")
	elif mode=="intro": _menu()
	elif mode=="scene":
		if k==KEY_P: stop("pause")
		elif hand<0: hand=id
	elif pointer:
		for action in screen.buttons:
			if screen.buttons[action].has_point(e.position):
				_button(action)
				break
	elif not screen.manual:
		if mode=="credits": _button("leave" if k==KEY_ENTER else "pause")
		elif mode=="menu": _button("play")

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		stop("focus")

func _exit_tree():
	stop("unload")
	ports.detach()

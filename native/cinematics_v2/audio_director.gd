extends Node3D
## One pool per live scene. Stream references belong to voices, not a global bank.
signal caption(text: String)
const ROOT := "res://assets/audio/cinematics_v2/"
const LEVELS := {"Master":"Общая громкость","Music":"Музыка","Ambient":"Окружение","SFX":"Эффекты","Voice":"Речь","Radio":"Радио","PhoneCall":"Телефон"}
const ZONES := ["north","bay","canal","gorge"]
const Lifetime=preload("voice_lifetime.gd")
var field=preload("sound_field.gd").new()
var survey:=0.
var caller:=""
var call_remaining:=0.
const WAVES := ["Эфир · Ветер","Хроника · Место 07","Помехи · 22:37"]
const LIMIT := 8
var pool: Array[AudioStreamPlayer3D] = []
var loops := {}
var targets := {}
var created := []
var original := {}
var seen := {}
var variations := {}
var snapshot := "street"
var opening := 0.
var lpf := AudioEffectLowPassFilter.new()
var room := AudioEffectReverb.new()
var outdoor := &"Ambient"
var duck := 0.
var zone := -1
var night := false
var detail := 3.
var serial := 0
var station := -1
var muted := false
var quiet:=false
var high:=false
var height_mix:=0.
var radio_db:=0.
var phone:=AudioStreamPlayer.new()
var last_steps:={}
var caption_delay:=0.
var shelter:=-1.
var wind_override:=-1.
var weather_owner:=false
var weather_id:=""
var blend_left:=0.
var bed_rate:=.64
var thunder_left:=-1.
var thunder_at:=Vector3.ZERO
var media_available:=true
var delivered:Node
var media_missing:=false
var pressure:=0
var started := 0
var rejected := 0
var rng := RandomNumberGenerator.new()
var music_db := 0.
var hush:=0.
var broadcast:=0.
var bulletin:=-1
const HISTORY:=["Хроника   /   У окна осталось место 07.","Биржа   /   Передача в 22:37.","Канал   /   Сигналы видны с воды."]
var old_players := {}
var climate
var contact_owned:=false
var mist:=0.
var profile := ConfigFile.new()
const PREFS := "user://cinematic_sound_v1.cfg"
var writable := true
var audible := DisplayServer.get_name()!="headless" or (OS.is_debug_build() and OS.get_cmdline_user_args().has("--cine-test"))

func _ready():
	process_mode=Node.PROCESS_MODE_PAUSABLE
	Lifetime.track(get_tree())
	delivered = get_node_or_null("../../Wave5Media")
	# Field transitions can also enter directly from a pre-Wave5 save.
	if not delivered and FileAccess.file_exists(preload("../core/packs/store.gd").ROOT+"/current"):
		delivered=preload("../core/packs/delivery.gd").new()
		add_child(delivered)
		delivered.open_installed()
	rng.seed = 223707
	# New project buses are removed in reverse order. Existing ones retain their settings.
	for bus in LEVELS:
		var i := AudioServer.get_bus_index(bus)
		if i<0:
			AudioServer.add_bus()
			i = AudioServer.bus_count-1
			AudioServer.set_bus_name(i,bus)
			created.append(bus)
		original[bus]=[AudioServer.get_bus_volume_db(i),AudioServer.is_bus_mute(i)]
	if AudioServer.get_bus_index("WinterExterior")==-1:
		var i := AudioServer.bus_count
		AudioServer.add_bus()
		outdoor = &"WinterExterior"
		AudioServer.set_bus_name(i,outdoor)
		AudioServer.set_bus_send(i,&"Ambient")
		created.append(outdoor)
		lpf.cutoff_hz=18500.
		room.room_size=.24
		room.damping=.78
		room.wet=0.
		AudioServer.add_bus_effect(i,lpf)
		AudioServer.add_bus_effect(i,room)
	for _i in LIMIT:
		var voice := AudioStreamPlayer3D.new()
		voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.max_db=-6.
		voice.set_meta("priority",-1)
		add_child(voice)
		pool.append(voice)
	phone.bus=&"PhoneCall"
	add_child(phone)
	phone.finished.connect(end_call)
	radio_db=original["Radio"][0]
	var err:=profile.load(PREFS)
	writable=err==ERR_FILE_NOT_FOUND or (err==OK and profile.get_value("mix","v",0)==1)
	music_db=original["Music"][0]
	if writable:
		for bus in LEVELS:
			var x=profile.get_value("mix",bus,false)
			if x is float and is_finite(x): set_level(bus,x,false)
		mute(profile.get_value("mix","mute",false)==true,false)
		var preset=profile.get_value("mix","wave",-1)
		if preset is int and preset>=0 and preset<3: select_radio(preset,false)

func bind(game):
	field.attach(game)
	if game.has_node("Campaign"):
		route(game.get_node("Campaign").cues.player,"Voice")
		climate=game.get_node("Climate")
		# Take over only contact audio. Snow prints, thunder and plot sounds still run.
		if climate.contact.footfall.is_connected(climate.sound._step):
			contact_owned=true
			climate.contact.footfall.disconnect(climate.sound._step)
			climate.contact.footfall.connect(_contact)
		for p in climate.sound.beds: route(p,outdoor)
		for p in climate.sound.spatial: route(p,outdoor if p==climate.sound.spatial.back() else &"SFX")
		climate.daylight.thunder.connect(_local_thunder)
	else:
		route(game.music,"Music")

func route(player, bus):
	if not old_players.has(player): old_players[player]=player.bus
	player.bus=bus if AudioServer.get_bus_index(bus)>=0 else &"Master"

func use_contacts(enable:bool):
	if not is_inside_tree() or not is_instance_valid(climate) or not contact_owned: return
	var hook=climate.contact.footfall
	if enable and not hook.is_connected(_contact): hook.connect(_contact)
	elif not enable and hook.is_connected(_contact): hook.disconnect(_contact)

func _contact(surface, point, force):
	serial+=1
	footstep(surface,"L" if climate.contact.left else "R",point,force,"contact/%d"%serial)

func _save(key, value):
	if not writable: return
	profile.set_value("mix","v",1)
	profile.set_value("mix",key,value)
	if profile.save(PREFS)!=OK: writable=false

func set_level(bus: String, value: float, persist:=true):
	if not LEVELS.has(bus) or not is_finite(value): return
	var db := linear_to_db(clampf(value,0.0001,1.))
	if bus=="Music": music_db=db
	if bus=="Radio": radio_db=db
	var idx := AudioServer.get_bus_index(bus)
	if idx>=0:
		AudioServer.set_bus_volume_db(idx,db)
		AudioServer.set_bus_mute(idx,value<=0. or (bus=="Master" and muted))
	if persist: _save(bus,value)

func mute(yes: bool, persist:=true):
	muted=yes
	if yes: end_call()
	AudioServer.set_bus_mute(0,yes or original.Master[1] or profile.get_value("mix","Master",1.)==0.)
	if persist: _save("mute",yes)

func select_radio(n: int, persist:=true):
	if n < -1 or n>2: return
	if station!=n:
		station=n
		broadcast=0.
		bulletin=-1
		_layer("radio","radio"+str(n) if n>=0 else "",.30,"Radio")
		caption.emit(WAVES[n] if n>=0 else "Радио выключено")
	if persist: _save("wave",n)

func _layer(group: String, key: String, gain: float, bus: String):
	if not audible or not media_available: return
	for name in loops.keys():
		if loops[name].get_meta("group")==group and name!=key: targets[name]=0.
	if key=="": return
	if not loops.has(key):
		# Keep only the two sides of this crossfade, even during rapid city changes.
		var pending := []
		for name in loops:
			if loops[name].get_meta("group")==group: pending.append(name)
		if pending.size()>=2:
			var a:String=pending[0]
			var b:String=pending[1]
			_drop(a if loops[a].volume_db<loops[b].volume_db else b)
		var source:=_sound(key)
		if not source: return
		var p:=AudioStreamPlayer.new()
		p.stream=source
		p.bus=bus
		p.volume_db=-80.
		p.set_meta("group",group)
		add_child(p)
		p.play()
		started+=1
		loops[key]=p
	targets[key]=gain

func _drop(key):
	var player=loops[key]
	player.stop()
	player.stream=null
	player.queue_free()
	loops.erase(key)
	targets.erase(key)

func environment(region: int, dark: bool, rain: float, wind: float, wetness: float, fog:=0.):
	if region<0 or region>=4: return
	if wind_override>=0.: wind=wind_override
	if weather_owner: rain=1. if weather_id in ["rain","storm","thunderstorm","sunshower","chrono_storm","held_rain"] else 0.
	# Climate already owns the district's diffuse wind/rain beds.
	if is_instance_valid(climate): rain=0.; wind=0.
	if zone!=region:
		end_call()
		thunder_left=-1.
		for p in pool:
			if p.get_meta("priority")<3: p.stop()
		detail=1.6
	zone=region
	mist=clampf(fog,0.,1.)
	night=dark
	_layer("place",ZONES[zone]+("_night" if night else "_day"),.25,outdoor)
	_layer("weather","rain" if rain>.04 else "",clampf(.14*rain+.08*wetness,0.,.24),outdoor)
	_layer("wind","air" if wind>.18 else "",clampf(wind*.20,0.,.22),outdoor)

func space(where: String, door:=0.):
	if where in ["street","cabin","hall","tunnel"]:
		snapshot=where
		opening=clampf(door,0.,1.)

func once(id: String) -> bool:
	if id.is_empty() or seen.has(id): return false
	seen[id]=true
	if seen.size()>512:
		# Iteration is insertion-ordered; avoid copying all 513 keys per new cue.
		var oldest := ""
		for key: String in seen:
			oldest = key
			break
		seen.erase(oldest)
	return true

func footstep(surface: String, foot: String, world_position: Vector3, intensity: float, event_id: String):
	surface={"wet":"puddle","ice":"snow","water":"puddle","cobble":"stone"}.get(surface,surface)
	if not surface in ["snow","asphalt","stone","wood","metal","puddle"]: return
	if not once(event_id): return
	var now:=Engine.get_physics_frames()
	if foot not in ["L","R"]: return
	if now-int(last_steps.get(foot,-1000))<maxi(1,Engine.physics_ticks_per_second/20): return
	last_steps[foot]=now
	if caption_delay<=0.:
		caption.emit("Шаги · "+{"snow":"снег","puddle":"вода","wood":"дерево","asphalt":"асфальт","stone":"камень","metal":"металл"}[surface])
		caption_delay=1.4
	var n:=int(variations.get(surface,0))
	variations[surface]=(n+1)%3
	_fire(surface+str(n),world_position,intensity,2,12.,("L" if foot=="L" else "R"))

func action_impact(kind: String, point: Vector3, intensity: float, event_id: String, cinematic:=false):
	if not kind in ["door","switch","lever","rail","tire","wiper","wing","bell","rewind","core","knock","heat","cafe","water","gull","stone_echo","train"]: return
	if not once(event_id): return
	if kind=="door": caption.emit("Дверь · щелчок")
	var important:=kind in ["bell","rewind","core","knock"]
	if important:
		caption.emit({"bell":"◉  Звон вдали","rewind":"↶  Откат","knock":"•  Стук","core":"◉  Ядро"}[kind])
		duck=1.25
	_fire(kind,point,intensity,3 if important else 1,64. if important else 30.,"",cinematic)

func wing_motion(phase: String, intensity: float, event_id: String):
	var cam=get_viewport().get_camera_3d()
	if cam and phase in ["open","stroke","fold"]:
		action_impact("wing",cam.global_position-cam.global_basis.z,intensity,event_id)

func _fire(key: String, point: Vector3, intensity: float, priority: int, reach: float, foot:="", cinematic:=false):
	if not audible or muted or intensity<=0. or not point.is_finite(): return
	var cam=get_viewport().get_camera_3d()
	var far:bool=cam!=null and cam.global_position.distance_to(point)>16.
	if cam and cam.global_position.distance_to(point)>reach: return
	var pick=null
	for p in pool:
		if p.playing and far and priority<3 and p.get_meta("kind","")==key: return
		if not p.playing: pick=p
		elif p.get_meta("priority")<priority and (not pick or (pick.playing and p.get_meta("priority")<pick.get_meta("priority"))): pick=p
	if not pick:
		rejected+=1
		return
	var source:=_sound(key)
	if not source: return
	pick.stop()
	pick.set_meta("cinematic",cinematic)
	pick.set_meta("kind",key)
	pick.set_meta("priority",priority)
	pick.set_meta("foot",foot)
	pick.global_position=point
	pick.bus=outdoor if priority==0 else &"SFX"
	pick.max_distance=reach
	pick.unit_size=9. if priority==0 else (4. if priority==3 else 1.5)
	pick.pitch_scale=rng.randf_range(.966,1.035)
	pick.volume_db=linear_to_db(clampf(intensity,.01,1.))-(9 if priority==3 else 16)
	if quiet: pick.volume_db=clampf(pick.volume_db,-24.,-16.)
	pick.stream=source
	pick.play()

func silence(amount:float):
	hush=clampf(amount,0.,1.)

func _process(dt):
	caption_delay-=dt
	blend_left=maxf(0.,blend_left-dt)
	height_mix=move_toward(height_mix,1. if high else 0.,dt*.68)
	if thunder_left>=0.:
		thunder_left-=dt
		if thunder_left<=0.:
			thunder_left=-1.
			if not high: _play_thunder()
	if caller!="":
		call_remaining-=dt
		if call_remaining<=0.: finish_link(caller,true)
	if not phone.playing and phone.stream: end_call()
	var r:=AudioServer.get_bus_index("Radio")
	if r>=0: AudioServer.set_bus_volume_db(r,move_toward(AudioServer.get_bus_volume_db(r),radio_db-(14. if phone.playing or caller!="" else (6. if duck>0. else 0.)),dt*48.))
	if outdoor!=&"Ambient":
		var idx:=AudioServer.get_bus_index(outdoor)
		var loss:=height_mix*30.+(maxf(0.,shelter)*9.)
		if idx>=0: AudioServer.set_bus_volume_db(idx,move_toward(AudioServer.get_bus_volume_db(idx),-loss,dt*32.))
	if station==1:
		broadcast+=dt
		var page:=int(broadcast/6.)
		if page!=bulletin:
			bulletin=page
			caption.emit(HISTORY[page%3])
	for p in pool:
		if not p.playing and p.stream: p.stream=null
	var cutoff:float={"street":18500.,"hall":4100.,"cabin":1160.,"tunnel":2850.}[snapshot]
	survey-=dt
	var lens=get_viewport().get_camera_3d()
	if lens and survey<=0.:
		survey=.24
		field.update(lens.global_position)
	cutoff*=1.-.31*mist
	if shelter>=0.: cutoff=lerpf(cutoff,1200.,shelter)
	var wet:float={"street":0.,"hall":.091,"cabin":.027,"tunnel":.14}[snapshot]
	if snapshot=="street":
		wet=lerpf(wet,.14,field.tunnel)
		cutoff=lerpf(cutoff,3400.,field.tunnel)
	lpf.cutoff_hz=lerpf(lpf.cutoff_hz,lerpf(cutoff,18500.,opening),1.-exp(-8.*dt))
	room.wet=lerpf(room.wet,wet*(1.-opening),1.-exp(-6.*dt))
	duck=maxf(0.,duck-dt)
	var m:=AudioServer.get_bus_index("Music")
	if m>=0: AudioServer.set_bus_volume_db(m,move_toward(AudioServer.get_bus_volume_db(m),music_db-(8. if duck>0 else 0.),dt*26.))
	for k in loops.keys():
		var p=loops[k]
		var gain:=move_toward(db_to_linear(p.volume_db),targets[k]*(1.-hush*.999),dt*(bed_rate if blend_left>0. else .64))
		if gain<=.0001 and targets[k]==0.: _drop(k)
		else: p.volume_db=linear_to_db(maxf(gain,.0001))
	detail-=dt
	if pressure==0 and detail<=0. and zone>=0 and lens and not field.closest.is_empty():
		detail=rng.randf_range(6.,11.)
		var source:Dictionary=field.closest
		_fire(source.cue,source.point,.54,0,source.radius)

# A live call owns only its own duck. A stale hang-up cannot unmute a later call.
func begin_link(id:String, text:String, maximum:=90.) -> bool:
	if id.is_empty() or caller!="" or not is_finite(maximum): return false
	caller=id
	call_remaining=clampf(maximum,1.,180.)
	caption.emit(text.left(140))
	return true

func finish_link(id:String,lost:=false):
	if caller=="" or caller!=id: return
	caller=""
	call_remaining=0.
	if lost: caption.emit("Связь прервалась")

func stats():
	return {"playing":pool.filter(func(p):return p.playing).size(),"loops":loops.size(),"max":LIMIT,
		"effects":2 if outdoor==&"WinterExterior" else 0,"starts":started,"rejected":rejected}

func _exit_tree():
	end_call()
	if is_instance_valid(climate):
		use_contacts(false)
		if contact_owned and is_instance_valid(climate.sound) and not climate.contact.footfall.is_connected(climate.sound._step):
			climate.contact.footfall.connect(climate.sound._step)
	for p in old_players:
		if is_instance_valid(p): p.bus=old_players[p]
	for p in pool: Lifetime.release(p)
	for key in loops: Lifetime.release(loops[key])
	loops.clear()
	old_players.clear()
	field.owner=null
	for bus in original:
		var idx:=AudioServer.get_bus_index(bus)
		if idx>=0:
			AudioServer.set_bus_volume_db(idx,original[bus][0])
			AudioServer.set_bus_mute(idx,original[bus][1])
	created.reverse()
	for bus in created:
		var idx:=AudioServer.get_bus_index(bus)
		if idx>0: AudioServer.remove_bus(idx)

func end_track():
	for voice in pool:
		if voice.get_meta("cinematic",false):
			voice.stop()
			voice.stream=null
			voice.set_meta("cinematic",false)

func critical(kind:String, at:Vector3, level:float, id:String):
	action_impact(kind,at,level,id,true)

func _sound(key:String) -> AudioStream:
	if not media_available: return null
	if is_instance_valid(delivered):
		var data:PackedByteArray=delivered.store.media_bytes("audio_extra",key+".ogg")
		if data.size():
			var clip:=AudioStreamOggVorbis.load_from_buffer(data)
			if clip:
				clip.loop=key.begins_with("radio") or key.ends_with("_day") or key.ends_with("_night") or key in ["air","rain"]
				return clip
	var path:=ROOT+key+".ogg"
	if not ResourceLoader.exists(path):
		media_missing=true
		end_call()
		return null
	return load(path) as AudioStream

func call_cue(cue:String, event_id:String) -> bool:
	# One authorized local cue. Never use a path or a microphone from a command.
	if cue!="echo.tomorrow" or not once("call/"+event_id): return false
	caption.emit("Эхо · сообщение из завтра")
	if muted or not audible: return true
	var stream:=_sound("knock")
	if not stream: return false
	phone.stream=stream
	phone.volume_db=-13.
	phone.play()
	return true

func end_call():
	Lifetime.release(phone)
	finish_link(caller)
	var r:=AudioServer.get_bus_index("Radio")
	if r>=0: AudioServer.set_bus_volume_db(r,radio_db)

func _local_thunder(_at:Vector3):
	if not high: caption.emit("Гром")

func _play_thunder():
	caption.emit("Гром")
	if muted or not audible: return
	# In the field the existing spatial weather voice plays its own strike.
	if is_instance_valid(climate): return
	var path:="res://assets/environment_sfx/thunder.ogg"
	if not ResourceLoader.exists(path): return
	for p in pool:
		if p.playing: continue
		p.bus=outdoor
		p.stream=load(path)
		p.global_position=thunder_at
		p.volume_db=-19. if quiet else -10.
		p.pitch_scale=1.
		p.max_distance=1500.
		p.unit_size=260.
		p.set_meta("priority",2)
		p.set_meta("cinematic",false)
		p.play()
		break

func weather_changed(id:String,seconds:float):
	if not is_finite(seconds): return
	weather_id=id
	weather_owner=true
	blend_left=clampf(seconds,0.,20.)
	bed_rate=.25/maxf(.05,blend_left)

func wind_updated(direction:Vector3, strength:float):
	if direction.is_finite() and is_finite(strength): wind_override=clampf(strength,0.,1.)

func thunder_strike(delay:float, at:Vector3):
	if is_instance_valid(climate) or high or not is_finite(delay) or not at.is_finite(): return
	thunder_at=at
	thunder_left=clampf(delay,0.,25.)

func cloud_layer_crossed(up:bool):
	high=up
	if high: thunder_left=-1.

func cabin_shelter_changed(amount:float):
	if is_finite(amount): shelter=clampf(amount,0.,1.)

func reset_external():
	high=false
	shelter=-1.
	weather_owner=false
	wind_override=-1.
	thunder_left=-1.
	end_call()


func memory_pressure(level:int):
	pressure=level
	if level<=0: return
	for p in pool:
		if not p.playing or p.get_meta("priority",-1)==0:
			p.stop()
			p.stream=null
	for k in loops.keys():
		if targets[k]==0.: _drop(k)

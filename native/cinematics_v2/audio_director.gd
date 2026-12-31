extends Node3D
## One pool per live scene. Stream references belong to voices, not a global bank.
signal caption(text: String)
const ROOT := "res://assets/audio/cinematics_v2/"
const LEVELS := {"Master":"Общая громкость","Music":"Музыка","Ambient":"Окружение","SFX":"Эффекты","Voice":"Речь","Radio":"Радио"}
const ZONES := ["north","bay","canal","gorge"]
const DISTANT := [["heat","train"],["gull","cafe"],["water","rail"],["stone_echo","bell"]]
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
var audible := DisplayServer.get_name()!="headless"

func _ready():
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
	if game.has_node("Campaign"):
		route(game.get_node("Campaign").cues.player,"Voice")
		climate=game.get_node("Climate")
		# Take over only contact audio. Snow prints, thunder and plot sounds still run.
		if climate.contact.footfall.is_connected(climate.sound._step):
			contact_owned=true
			climate.contact.footfall.disconnect(climate.sound._step)
			climate.contact.footfall.connect(_contact)
		for p in climate.sound.beds: route(p,outdoor)
		for p in climate.sound.spatial: route(p,"SFX")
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
	var idx := AudioServer.get_bus_index(bus)
	if idx>=0:
		AudioServer.set_bus_volume_db(idx,db)
		AudioServer.set_bus_mute(idx,value<=0. or (bus=="Master" and muted))
	if persist: _save(bus,value)

func mute(yes: bool, persist:=true):
	muted=yes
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
	if not audible: return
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
		var p:=AudioStreamPlayer.new()
		p.stream=load(ROOT+key+".ogg")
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
	if zone!=region:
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
	if seen.size()>512: seen.erase(seen.keys()[0])
	return true

func footstep(surface: String, foot: String, world_position: Vector3, intensity: float, event_id: String):
	surface={"wet":"puddle","ice":"snow","water":"puddle","cobble":"stone"}.get(surface,surface)
	if not surface in ["snow","asphalt","stone","wood","metal","puddle"]: return
	if not once(event_id): return
	var n:=int(variations.get(surface,0))
	variations[surface]=(n+1)%3
	_fire(surface+str(n),world_position,intensity,2,12.,("L" if foot=="L" else "R"))

func action_impact(kind: String, point: Vector3, intensity: float, event_id: String, cinematic:=false):
	if not kind in ["door","switch","lever","rail","tire","wiper","wing","bell","rewind","core","knock","heat","cafe","water","gull","stone_echo","train"]: return
	if not once(event_id): return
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
	pick.stream=load(ROOT+key+".ogg")
	pick.play()

func silence(amount:float):
	hush=clampf(amount,0.,1.)

func _process(dt):
	if station==1:
		broadcast+=dt
		var page:=int(broadcast/6.)
		if page!=bulletin:
			bulletin=page
			caption.emit(HISTORY[page%3])
	for p in pool:
		if not p.playing: p.stream=null
	var cutoff:float={"street":18500.,"hall":4100.,"cabin":1160.,"tunnel":2850.}[snapshot]
	cutoff*=1.-.31*mist
	var wet:float={"street":0.,"hall":.091,"cabin":.027,"tunnel":.14}[snapshot]
	lpf.cutoff_hz=lerpf(lpf.cutoff_hz,lerpf(cutoff,18500.,opening),1.-exp(-8.*dt))
	room.wet=lerpf(room.wet,wet*(1.-opening),1.-exp(-6.*dt))
	duck=maxf(0.,duck-dt)
	var m:=AudioServer.get_bus_index("Music")
	if m>=0: AudioServer.set_bus_volume_db(m,move_toward(AudioServer.get_bus_volume_db(m),music_db-(8. if duck>0 else 0.),dt*26.))
	for k in loops.keys():
		var p=loops[k]
		var gain:=move_toward(db_to_linear(p.volume_db),targets[k]*(1.-hush*.999),dt*.64)
		if gain<=.0001 and targets[k]==0.: _drop(k)
		else: p.volume_db=linear_to_db(maxf(gain,.0001))
	detail-=dt
	var lens=get_viewport().get_camera_3d()
	if detail<=0. and zone>=0 and lens:
		serial+=1
		detail=rng.randf_range(6.,11.)
		var index:=serial%2
		var offset:=Vector3(11. if index else -7.,1.,-18. if index else 4.)
		_fire(DISTANT[zone][index],lens.global_position+offset,.65,0,58.)

func stats():
	return {"playing":pool.filter(func(p):return p.playing).size(),"loops":loops.size(),"max":LIMIT,
		"effects":2 if outdoor==&"WinterExterior" else 0,"starts":started,"rejected":rejected}

func _exit_tree():
	if is_instance_valid(climate):
		use_contacts(false)
		if contact_owned and is_instance_valid(climate.sound) and not climate.contact.footfall.is_connected(climate.sound._step):
			climate.contact.footfall.connect(climate.sound._step)
	for p in old_players:
		if is_instance_valid(p): p.bus=old_players[p]
	for p in pool: p.stop()
	for key in loops: loops[key].stop()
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

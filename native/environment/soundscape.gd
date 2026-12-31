extends Node3D
## Three diffuse weather beds and five spatial voices, one reserved for thunder.
## The scene owns every player. Never edit buses or change story playback.
const ROOT := "res://assets/environment_sfx/"
const BEDS := ["wind","rain","roof"]
const LOCAL := 4
const FOOT := {
	&"snow":["snow1","snow3","snow2"], &"ice":["ice3","ice2","ice1"],
	&"wood":["wood1","wood2","wood3"], &"wet":["wet1","wet3","wet2"],
	&"stone":["stone3","stone2","stone1"], &"water":["wet2","splash","wet3"]
}
const RUB := ["brush1","brush3","brush2"]
const TIMBRE := [1.04,.91,.97,.78]
# With a null display there is no listener to serve. The integration probe
# explicitly enables real playback with Godot's Dummy mixer.
var audible := DisplayServer.get_name()!="headless" or OS.get_cmdline_user_args().has("--isolated-weather")
var beds: Array[AudioStreamPlayer] = []
var spatial: Array[AudioStreamPlayer3D] = []
var samples := {}
var listener := Vector3.INF
var region := -1
var foot_index := 0
var clang := 0.
var trickle := 0.
var wind_gap := 0.
var last_beat := -1
var machine := -1
var loss := 0.
var overhead := 0.
var played := 0
var last_step := ""
var strength := Vector3.ZERO

func _clip(id: String) -> AudioStreamOggVorbis:
	if not samples.has(id):
		samples[id] = load(ROOT+id+".ogg")
	return samples[id]

func attach(climate, props):
	name = "WeatherFoley"
	climate.add_child(self)
	for id in BEDS:
		var player := AudioStreamPlayer.new()
		var loop := _clip(id).duplicate() as AudioStreamOggVorbis
		loop.loop = true
		player.stream = loop
		player.volume_db = -80.
		beds.append(player)
		add_child(player)
	for j in LOCAL+1:
		var voice := AudioStreamPlayer3D.new()
		voice.max_distance = 1500. if j==LOCAL else 23.
		voice.unit_size = 325. if j==LOCAL else 2.25
		voice.max_db = -4.
		voice.panning_strength = .64
		voice.attenuation_filter_cutoff_hz = 2900.
		spatial.append(voice)
		add_child(voice)
	for group in FOOT.values():
		for id in group: _clip(id)
	for id in ["gust","thunder","drop1","drop2","iron1","iron2","knock","cloth","ceramic"]+RUB:
		_clip(id)
	climate.contact.footfall.connect(_step)
	climate.daylight.thunder.connect(_thunder)
	props.struck.connect(_prop)

func _emit(id: String, at: Vector3, db: float, pitch: float, priority := false):
	var slot := LOCAL
	if id!="thunder":
		slot = -1
		for j in LOCAL:
			if not spatial[j].playing:
				slot = j
				break
		if slot<0:
			if not priority: return
			slot = foot_index%LOCAL
	var voice := spatial[slot]
	voice.stop()
	voice.global_position = at
	voice.stream = _clip(id)
	voice.pitch_scale = pitch
	voice.volume_db = db-(loss if not priority else 0.)
	voice.attenuation_filter_db = -10.-loss
	if audible: voice.play()
	played += 1

func _step(kind: StringName, at: Vector3, power: float):
	foot_index += 1
	last_step = FOOT[kind][foot_index%3]
	_emit(last_step,at,-22.+power*7.,.965+.027*(foot_index%4),true)
	if overhead<.5 and _foliage(at):
		_emit(RUB[foot_index%3],at+Vector3.UP*.14,-26.,1.12)

func _prop(kind: String, at: Vector3, power: float):
	if clang>0.: return
	var id := "knock"
	match kind:
		"Spanner","PR_Hammer","metal_trash_can","PR_Basin","ServiceLeaf":
			id = "iron1" if played%2 else "iron2"
		"PR_Ewer","Tea": id = "ceramic"
		"Sack","Mix","PR_Folio","PR_Sack","PR_Pannier","Pendant": id = "cloth"
	clang = .092
	_emit(id,at,-21.+6.*power,.89+.19*power,true)

func _thunder(at: Vector3):
	_emit("thunder",at,-5. if region==1 else -9.,.97 if region==1 else .83)

func _mix(index: int, level: float, rate: float):
	var bed := beds[index]
	if level<.001:
		if bed.playing: bed.stop()
		return
	bed.volume_db = linear_to_db(level)
	bed.pitch_scale = rate
	if audible and not bed.playing: bed.play()

func update(climate, eye: Vector3, dt: float):
	var air = climate.state
	var jumped := listener.distance_squared_to(eye)>900.
	listener = eye
	if region!=air.region or jumped:
		for bed in beds: bed.stop()
		overhead = float(climate.canopy.blocked)
		loss = 17. if climate.indoors else (6. if climate.canopy.blocked else 0.)
		for voice in spatial: voice.stop()
		region = air.region
		clang = 0.
		machine = -1
		trickle = .34
		wind_gap = 1.3
		strength = Vector3.ZERO
	clang -= dt
	trickle -= dt
	wind_gap -= dt
	var blend := 1.-exp(-dt*5.)
	overhead = lerpf(overhead,float(climate.canopy.blocked),blend)
	loss = lerpf(loss,17. if climate.indoors else (6. if climate.canopy.blocked else 0.),blend)
	var breeze := clampf(air.wind_velocity.length()/14.,.0,1.)
	var rain: float = air.rainfall
	var height := smoothstep(3.,38.,eye.y)*(1.-overhead)
	var target := Vector3((.027+.12*breeze)*(1.+.37*height)*db_to_linear(-loss),
		rain*.21*(1.-overhead),rain*.16*overhead*db_to_linear(-loss*.35))
	# Ease the existing beds through the deck. Never start another player.
	var director=climate.scene.get_node_or_null("RenderV4")
	if director and not director.photo.token and not director.light.mix_state.is_empty():
		var mix_state:Dictionary=director.light.mix_state
		var below:float=1.-.95*mix_state.above
		target*=Vector3(1.-.67*mix_state.above,below,below)*(1.-.46*mix_state.cloud)
		if director.fx.hold:target.y*=.12
	strength = strength.lerp(target,blend)
	_mix(0,strength.x,TIMBRE[region]+.057*breeze)
	_mix(1,strength.y,1.02-.084*overhead)
	_mix(2,strength.z,.88)
	var flow := Vector3(air.wind_velocity.x,0,air.wind_velocity.y).normalized()
	if wind_gap<=0. and air.gust>.73:
		wind_gap = 6.6
		_emit("gust",eye-flow*4.,-19.,TIMBRE[region])
	if region==3: _mechanism(climate.scene.districts.night_city.streets,eye)
	if trickle>0.: return
	if climate.indoors: return
	if region==2 and absf(eye.z)<15. and eye.y<6.:
		var bank := Vector3(eye.x,-.55,clampf(eye.z,-9.4,9.4))
		_emit("splash",bank,-20.,.73+.25*breeze)
		trickle = 1.3+.23*(played%5)
	elif maxf(rain,air.melt_mm_h*.044)>.13 and climate.canopy.edge.is_finite():
		_emit("drop1" if played%2 else "drop2",climate.canopy.edge,-15.,.88+.19*rain)
		trickle = 1.48-.96*rain

# Called only at foot contact. Query authored roots, never the visible GPU buffer
# or the bounding box of a whole planting strip.
func _foliage(p: Vector3) -> bool:
	for patch: Node3D in get_tree().get_nodes_in_group(&"brush_sites"):
		if not patch.is_visible_in_tree(): continue
		var local := patch.to_local(p)
		for root in patch.get_meta(&"brush_roots"):
			var at: Vector3 = root.origin if root is Transform3D else root
			if at.distance_squared_to(local)<.365: return true
	return false

func _exit_tree():
	for bed in beds: bed.stop()
	for voice in spatial: voice.stop()

# Follow the authored clock wheel and the press at bottom dead centre.
# Reuse two existing foley samples and the capped spatial pool.
func _mechanism(streets, eye: Vector3):
	var i := roundi((eye.x-16000.)/100.)
	if i<1 or i>2 or (streets.bits & (1<<i))==0 or i>=streets.machines.size():
		machine = -1
		return
	var pivot: Vector3 = streets.machines[i].global_position
	if pivot.distance_squared_to(eye)>19.*19.:
		machine = -1
		return
	var beat := floori(streets.clock*1.5) if i==1 else floori(streets.clock/PI+.25)
	if machine==i and beat!=last_beat:
		if i==1: _emit("iron1" if beat%2 else "iron2",pivot,-17.,1.17 if beat%2 else .98)
		else: _emit("knock",pivot,-10.,.75)
	machine = i
	last_beat = beat

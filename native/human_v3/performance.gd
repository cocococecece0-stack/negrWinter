extends RefCounted
## Masked layers for the expedition skeleton. No track controls the capsule.
const CLIPS: AnimationLibrary = preload("res://assets/human_v3/actions.tres")
const UPPER = [1,2,9,10,11,12]
var activity := preload("res://native/living/people_v4/activity.gd").new()
var index := 0
var rate := 1.
var previous_sit := 0.
var rising := false
var interest := 0.
var in_air := false
var flight_time := 0.
var landing := 1.
var action := &"idle"
var elapsed := 0.
var reversing := false
var hold := false
var late := false
var exposure := 0.
var braced := 0.
var outfit_mesh := 0
var named := false
var articulation := 0.
var accent_step := -1
var powder_step := -1
var stance_shift := 0.
# Signed jaw and cheek offsets in metres, textile warmth, grey fraction.
# A passing resident can share the named neighbour's pattern without
# inheriting her exact proportions. No per-character material allocation.
const PROFILES := [
	Vector4(.0027,-.0011,.86,.19), Vector4(-.0018,.0022,-.7,.015),
	Vector4(.0014,.0028,.45,.05), Vector4(-.0025,-.0011,-.93,.26),
	Vector4(.0033,.0003,-.3,.03), Vector4(-.0009,.0015,.68,.11)
]

func identity(w):
	if w.is_player or not w.garment.mesh: return
	var mesh_id: int = w.garment.mesh.get_instance_id()
	var partner: bool = w.has_meta(&"partner_id")
	if mesh_id==outfit_mesh and partner==named: return
	outfit_mesh=mesh_id
	accent_step=-1
	powder_step=-1
	named=partner
	# The look selector already takes index modulo three. Advance every
	# three seeds to avoid aliasing each cut to just two profiles.
	var variant := posmod(floori(index/3.)+int(w.person_id)*5,PROFILES.size())
	var profile: Vector4 = Vector4.ZERO if named else PROFILES[variant]
	w.garment.set_instance_shader_parameter(&"variation",profile)
	for part in w.rig.get_children():
		if part.name==&"PartnerLocks":
			part.set_instance_shader_parameter(&"variation",profile)

# Independent of Expression.sample, which already owns Blink, AA and
# fixation. Reuse the bracing/exposure supplied by the local weather actor.
func response(w):
	var accent:=articulation*(.59+.28*sin(elapsed*4.47+float(index))+.13*cos(elapsed*6.71))
	var beat:=roundi(accent*32.)
	if beat!=accent_step:
		accent_step=beat
		w.garment.set_instance_shader_parameter(&"emphasis",beat/32.)
	var flakes:=roundi(clampf(braced,0.,1.)*16.)
	if flakes==powder_step:return
	powder_step=flakes
	w.garment.set_instance_shader_parameter(&"powder",flakes/16.)
	for part in w.rig.get_children():
		if part.name in [&"Brim",&"PartnerScarf",&"Workwear"]:
			part.set_instance_shader_parameter(&"powder",flakes/16.)

func bearing(w,pose:Array,sit:float,dt:float):
	if w.dormant or w.is_player or reversing or hold: return
	var free:float=(1.-sit)*(1.-w.work)*(1.-braced)
	var step:float=w.blend*free
	var phase:float=w.cycle*TAU
	var running:float=smoothstep(2.,5.4,w.pace)
	# The pelvis and foot locks retain the sampled chain. Carry the weight
	# through the thorax with different attack and release at a stop.
	var follow:=sin(phase-.45)*step*(.028+.018*running)
	stance_shift=lerpf(stance_shift,follow,1.-exp(-13.*dt))
	pose[1]=Quaternion(Vector3.BACK,stance_shift)*pose[1]
	pose[2]=Quaternion(Vector3.BACK,-.68*stance_shift)*pose[2]
	var talking:bool=w.speaking and action in [&"chat",&"talk",&"nod"]
	articulation=lerpf(articulation,float(talking),1.-exp(-8.*dt))
	response(w)
	if articulation>.005:
		var phrase:=sin(elapsed*4.47+float(index))*.034+sin(elapsed*7.62)*.014
		pose[2]=Quaternion(Vector3.RIGHT,articulation*phrase)*pose[2]
	if step>.01 and w.life_action==&"" and not (w.busy or w.engaged or w.speaking):
		var settle:=cos(phase-.61)*step*(.022+.027*running)
		pose[10]=Quaternion(Vector3.RIGHT,settle)*pose[10]
		pose[12]=Quaternion(Vector3.RIGHT,-settle)*pose[12]

func seed(id: int):
	index = id
	outfit_mesh=0
	articulation=0.
	stance_shift=0.
	rate = .91+.034*posmod(id*5,7)
	elapsed = fposmod(1.711*id,19.)

static func overlay(pose: Array, key: StringName, phase: float, weight: float):
	var clip := CLIPS.get_animation(key)
	var at := clampf(phase,0.,1.)*clip.length
	for j in UPPER:
		var q: Quaternion = pose[j]
		pose[j] = q.slerp(clip.rotation_track_interpolate(j,at).normalized(),weight)

func arms(w, pose: Array, sit: float, dt: float):
	elapsed += (-dt if reversing else dt)*rate
	if absf(sit-previous_sit)>.0001: rising = sit<previous_sit
	previous_sit = sit
	identity(w)
	if w.current_lod=="mobile_far": return
	var close: bool = absf(w.looking)>.14 or w.engaged or w.speaking
	braced = lerpf(braced,exposure if sit==0. else 0.,1.-exp(-3.*dt))
	interest = lerpf(interest,float(close),1.-exp(-4.5*dt))
	var still: float = 1.-w.blend
	var beat := fposmod(elapsed,8.)
	action = &"idle"
	# Let an interrupted job trail off while the greeting comes in. Keep
	# the arms continuous across the first and last frame at the bench.
	if w.is_player:
		if w.gesture>.001:
			action = &"reach"
			overlay(pose,action,.23+.34*w.gesture,w.gesture)
	elif sit<.25:
		var stand := 1.-smoothstep(0.,.25,sit)
		if w.work>.001:
			var t := fposmod(elapsed,5.7)
			action = &"reach" if t<2.65 else &"lift"
			var u := t/2.65 if t<2.65 else (t-2.65)/3.05
			overlay(pose,action,u,stand*w.work*smoothstep(0.,.15,u)*(1.-smoothstep(.78,1.,u)))
		var free: float = still*stand*(1.-w.work)
		if free>.001:
			if (beat<4.4 or late) and interest<.999:
				action = &"wait"
				var fold := .79 if late else smoothstep(0.,.7,beat)*(1.-smoothstep(3.6,4.4,beat))
				overlay(pose,action,fposmod(elapsed/2.5,1.),free*fold*(1.-interest))
			if interest>.001:
				action = &"nod" if posmod(index,3)==1 and not w.speaking else &"talk"
				overlay(pose,action,fposmod(elapsed/2.93,1.),interest*free)
	if sit>0.:
		# Keep the PR85 seat arc and leg contact, layer the recorded trunk
		# and arm trajectories in both directions through the same rail.
		if sit<1.:
			action = &"rise" if rising else &"sit"
			overlay(pose,action,1.-sit if rising else sit,smoothstep(0.,.25,sit)*(1.-smoothstep(.74,1.,sit)))
		var talk := maxf(interest,smoothstep(1.,2.,beat)*(1.-smoothstep(4.,5.,beat)))
		var settled := smoothstep(.58,1.,sit)
		overlay(pose,&"rest",fposmod(elapsed/1.667,1.),settled)
		if talk>.001: overlay(pose,&"chat",fposmod(elapsed/2.933,1.),talk*settled)
		if sit>=1.: action = &"chat" if talk>.5 else &"rest"
	if not w.dormant:
		if not w.is_player and (w.life_action!=&"" or w.busy or close or activity.context!=&"" or activity.take!=&"" or activity.fade>.001):
			activity.apply(w,pose,self,sit,dt)
		# Quiet shifts of weight and breath use independent frequencies.
		var rest: float = still*(1.-w.work)*(1.-interest)
		if rest>.002:
			pose[1] = Quaternion(Vector3.RIGHT,.012*sin(elapsed*1.68)*rest)*pose[1]
			pose[2] = Quaternion(Vector3.UP,.043*sin(elapsed*.83)*rest)*pose[2]
			pose[13].x+=.009*sin(elapsed*.94)*rest*(1.-sit)
	bearing(w,pose,sit,dt)
	# Gaze leads the turn, then the torso follows it. Both are additive.
	pose[1] = Quaternion(Vector3.UP,.21*w.looking-.19*w.lag)*pose[1]
	if braced>.001:
		pose[1] = Quaternion(Vector3.RIGHT,-.09*braced)*pose[1]
		pose[2] = Quaternion(Vector3.RIGHT,-.14*braced)*pose[2]

func flight(w, pose: Array, dt: float) -> Array:
	if w.airborne!=in_air:
		in_air = w.airborne
		flight_time = 0.
		landing = 1. if in_air else 0.
	if in_air:
		flight_time += dt
		var takeoff: Array = w.motion.sample_phase(&"jump_takeoff",minf(1.,flight_time/.235))
		var air: Array = w.motion.sample(&"jump_air",maxf(0.,flight_time-.19))
		var next: Array = w.motion.blend(takeoff,air,smoothstep(.14,.26,flight_time))
		return w.motion.blend(pose,next,smoothstep(0.,.083,flight_time))
	if landing<.46:
		landing += dt
		var touch: Array = w.motion.sample_phase(&"jump_land",minf(1.,landing/.46))
		var spread := smoothstep(0.,.07,landing)
		if spread<1.:
			touch = w.motion.blend(w.motion.sample(&"jump_air",maxf(0.,flight_time-.19)),touch,spread)
		return w.motion.blend(touch,pose,smoothstep(.19,.46,landing))
	return pose

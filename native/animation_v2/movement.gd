extends RefCounted
const Bank=preload("bank.gd")
var feet:=preload("stance.gd").new()
var previous:=Vector3.INF
var yaw:=0.
var last_speed:=0.
var fall:=0.
const STRIDES:={"walk":1.57,"quiet":1.18,"run":3.17,"sprint":4.23}
var cycles:=0.
var clock:=0.
var state:="breathe"
var gait:="walk"
var since:=0.
var turn:=0.
var held:=0.
var moving:=false
var was_ground:=false
var base:=[]
var result:=[]
var steps:=0
var serial:=0
var overlays:={}
var gaze:=Vector2.ZERO
var direction:=Vector2.UP
var wing:="folded"
var opening:=0.
var roll_edge:=false
var lean:=Vector2.ZERO

func reset():
	previous=Vector3.INF
	cycles=0.
	turn=0.
	held=0.
	clock=0.
	since=0.
	fall=0.
	last_speed=0.
	opening=0.
	steps=0
	wing="folded"
	gaze=Vector2.ZERO
	lean=Vector2.ZERO
	roll_edge=false
	direction=Vector2.UP
	gait="walk"
	moving=false
	was_ground=false
	state="breathe"
	overlays.clear()
	base.clear()
	result.clear()
	feet.reset()

func command(layer:String,token:int,value,ttl:float) -> bool:
	if token==0 or not is_finite(ttl) or ttl<=0.: return false
	if layer=="aim":
		if not value.is_finite(): return false
	elif not Bank.LIB.has_animation(value): return false
	if overlays.has(layer) and overlays[layer].owner!=token: return false
	overlays[layer]={"owner":token,"value":value,"elapsed":0.,"ttl":minf(ttl,5.)}
	return true

func cancel(token:int):
	for layer in overlays.keys():
		if overlays[layer].owner==token: overlays.erase(layer)

func choose(label:String,lock:=0.):
	if label!=state:
		since=0.
		serial+=1
		state=label
	held=lock

func advance(s:Dictionary,dt:float,bank:Bank,space:PhysicsDirectSpaceState3D) -> Array:
	steps=0
	if s.get("paused",false): return result
	var pos:Vector3=s.position
	if previous.distance_squared_to(pos)>16. or s.get("rewind",false):
		reset()
		previous=pos
		yaw=s.yaw
	var delta:Vector3=(pos-previous).slide(Vector3.UP)
	var velocity:=delta/maxf(.00001,dt)
	var speed:=velocity.length()
	var rotation:=angle_difference(yaw,s.yaw)
	var root:=Transform3D(Basis(Vector3.UP,s.yaw),pos)
	var local:=root.basis.inverse()*velocity
	var flying:bool=s.get("flying",false)
	var riding:bool=s.get("riding",false)
	var climbing:bool=s.get("climbing",false)
	var ground:bool=s.grounded and not (flying or riding or climbing)
	var low:bool=s.get("crouch",false)
	var go:=speed>(.095 if moving else .21)
	var roll:bool=s.get("roll",false)
	var launch:bool=s.get("jump",false) or (was_ground and s.velocity.y>2. and not ground)
	var dash:bool=s.get("dash",false)
	previous=pos
	yaw=s.yaw
	turn=turn*exp(-3.4*dt)+rotation
	since+=dt
	clock+=dt
	held=maxf(0.,held-dt)
	var v:Vector3=s.velocity
	var desired:="folded"
	if flying:
		if opening<.15: desired="takeoff"
		elif opening<.94: desired="deploy"
		elif dash: desired="burst"
		elif s.has("flight_phase"):
			desired={"flare":"landing","recover":"brake","boost":"burst"}.get(s.flight_phase,s.flight_phase)
		elif v.y< -6.: desired="dive"
		elif v.y>5.: desired="climb"
		elif absf(rotation/dt)>.72: desired="bank"
		elif speed<4. or last_speed-speed>20.*dt: desired="brake"
		else: desired="glide"
	elif opening>.01:
		desired="landing" if ground and opening>.52 else "fold"
	wing=desired
	opening=move_toward(opening,float(flying),dt*(1.85 if flying else 2.5))
	if riding: choose(s.get("transfer","steer"))
	elif climbing: choose("climb")
	elif flying: choose("dash" if dash else "float")
	elif launch: choose("spring",.135)
	elif not ground:
		if held<=0. or state!="spring": choose("float")
	elif not was_ground and fall< -1.9: choose("heavy" if fall< -7. else "land",.23 if fall< -7. else .13)
	elif roll and not roll_edge: choose("roll",Bank.LIB.get_animation("roll").length)
	elif dash: choose("dash",.14)
	elif held<=0.:
		if absf(turn)>1.08 and (not go or absf(rotation)>.85):
			var sign_turn:="_l" if turn>0. else "_r"
			choose(("pivot180" if absf(turn)>2.25 else "pivot90")+sign_turn,.26)
			turn=0.
		elif go and not moving and not low: choose("start",.12)
		elif moving and not go and not low: choose("brake",.16)
		elif go: choose("travel")
		elif low: choose("low")
		else: choose(["breathe","cold","scan"][floori(clock/6.)%3])
	roll_edge=roll
	if speed>.08: direction=Vector2(local.x,local.z).normalized()
	if low: gait="quiet"
	elif speed>(6.25 if gait=="sprint" else 6.85): gait="sprint"
	elif speed>(2.32 if gait=="run" else 2.72): gait="run"
	else: gait="walk"
	var stride:=maxf(STRIDES[gait],speed/2.15)
	if ground and go:
		cycles+=delta.length()/stride
	moving=go
	fall=minf(fall,v.y) if not ground else 0.
	was_ground=ground
	last_speed=speed
	var next:Array=bank.travel(gait,direction,cycles) if state=="travel" else Bank.sample(state,since)
	if state=="start":
		next=Bank.mix_pose(next,bank.travel(gait,direction,cycles),smoothstep(.02,.13,since))
	if flying:
		flight_pose(next,s)
	var look:=Vector2(clampf(turn*.65,-.46,.46),clampf(s.get("pitch",0.),-.63,.59))
	if flying: look.y=clampf(look.y,-.12,.22)
	for key in overlays.keys():
		var order:Dictionary=overlays[key]
		order.elapsed+=dt
		if order.elapsed>=order.ttl:
			overlays.erase(key)
			continue
		if key=="aim":
			var aim:Vector3=root.affine_inverse()*order.value-Vector3.UP*1.5
			look=Vector2(clampf(atan2(-aim.x,-aim.z),-.97,.97),clampf(atan2(aim.y,Vector2(aim.x,aim.z).length()),-.65,.6))
		else:
			var layer:=Bank.sample(order.value,order.elapsed)
			var influence:=smoothstep(0.,.105,minf(order.elapsed,order.ttl-order.elapsed))
			if key=="pose": next=Bank.mix_pose(next,layer,influence)
			else:
				for j in [1,2,9,10,11,12]: next[j]=next[j].slerp(layer[j],influence)
	gaze=gaze.lerp(look,1.-exp(-11.*dt))
	next[1]=Quaternion(Vector3.UP,gaze.x*.28)*Quaternion(Vector3.RIGHT,gaze.y*.24)*next[1]
	next[2]=Quaternion(Vector3.UP,gaze.x*.72)*Quaternion(Vector3.RIGHT,gaze.y*.76)*next[2]
	# Carry the shoulders through starts and stops. Root yaw and position
	# are always authoritative, even while the upper body is catching up.
	var upright:=ground and state not in ["roll","spring","heavy","land","dash"]
	var inclination:=Vector2.ZERO
	if upright:
		var breath:=(.012*sin(clock*1.49)+.004*sin(clock*2.97))*(1.-smoothstep(.2,1.3,speed))
		inclination.x=breath+clampf(local.z*.012,-.09,.06)
		inclination.y=clampf(.021*rotation/dt,-.085,.085)*smoothstep(.4,2.,speed)
	lean=lean.lerp(inclination,1.-exp(-8.*dt))
	if upright:
		next[1]=Quaternion(Vector3.BACK,lean.y)*Quaternion(Vector3.RIGHT,lean.x)*next[1]
	var before:=base
	base=Bank.mix_pose(before,next,1.-exp(-20.*dt))
	if upright and before and not overlays.has("pose"):
		# Limit changes in shoulder/elbow velocity in radians/second. Apply
		# only to locomotion, before interaction and cockpit constraints.
		var limit:=lerpf(6.4,11.6,smoothstep(1.8,6.5,speed))*dt
		var threshold:=cos(.5*limit)
		for j in range(9,13):
			if absf(before[j].dot(base[j]))<threshold:
				base[j]=before[j].slerp(base[j],limit/before[j].angle_to(base[j]))
	result=base.duplicate()
	var plant:=upright
	steps=feet.solve(result,root,space,plant,cycles,velocity,dt,rotation,stride)
	if feet.step_height>.105 and go and plant:
		var step:=Bank.sample("step",fposmod(cycles,.5))
		result[1]=result[1].slerp(step[1],.38)
	return result


# Clip-local rotations. Bank the pelvis instead of rotating the collider.
func flight_pose(pose:Array,s:Dictionary):
	var spread:=smoothstep(.03,.89,opening)
	var angle:float=s.get("bank_angle",0.)
	var pitch:float=s.get("flight_grade",0.)
	# Keep the body aligned with the airflow when the pilot releases dive or
	# begins an approach high above ground. Feet drop for an actual flare,
	# rather than switching to a standing pose on the first brake frame.
	var phase:String=s.get("flight_phase",wing)
	var air:Vector3=s.velocity-s.get("wind",Vector3.ZERO)
	var flare:=1.-smoothstep(2.,16.,float(s.get("agl",0.))) if phase in ["landing","approach","flare"] else 0.
	var drag:=float(phase in ["brake","recover"])*(.19+.47*(1.-smoothstep(4.,30.,air.length())))
	var tuck:=float(wing in ["dive","burst"])
	var lean:float=clampf(1.31-pitch*.62+.11*tuck-.92*flare-.48*drag,.17,1.63)
	var roll:=Quaternion(Vector3.BACK,angle*.89)
	pose[0]=pose[0].slerp(roll*Quaternion(Vector3.RIGHT,-lean),spread)
	pose[1]=pose[1].slerp(Quaternion(Vector3.RIGHT,-.09+.08*flare),spread)
	pose[2]=pose[2].slerp(Quaternion(Vector3.RIGHT,lean*.64)*Quaternion(Vector3.BACK,-angle*.39),spread)
	for i in 2:
		var sign_side:=1. if i else -1.
		var flex:=.045*sin(clock*2.1+float(i)*PI)+angle*.13*sign_side
		var leg:=3+i*3
		var arm:=9+i*2
		pose[leg]=pose[leg].slerp(Quaternion(Vector3.RIGHT,.13+flex+.17*flare),spread)
		pose[leg+1]=pose[leg+1].slerp(Quaternion(Vector3.RIGHT,-.37+.12*tuck-.19*flare+flex),spread)
		pose[leg+2]=pose[leg+2].slerp(Quaternion(Vector3.RIGHT,-.36+.31*flare),spread)
		var reach:=sign_side*(.96+.19*flare+.15*drag-.43*tuck)+angle*.16
		pose[arm]=pose[arm].slerp(Quaternion(Vector3.BACK,reach)*Quaternion(Vector3.RIGHT,.22+flex),spread)
		pose[arm+1]=pose[arm+1].slerp(Quaternion(Vector3.RIGHT,.42+.21*flare-.17*tuck),spread)

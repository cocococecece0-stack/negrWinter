extends RefCounted
## Two rays, two ordered analytic chains. All inputs in metres, ankle targets in world.
const Rig=preload("contract.gd")
const THIGH=Vector3(0,-.422,-.02)
const SHIN=Vector3(0,-.388,.006)
const SOLE=.108
var ray:=PhysicsRayQueryParameters3D.new()
var pins:=[Vector3.INF,Vector3.INF]
var normals:=[Vector3.UP,Vector3.UP]
var contacts:=[{},{}]
var last:=[-1,-1]
var weights:=[0.,0.]
var correction:=[[Quaternion.IDENTITY,Quaternion.IDENTITY,Quaternion.IDENTITY],[Quaternion.IDENTITY,Quaternion.IDENTITY,Quaternion.IDENTITY]]
var pelvis:=0.
var step_height:=0.
# Footprint in world space at lift-off. Interpolate to the next contact
# using distance in the existing animation cycle, not a second clock.
var lift:=[Vector3.INF,Vector3.INF]
var off:=[0.,0.]
var arc:=[0.,0.]
var pivot:=-1
var progress:=0.
# The foot in flight has no pin. Keep its last solved sole in world space
# so releasing the stick doesn't instantly put it underneath the pelvis.
const SETTLE:=.18
var moving:=false
var soles:=[Vector3.INF,Vector3.INF]
var landing:=[0.,0.]
var catch_leg:=-1
const CATCH_TIME:=.085
var heading:=[0.,0.]
var idle_age:=0.
var origin:=Vector3.INF
var edges:=preload("footprints.gd").new()

func _init():
	ray.collision_mask=1
	ray.hit_from_inside=false

func reset():
	pins.fill(Vector3.INF)
	last.fill(-1)
	landing.fill(0.)
	heading.fill(0.)
	soles.fill(Vector3.INF)
	moving=false
	catch_leg=-1
	lift.fill(Vector3.INF)
	arc.fill(0.)
	pivot=-1
	origin=Vector3.INF
	weights.fill(0.)
	pelvis=0.
	step_height=0.
	for i in 2:
		contacts[i]={}

static func rest(i:int)->Vector3:
	return Vector3(-.112 if i==0 else .112,0,-.014)

static func ankle(p:Array,k:int) -> Vector3:
	var thigh:Quaternion=p[0]*p[k]
	var hip:Vector3=p[13]+p[0]*(Rig.ANCHORS[k]-Rig.ANCHORS[0])
	return hip+thigh*THIGH+(thigh*p[k+1])*SHIN

static func bend(base:Vector3,end:Vector3,pole:Vector3,a:float,b:float) -> Vector3:
	var axis:=(end-base).normalized()
	var distance:=clampf(base.distance_to(end),absf(a-b)+.001,a+b-.0002)
	var along:=(a*a-b*b+distance*distance)/(2.*distance)
	return base+axis*along+pole.slide(axis).normalized()*sqrt(maxf(a*a-along*along,0.))

func solve(p:Array,root:Transform3D,space:PhysicsDirectSpaceState3D,ground:bool,cycles:float,
		velocity:Vector3,dt:float,turn:float,stride:float=1.57) -> int:
	var steps:=0
	var speed:=velocity.length()
	var still:=speed<.12
	var forward:=velocity.normalized()
	var offset:=.06
	var supports:=0
	# Support length is constrained by the leg reach. At walking cadence
	# alternate the loaded feet; reserve the flight interval for running.
	var stance:=clampf(.782/stride,.15,.53)
	var sprint:=smoothstep(2.5,7.,speed)
	var lead:=minf(.364,.48*stance*stride)-.067*sprint
	var resting:=ground and still
	var cut:=not ground or absf(turn)>.75
	if cut:
		heading.fill(0.)
		soles.fill(Vector3.INF)
		landing.fill(0.)
	elif moving and still:
		catch_leg=-1
		for i in 2:
			if not pins[i].is_finite() and soles[i].is_finite():
				lift[i]=soles[i]
				landing[i]=SETTLE
		# A sprint can end between contacts. Plant the lower shoe where it
		# was, then let the usual loaded pivot bring it under the hips.
		if landing[0]>0. and landing[1]>0.:
			catch_leg=0 if soles[0].y<=soles[1].y else 1
			landing[catch_leg]=CATCH_TIME
	elif not moving and not still:
		for i in 2:
			if not pins[i].is_finite() and soles[i].is_finite():
				lift[i]=soles[i]
				off[i]=fposmod(cycles+.5*i-speed*dt/stride,1.)
		landing.fill(0.)
	moving=ground and not still
	var settling:bool=landing[0]>0. or landing[1]>0.
	if not resting or cut or settling:
		pivot=-1
	elif pivot<0:
		# A slow turn used to leave both ankles glued to the old heading.
		# Move the worse placed shoe first and leave the other one supporting.
		var worst:=.048*.048
		for i in 2:
			if not pins[i].is_finite():continue
			var delta:Vector3=root*rest(i)-pins[i]
			var error:=delta.x*delta.x+delta.z*delta.z
			if error>worst:
				worst=error
				pivot=i
		if pivot>=0:
			lift[pivot]=pins[pivot]
			progress=0.
	# Reuse the last pair on a stationary support for at most 83 ms.
	# Re-query immediately on motion, rotation, a missing hit or reset.
	idle_age+=dt
	var reuse:=resting and not settling and pivot<0 and absf(turn)<.0001 and root.origin.is_equal_approx(origin) and idle_age<.083
	origin=root.origin
	if not reuse:idle_age=0.
	step_height=0.
	for i in 2:
		var k:=3+i*3
		var t:=cycles+.5*i
		var phase:=fposmod(t,1.)
		var hip:Vector3=root*(p[13]+p[0]*(Rig.ANCHORS[k]-Rig.ANCHORS[0]))
		var pin:Vector3=pins[i]
		arc[i]=0.
		if not ground:
			pins[i]=Vector3.INF
			contacts[i]={}
			lift[i]=Vector3.INF
			continue
		var home:=root*rest(i)
		var at:=home
		var support:=still or phase<stance
		if absf(turn)>.75:
			pin=Vector3.INF
			lift[i]=Vector3.INF
		var recovery:=0.
		if still:
			if landing[i]>0.:
				landing[i]=maxf(0.,landing[i]-dt)
				recovery=smoothstep(0.,CATCH_TIME if i==catch_leg else SETTLE,landing[i])
				at=lift[i] if i==catch_leg else home.lerp(lift[i],recovery)
				support=landing[i]<=0.
			elif i==pivot:
				progress=minf(1.,progress+dt/.145)
				at=lift[i].lerp(home,smoothstep(0.,1.,progress))
				arc[i]=.043*pow(sin(PI*progress),2.)
				support=progress>=1.
				pin=Vector3.INF
				if support:pivot=-1
			elif pin.is_finite(): at=pin
			if pivot!=i and support:lift[i]=Vector3.INF
		else:
			# The reverse clip swings in the opposite half cycle. Constrain
			# the endpoint, retaining the bank's torso, arm and knee timing.
			if pin.is_finite():
				var diff:=hip-pin
				if diff.x*diff.x+diff.z*diff.z>.443*.443 or diff.y>1.015:
					support=false
				if not support:
					lift[i]=pin
					off[i]=maxf(0.,phase-speed*dt/stride)
					last[i]=floori(t)
			elif last[i]==floori(t):support=false
			if support:
				at=pin if pin.is_finite() else home+forward*(lead-stride*phase)
			elif lift[i].is_finite():
				var u:=clampf((phase-off[i])/maxf(.01,1.-off[i]),0.,1.)
				var next:=home+forward*(lead+stride*(1.-phase))
				var delta:Vector3=lift[i].lerp(next,u*u*(3.-2.*u))-home
				at=home+delta.slide(Vector3.UP).limit_length(.423-.045*sprint)
				var high:=maxf(0.,ankle(p,k).y-SOLE)
				# A restart late in the cycle has only a fraction of swing time
				# left. Lifting to full stride height here folds the knee in one tick.
				var fraction:=smoothstep(.025,.27,(1.-off[i])*stride/speed)
				var lift_height:=clampf(.04+.013*speed,.05,.136)+minf(high,.12)*.38
				arc[i]=maxf(.0001,sin(PI*u)*lift_height*fraction)
			else:
				at=root*ankle(p,k)
		# Cancel body yaw through the loaded sole. Unwind on the unweighted
		# half of the stride, with a bounded twist at very high turn rates.
		if pin.is_finite() or not support:
			heading[i]=clampf(heading[i]-turn,-.96,.96)
		if not support:
			heading[i]=move_toward(heading[i],0.,dt*6.)
			pin=Vector3.INF
		pins[i]=pin
		var hit:Dictionary
		if reuse and pin.is_finite() and not contacts[i].is_empty():
			hit=contacts[i]
		else:
			ray.from=Vector3(at.x,root.origin.y+.48,at.z)
			ray.to=ray.from-Vector3.UP*1.03
			hit=edges.manual(at,root.origin.y) if edges.pacific else space.intersect_ray(ray)
			if hit: edges.raise_contact(hit,Vector3(at.x,root.origin.y,at.z))
		if hit.is_empty() or hit.normal.y<.59 or absf(hit.position.y-root.origin.y)>.42:
			pins[i]=Vector3.INF
			contacts[i]={}
			soles[i]=Vector3.INF
			landing[i]=0.
			continue
		if recovery>0.:
			var clearance:=0. if i==catch_leg else .025*sin(PI*recovery)
			arc[i]=maxf(.001,(lift[i].y-hit.position.y)*recovery+clearance)
		contacts[i]=hit
		normals[i]=hit.normal
		step_height=maxf(step_height,hit.position.y-root.origin.y)
		if not support: continue
		lift[i]=Vector3.INF
		if not pin.is_finite() and not still:
			last[i]=floori(t)
			steps|=1<<i
		pins[i]=hit.position
		var goal:Vector3=hit.position+hit.normal*SOLE
		var r2:=Vector2(hip.x-goal.x,hip.z-goal.z).length_squared()
		offset=minf(offset,goal.y+sqrt(maxf(.809*.809-r2,0.))-hip.y)
		supports+=1
	var desired:=clampf(offset,-.147,.082) if supports else 0.
	pelvis=minf(desired+.016,lerpf(pelvis,desired,1.-exp(-21.*dt)))
	p[13].y+=pelvis
	for i in 2:
		var k:=3+i*3
		var contact:Dictionary=contacts[i]
		var normal:Vector3=normals[i]
		var fixed:bool=pins[i].is_finite()
		var valid:=false
		if not contact.is_empty():
			var target:Vector3=contact.position+normal*SOLE
			target.y+=arc[i]
			if fixed or arc[i]>0. or (root*ankle(p,k)).y<target.y:
				var local:=root.basis.transposed()*(target-root.origin)
				var hip:Vector3=p[13]+p[0]*(Rig.ANCHORS[k]-Rig.ANCHORS[0])
				var knee:=bend(hip,local,Vector3.FORWARD,THIGH.length(),SHIN.length())
				var a:=Quaternion(THIGH.normalized(),(knee-hip).normalized())
				var b:=Quaternion(SHIN.normalized(),(local-knee).normalized())
				var up:=root.basis.transposed()*normal
				var sole:=Quaternion.IDENTITY
				if up.y<.99999:sole=Basis.looking_at(Vector3.FORWARD.slide(up).normalized(),up).get_rotation_quaternion()
				if heading[i]!=0.:sole=sole*Quaternion(Vector3.UP,heading[i])
				if not fixed and arc[i]>.001:
					# Toe trails the heel at lift; flatten smoothly before contact.
					var pitch:=clampf(arc[i]*2.2,0.,.31)
					sole=sole*Quaternion(Vector3.RIGHT,-pitch)
				correction[i][0]=p[0].inverse()*a
				correction[i][1]=a.inverse()*b
				correction[i][2]=b.inverse()*sole
				valid=true
		if valid and (fixed or arc[i]>0.): weights[i]=1.
		weights[i]=move_toward(weights[i],float(valid),dt*(23. if valid else 11.))
		if weights[i]>=1.:
			for j in 3:p[k+j]=correction[i][j]
		elif weights[i]>0.:
			for j in 3:p[k+j]=p[k+j].slerp(correction[i][j],weights[i])
		if ground and not fixed and valid:
			soles[i]=root*ankle(p,k)-normal*SOLE
		elif fixed:soles[i]=pins[i]
	return steps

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
var correction:=[[],[]]
var pelvis:=0.
var step_height:=0.
var edges:=preload("footprints.gd").new()

func _init():
	ray.collision_mask=1
	ray.hit_from_inside=false

func reset():
	pins.fill(Vector3.INF)
	last.fill(-1)
	weights.fill(0.)
	pelvis=0.
	step_height=0.
	for i in 2:
		contacts[i]={}
		correction[i]=[]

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
		velocity:Vector3,dt:float,turn:float) -> int:
	var steps:=0
	var speed:=velocity.length()
	var still:=speed<.12
	var forward:=velocity.normalized()
	var offset:=.06
	var supports:=0
	step_height=0.
	for i in 2:
		var k:=3+i*3
		var t:=cycles+.5*i
		var phase:=fposmod(t,1.)
		var support:=ground and (still or phase<clampf(.37-.024*speed,.15,.34))
		var hip:Vector3=root*(p[13]+p[0]*(Rig.ANCHORS[k]-Rig.ANCHORS[0]))
		var pin:Vector3=pins[i]
		if pin.is_finite() and (Vector2(hip.x-pin.x,hip.z-pin.z).length()>.366 or absf(turn)>.75):
			support=false
		if not support: pin=Vector3.INF
		contacts[i]={}
		pins[i]=pin
		if not ground: continue
		var at:Vector3=root*ankle(p,k)
		if pin.is_finite():
			at=pin
		elif support and (still or floori(t)!=last[i]):
			at=root*Vector3(-.112 if i==0 else .112,0,-.014)
			if not still: at+=forward*clampf(.205-.39*phase,.04,.205)
		elif support:
			continue
		ray.from=Vector3(at.x,root.origin.y+.48,at.z)
		ray.to=ray.from-Vector3.UP*1.03
		var hit:=edges.manual(at,root.origin.y) if edges.pacific else space.intersect_ray(ray)
		if hit: edges.raise_contact(hit,Vector3(at.x,root.origin.y,at.z))
		if hit.is_empty() or hit.normal.y<.59 or absf(hit.position.y-root.origin.y)>.42:
			pins[i]=Vector3.INF
			continue
		contacts[i]=hit
		normals[i]=hit.normal
		step_height=maxf(step_height,hit.position.y-root.origin.y)
		if not support: continue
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
			if fixed or (root*ankle(p,k)).y<target.y:
				var local:=root.affine_inverse()*target
				var hip:Vector3=p[13]+p[0]*(Rig.ANCHORS[k]-Rig.ANCHORS[0])
				var knee:=bend(hip,local,Vector3.FORWARD,THIGH.length(),SHIN.length())
				var a:=Quaternion(THIGH.normalized(),(knee-hip).normalized())
				var b:=Quaternion(SHIN.normalized(),(local-knee).normalized())
				var up:=root.basis.inverse()*normal
				var sole:=Basis.looking_at(Vector3.FORWARD.slide(up).normalized(),up)
				correction[i]=[p[0].inverse()*a,a.inverse()*b,b.inverse()*sole.get_rotation_quaternion()]
				valid=true
		if fixed and valid: weights[i]=1.
		weights[i]=move_toward(weights[i],float(valid),dt*(23. if valid else 11.))
		if weights[i]>0. and not correction[i].is_empty():
			for j in 3: p[k+j]=p[k+j].slerp(correction[i][j],weights[i])
	return steps

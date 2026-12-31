extends RefCounted
## All transforms below live in chassis space. Leave access, hinges and dynamics to Coupe.
const Legs=preload("stance.gd")
const Bank=preload("bank.gd")
var model:=""
var style:=""
var velocity:=0.
var offset:=Vector2.ZERO
var grips:=[Vector3.ZERO,Vector3.ZERO]
var error:=0.
var stage:="outside"
var last_angle:=INF

func reset():
	model=""
	stage="outside"
	last_angle=INF
	velocity=0.
	offset=Vector2.ZERO
	error=0.

func apply(car,p:Array,comfort:float,dt:float):
	if not car.occupied and not car.swinging:
		if model!="": reset()
		return
	var spec:Dictionary=car.spec
	if model!=spec.key:
		reset()
		model=spec.key
		style="raised" if model in ["porter","courier"] else "forward" if model=="vector" else "low" if spec.seat.y<.275 else "touring"
		velocity=car.velocity
	var suspension=car.handling.suspension
	var accel:=clampf((car.velocity-velocity)/dt,-13.,12.)
	velocity=car.velocity
	offset=offset.lerp(Vector2(.0019*accel,clampf(suspension.velocity*.011+suspension.heave*.12,-.024,.024)),1.-exp(-9.*dt))
	if comfort==0.: offset=Vector2.ZERO
	var high:=style=="raised"
	var compact:=style=="forward"
	var pitch:=clampf((spec.eye.z-spec.column.z-.465)*1.75-.084,-.15,.032)
	if compact: pitch=.018
	if car.swinging:
		stage="enter" if car.occupied else "exit"
		var local_time:=clampf(car.elapsed if car.occupied else .93-car.elapsed,0.,.394)
		var progress:=smoothstep(0.,.394,local_time)
		var key:="enter" if car.occupied else "exit"
		var clip:=Bank.LIB.get_animation(key)
		var sample:=Bank.sample(key,clip.length*(progress if car.occupied else 1.-progress))
		for i in 13: p[i]=p[i].slerp(sample[i],.86)
		var side:=int(car.swinging)
		var fold:=clampf((1.37-spec.width)*.6+.21,.13,.44)
		p[0]=Quaternion(Vector3.UP,-side*progress*.47)*p[0]
		p[1]=Quaternion(Vector3.RIGHT,-fold*progress)*Quaternion(Vector3.BACK,-side*.16*progress)*p[1]
		var knee:=3 if side<0 else 6
		p[knee]=Quaternion(Vector3.RIGHT,(.3+spec.seat.y*.92)*sin(progress*PI))*p[knee]
		p[13].y=lerpf(.918,.81 if high else .68,progress)
	else:
		stage="seated"
	var coach=car.coach
	var rig:Skeleton3D=coach.driver
	if not rig or not rig.visible:
		last_angle=INF
		return
	var angle:float=car.column.rotation.z
	if absf(last_angle-angle)<.0005: return
	last_angle=angle
	var seat:Vector3=spec.seat+Vector3(0,.302,-.025)
	rig.set_bone_pose_position(0,seat)
	rig.set_bone_pose_rotation(1,Quaternion(Vector3.RIGHT,pitch))
	coach.helmet.position=seat+Vector3(0,.08,0)+Basis(Vector3.RIGHT,pitch)*Vector3(0,.503,.012)
	var spine:=rig.get_bone_global_pose(1)
	error=0.
	for i in 2:
		var label:="L" if i==0 else "R"
		var thigh:=rig.find_bone("Thigh"+label)
		var thigh_angle:=1.49 if high else 1.72 if compact else clampf(1.98-.62*spec.seat.y,1.58,1.87)
		rig.set_bone_pose_rotation(thigh,Quaternion(Vector3.RIGHT,thigh_angle))
		rig.set_bone_pose_rotation(rig.find_bone("Shin"+label),Quaternion(Vector3.RIGHT,(.33 if high else .6)-thigh_angle))
		var arm:=rig.find_bone("UpperArm"+label)
		var fore:=rig.find_bone("Forearm"+label)
		var shoulder:=spine*rig.get_bone_rest(arm).origin
		var side:=-1. if i==0 else 1.
		var radius:float=coach.parts.Steer.get_aabb().size.x*.46
		# Alternate the sliding hand at lock. Both contacts stay on their own half.
		var grip:=clampf(angle,-.57,.57)
		var swap:=smoothstep(.47 if side*angle>0. else .79,1.21 if side*angle>0. else 1.54,absf(angle))
		grip=lerpf(grip,-signf(angle)*.23,swap)
		# Vector's fixed cowl crosses the steering axis. Use the exposed
		# lower arc on both sides and slide each hand before the vent lip.
		var grip_height:=.028
		if compact:
			grip=-side*1.01+grip*.38
			grip_height=0.
		var palm_depth:=.072 if compact else .017
		var target:Vector3=spec.column+Basis(Vector3.BACK,grip)*Vector3(side*radius,grip_height,palm_depth+.016*sin(PI*swap))
		var rest:=rig.get_bone_rest(fore).origin
		var elbow:=Legs.bend(shoulder,target,Vector3(.32*side,-1.,.21),rest.length(),.29)
		var upper:=Basis(Quaternion(rest.normalized(),(elbow-shoulder).normalized()))
		var palm:=Basis(Quaternion(Vector3.DOWN,(target-elbow).normalized()))
		rig.set_bone_pose_rotation(arm,(spine.basis.inverse()*upper).get_rotation_quaternion())
		rig.set_bone_pose_rotation(fore,(upper.inverse()*palm).get_rotation_quaternion())
		coach.gloves[i].transform=Transform3D(palm,elbow)
		grips[i]=coach.gloves[i].transform*(Vector3.DOWN*.29)
		error=maxf(error,target.distance_to(grips[i]))

# PR119 hides the pedestrian transform half way through the hinge arc.
# Keep the same skin and solve against the real steering rim at that edge.
func seated(car,p:Array):
	var spec:Dictionary=car.spec
	var high:=style=="raised"
	var compact:=style=="forward"
	var tilt:=.018 if compact else clampf((spec.eye.z-spec.column.z-.465)*1.75-.084,-.15,.032)
	p[13]=spec.seat+Vector3(0,.302,-.025)
	p[0]=Quaternion.IDENTITY
	p[1]=Quaternion(Vector3.RIGHT,tilt)
	p[2]=p[1].inverse()
	var angle:float=car.column.rotation.z
	var radius:float=car.coach.parts.Steer.get_aabb().size.x*.46
	error=0.
	for i in 2:
		var leg:=3+i*3
		var flex:=1.49 if high else 1.72 if compact else clampf(1.98-.62*spec.seat.y,1.58,1.87)
		p[leg]=Quaternion(Vector3.RIGHT,flex)
		p[leg+1]=Quaternion(Vector3.RIGHT,(.33 if high else .6)-flex)
		p[leg+2]=Quaternion.IDENTITY
		var side:=-1. if i==0 else 1.
		var shoulder:Vector3=p[13]+Vector3.UP*.08+p[1]*Vector3(side*.247,.374,0)
		var swap:=smoothstep(.47 if side*angle>0. else .79,1.21 if side*angle>0. else 1.54,absf(angle))
		var grip:=lerpf(clampf(angle,-.57,.57),-signf(angle)*.23,swap)
		if compact:grip=-side*1.01+grip*.38
		var target:Vector3=spec.column+Basis(Vector3.BACK,grip)*Vector3(side*radius,0. if compact else .028,(.072 if compact else .017)+.016*sin(PI*swap))
		var rest:=Vector3(side*.035,-.292,.02)
		var elbow:=Legs.bend(shoulder,target,Vector3(.32*side,-1.,.21),rest.length(),.29)
		var upper:=Quaternion(rest.normalized(),(elbow-shoulder).normalized())
		var palm:=Quaternion(Vector3.DOWN,(target-elbow).normalized())
		p[9+i*2]=p[1].inverse()*upper
		p[10+i*2]=upper.inverse()*palm
		grips[i]=shoulder+upper*rest+palm*(Vector3.DOWN*.29)
		error=maxf(error,target.distance_to(grips[i]))

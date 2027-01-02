extends "res://native/transport/service.gd"
## Salt Bridge route for the existing street service. Reach drives this
## pool once per physics tick, in the same chart as the player vehicle.
const Geo=preload("geo.gd")
const Boulevard=preload("res://native/transport/boulevard.gd")
const NEAR:=Rect2(-2380,5680,900,1750)
const SIGHT:=265.
const BEND:=PI*ALIGN
const CRUISE:=[14.8,15.6,13.7,16.1,15.2,14.3]
const PAINT:=["8a4331","b2aba2","43556b","bd852f","57655c","6a3042"]
var points:=PackedVector3Array()
var metres:=PackedFloat32Array()
var tangents:=PackedVector3Array()
# Each vehicle keeps one exact pose. Only the off-screen geometric projection
# may sleep. Ring distance, velocity, queue order and wheel phase never do.
var poses:Array[Transform3D]=[]
var age:=PackedFloat32Array()
var steering:=PackedFloat32Array()
const FAR_INTERVAL:=.18
const GUARD_SQ:=(SIGHT+18.)*(SIGHT+18.)
var span:=0.
var circuit:=0.
var active:=false
var braking_for_player:=0

func _ready():
	set_physics_process(false)
	# Keep the turnarounds on the last full-width approach panels.
	points=Geo.tracks[0].slice(3,-3)
	metres.append(0.)
	for j in range(1,points.size()):
		span+=points[j].distance_to(points[j-1])
		metres.append(span)
	for j in points.size():
		tangents.append((points[mini(j+1,points.size()-1)]-points[maxi(0,j-1)]).normalized())
	circuit=2.*(span+BEND)
	models.assign(["tourer","hybrid","city","taxi","tourer","hybrid"])
	build()
	station=[86.,564.,872.,span+BEND+59.,span+BEND+374.,span+BEND+809.]
	for i in vans.size():
		poses.append(sample(station[i]))
		age.append(0.)
		steering.append(INF)
		speed[i]=CRUISE[i]
		vans[i].visible=false
		var mat:=vans[i].material_override as ShaderMaterial
		mat.set_shader_parameter("snow",.04)
		mat.set_shader_parameter("paint",Color(PAINT[i]))

func retire():
	_hide()
	queue_free()

func sample(at:float)->Transform3D:
	var reverse:=at>=span+BEND
	var leg:=at-(span+BEND if reverse else 0.)
	var d:=clampf(span-leg if reverse else leg,0.,span)
	var i:=clampi(metres.bsearch(d),1,points.size()-1)
	var t:=(d-metres[i-1])/(metres[i]-metres[i-1])
	var a:=points[i-1]
	var b:=points[i]
	var centre:=a.lerp(b,t)
	var f:=tangents[i-1].lerp(tangents[i],t).normalized()*(-1. if reverse else 1.)
	var side:=f.cross(Vector3.UP).normalized()
	if leg<=span:
		return Transform3D(Basis.looking_at(f,Vector3.UP),centre+side*ALIGN+Vector3.UP*.018)
	var angle:=(leg-span)/ALIGN
	var travel:=f*cos(angle)-side*sin(angle)
	var pos:=centre+(side*cos(angle)+f*sin(angle))*ALIGN
	return Transform3D(Basis.looking_at(travel,Vector3.UP),pos+Vector3.UP*.018)

func gap_to(frame:Transform3D,body:Vector3,radius:float,half_length:float)->float:
	var offset:=body-frame.origin
	var along:=-offset.dot(frame.basis.z)
	if along<0. or along>62. or absf(offset.dot(frame.basis.y))>2.6: return INF
	if absf(offset.dot(frame.basis.x))>1.34+radius: return INF
	return maxf(0.,along-half_length-4.5)

# A car already alongside keeps its lane. The player waits on the shoulder
# until the rear bumper clears. Query two successive canonical positions,
# not the chart-local camera (which changes at the Aurelia seam).
func blocks_merge(before:Vector3,after:Vector3)->bool:
	for i in vans.size():
		if not vans[i].visible: continue
		var frame:=poses[i]
		var delta:=after-frame.origin
		if delta.length_squared()>81. or absf(delta.dot(frame.basis.y))>2.6: continue
		var side:=absf(delta.dot(frame.basis.x))
		if side>=3.94 or absf((before-frame.origin).dot(frame.basis.x))<3.94: continue
		if absf(delta.dot(frame.basis.z))<6.2: return true
	return false

# Same deck test as gap_to. A flight over the lane or a player on a bridge
# must not pin a whole queue. A rear incursion may only separate.
func _pedestrian(before:Transform3D,after:Transform3D,eye:Vector3)->bool:
	var rel:=eye-after.origin
	if rel.length_squared()>49. or absf(rel.dot(after.basis.y))>2.6: return false
	if not Boulevard.touches(after,eye,Vector3.RIGHT,Vector3.BACK,.49,.49): return false
	if rel.dot(after.basis.z)>0. and rel.length_squared()>eye.distance_squared_to(before.origin):
		return not Boulevard.touches(before,eye,Vector3.RIGHT,Vector3.BACK,.49,.49)
	return true

func advance(dt:float,eye:Vector3,gt,wet:bool):
	var parked:bool=gt!=null and gt.visible
	var walking:bool=not parked or not gt.riding
	var axis:=Basis(Vector3.UP,gt.car.heading) if parked else Basis.IDENTITY
	var size:Vector3=gt.car.spec.extent if parked else Vector3.ZERO
	braking_for_player=0
	for i in vans.size():
		var at:float=station[i]
		var pose:=poses[i]
		# Max cruise covers <3 m per interval. Recheck the viewer and
		# the parked body every tick, including cuts and chart changes.
		var distant:=active and pose.origin.distance_squared_to(eye)>GUARD_SQ and (
			not parked or pose.origin.distance_squared_to(gt.position)>84.*84.)
		if age[i]>0. and not distant:
			pose=sample(at)
			age[i]=0.
		# A restored character or car owns its space before agents are drawn.
		if not active and (pose.origin.distance_squared_to(eye)<144. or (parked and pose.origin.distance_squared_to(gt.position)<144.)):
			at=fposmod(at+38.,circuit)
			pose=sample(at)
		var remaining:=span-fposmod(at,span+BEND)
		var next_index:=(i+1)%vans.size()
		var queue:=maxf(0.,fposmod(station[next_index]-at,circuit)-7.2)
		# Preserve continuous station and braking even while sleeping. Avoid the
		# square roots and trigger queries for distant cars at settled cruise.
		var cruise:float=CRUISE[i]*(.78 if wet else 1.)
		if distant and not vans[i].visible and speed[i]==cruise and remaining>52. and queue>52.:
			_far_step(i,fposmod(at+cruise*dt,circuit),cruise*dt,dt)
			continue
		var target:=minf(cruise,sqrt(5.76+7.*maxf(0.,remaining)))
		var gap:=INF
		if parked and not distant:
			var c:=absf(axis.x.dot(pose.basis.x))
			var s:=absf(axis.z.dot(pose.basis.x))
			var width:=c*size.x+s*size.z
			# Only the open side consumes a passing lane.
			if gt.car.swinging and axis.x.dot(pose.origin-gt.position)*gt.car.swinging>0.:
				width+=1.12
			var length:=c*size.z+s*size.x
			var relative:Vector3=gt.position-pose.origin
			var lead:float=-relative.dot(pose.basis.z)
			# Reserve a merge as the driver accelerates out of the lay-by.
			# A parked car must not stop its lane. A passing car already
			# within one vehicle length clears before blocks_merge releases.
			if gt.riding and gt.car.velocity>.12 and lead>=6.2 and axis.z.dot(pose.basis.z)>.72:
				width=maxf(width,3.52)
			gap=gap_to(pose,gt.position,width,length)
		if walking and not distant:gap=minf(gap,gap_to(pose,eye,.55,.55))
		if gap<speed[i]*1.2+speed[i]*speed[i]*.12+1.:braking_for_player+=1
		gap=minf(gap,queue)
		var decel:=4.1 if wet else 5.6
		target=minf(target,minf(sqrt(2.*decel*gap),gap*.89))
		var brake:bool=speed[i]>target+.12 or target<.25
		speed[i]=move_toward(speed[i],target,(decel if brake else 2.3)*dt)
		var step:=minf(speed[i]*dt,gap)
		var candidate:=fposmod(at+step,circuit)
		if distant:
			_far_step(i,candidate,step,dt)
			if vans[i].visible:
				vans[i].visible=false
				hulls[i].collision_layer=0
				voices[i].silence()
			continue
		var move:=sample(candidate) if step>0. else pose
		var blocked:=false
		if parked and absf((move.origin-gt.position).dot(move.basis.y))<=2.6 and Boulevard.touches(move,gt.position,axis.x,axis.z,size.x+.08,size.z+.08):
			# The safety envelopes can already intersect after the player
			# turns. Never lock both vehicles by rejecting separation.
			blocked=move.origin.distance_squared_to(gt.position)<=pose.origin.distance_squared_to(gt.position) or not Boulevard.touches(pose,gt.position,axis.x,axis.z,size.x+.08,size.z+.08)
		if blocked or (walking and _pedestrian(pose,move,eye)):
			move=pose
			candidate=at
			step=0.
			speed[i]=0.
			brake=true
		station[i]=candidate
		poses[i]=move
		var close:=move.origin.distance_squared_to(eye)<SIGHT*SIGHT
		if close:
			vans[i].basis=move.basis
			var angle:=.49*smoothstep(-BEND,-BEND+1.,remaining)*(1.-smoothstep(0.,1.,remaining))
			if steering[i]!=angle:
				steering[i]=angle
				var mat:=vans[i].material_override as ShaderMaterial
				mat.set_shader_parameter("wheel_angle",angle)
		_present(i,move.origin,eye,step,brake,dt,wet,SIGHT)
	active=true

func _far_step(i:int,at:float,step:float,dt:float):
	station[i]=at
	spin[i]=fposmod(spin[i]+step/bodies[i].radius,TAU)
	age[i]+=dt
	if age[i]>=FAR_INTERVAL:
		poses[i]=sample(at)
		age[i]=0.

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
	circuit=2.*(span+BEND)
	models.assign(["tourer","hybrid","city","taxi","tourer","hybrid"])
	build()
	station=[86.,564.,872.,span+BEND+59.,span+BEND+374.,span+BEND+809.]
	for i in vans.size():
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
	var r0:=(b-points[maxi(0,i-2)]).normalized()
	var r1:=(points[mini(i+1,points.size()-1)]-a).normalized()
	var f:=r0.lerp(r1,t).normalized()*(-1. if reverse else 1.)
	var side:=f.cross(Vector3.UP).normalized()
	var angle:=maxf(0.,leg-span)/ALIGN
	var travel:=f*cos(angle)-side*sin(angle)
	var pos:=centre+(side*cos(angle)+f*sin(angle))*ALIGN
	return Transform3D(Basis.looking_at(travel,Vector3.UP),pos+Vector3.UP*.018)

func gap_to(frame:Transform3D,body:Vector3,radius:float,half_length:float)->float:
	var offset:=body-frame.origin
	var along:=-offset.dot(frame.basis.z)
	if along<0. or along>62. or absf(offset.dot(frame.basis.y))>2.6: return INF
	if absf(offset.dot(frame.basis.x))>1.34+radius: return INF
	return maxf(0.,along-half_length-4.5)

func advance(dt:float,eye:Vector3,gt,wet:bool):
	var parked:bool=gt!=null and gt.visible
	var walking:bool=not parked or not gt.riding
	var axis:=Basis(Vector3.UP,gt.car.heading) if parked else Basis.IDENTITY
	var size:Vector3=gt.car.spec.extent if parked else Vector3.ZERO
	braking_for_player=0
	for i in vans.size():
		var at:float=station[i]
		var pose:=sample(at)
		# A restored character or car owns its space before agents are drawn.
		if not active and (pose.origin.distance_squared_to(eye)<144. or (parked and pose.origin.distance_squared_to(gt.position)<144.)):
			at=fposmod(at+38.,circuit)
			pose=sample(at)
		var remaining:=span-fposmod(at,span+BEND)
		var target:=minf(CRUISE[i]*(.78 if wet else 1.),sqrt(5.76+7.*maxf(0.,remaining)))
		var gap:=INF
		if parked:
			var c:=absf(axis.x.dot(pose.basis.x))
			var s:=absf(axis.z.dot(pose.basis.x))
			var width:=c*size.x+s*size.z+(1.12 if gt.car.passage_side else 0.)
			gap=gap_to(pose,gt.position,width,c*size.z+s*size.x)
		if walking:gap=minf(gap,gap_to(pose,eye,.55,.55))
		if gap<speed[i]*1.2+speed[i]*speed[i]*.12+1.:braking_for_player+=1
		var next_index:=(i+1)%vans.size()
		gap=minf(gap,maxf(0.,fposmod(station[next_index]-at,circuit)-7.2))
		var decel:=4.1 if wet else 5.6
		target=minf(target,minf(sqrt(2.*decel*gap),gap*.89))
		var brake:bool=speed[i]>target+.12 or target<.25
		speed[i]=move_toward(speed[i],target,(decel if brake else 2.3)*dt)
		var step:=minf(speed[i]*dt,gap)
		var candidate:=fposmod(at+step,circuit)
		var move:=sample(candidate)
		if (parked and Boulevard.touches(move,gt.position,axis.x,axis.z,size.x+.08,size.z+.08)) or (walking and Boulevard.touches(move,eye,Vector3.RIGHT,Vector3.BACK,.49,.49)):
			move=pose
			candidate=at
			step=0.
			speed[i]=0.
			brake=true
		station[i]=candidate
		var close:=move.origin.distance_squared_to(eye)<SIGHT*SIGHT
		if close:
			vans[i].basis=move.basis
			var mat:=vans[i].material_override as ShaderMaterial
			mat.set_shader_parameter("wheel_angle",.49*smoothstep(-BEND,-BEND+1.,remaining)*(1.-smoothstep(0.,1.,remaining)))
		_present(i,move.origin,eye,step,brake,dt,wet,SIGHT)
	active=true

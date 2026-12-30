extends "res://native/transport/service.gd"
## The initial GT scene has a single open boulevard. Turn inside the kerbs,
## south of the clock tower, and before the asphalt terminates at +170 m.
const NORTH := -30.
const SOUTH := 138.
const RUN := SOUTH-NORTH
const R := 3.42
const BEND := PI*R
const LOOP := 2.*(RUN+BEND)
var along := [84.,205.]
var frames: Array[Transform3D] = []
var blink_clock := 0.

func _ready():
	set_physics_process(false)
	models.assign(["shuttle","hybrid"])
	build()
	for i in vans.size():
		var frame := sample(along[i])
		frames.append(frame)
		vans[i].transform = frame
		var m := vans[i].material_override as ShaderMaterial
		m.set_shader_parameter("snow",0.)
		m.set_shader_parameter("paint",Color("55806f") if i else Color("983c32"))
		vans[i].visible = false

static func sample(distance: float) -> Transform3D:
	var leg := fposmod(distance,RUN+BEND)
	var return_leg := distance>=RUN+BEND
	var angle := clampf((leg-RUN)/R,0.,PI)
	var base := Vector3(R*cos(angle),.004,SOUTH-minf(leg,RUN)-R*sin(angle))
	if return_leg:
		base.x = -base.x
		base.z = NORTH+SOUTH-base.z
		angle += PI
	return Transform3D(Basis(Vector3.UP,angle),base)

# Four separating axes, neither vehicle is reduced to a point. The GT
# tests the proposed pose, the delivery driver tests its own next pose.
static func touches(van: Transform3D, p: Vector3, x: Vector3, z: Vector3, w: float, length: float) -> bool:
	var v := p-van.origin
	if v.length_squared()>49.: return false
	var ax := van.basis.x
	var az := van.basis.z
	var c := absf(x.dot(ax))
	var s := absf(z.dot(ax))
	return (absf(v.dot(ax))<1.19+w*c+length*s and absf(v.dot(az))<2.49+length*c+w*s
		and absf(v.dot(x))<w+1.19*c+2.49*s and absf(v.dot(z))<length+2.49*c+1.19*s)

func occupied_at(p: Vector3, x: Vector3, z: Vector3, w := 1.11, length := 2.27) -> bool:
	for frame in frames:
		if touches(frame,p,x,z,w,length): return true
	return false

func advance(dt: float, gt, pedestrian: Vector3, wet: bool):
	if gt.coach.extended(): gt.coach.advance_bay(dt,pedestrian)
	var eye: Vector3 = gt.position if gt.occupied else pedestrian
	if absf(eye.x)>120. or eye.z< -139. or eye.z>248. or eye.y>90.:
		_hide()
		return
	visible = true
	blink_clock = fposmod(blink_clock+dt,.75)
	var axis := Basis(Vector3.UP,gt.heading)
	for i in 2:
		var frame := frames[i]
		var ahead: float = fposmod(along[1-i]-along[i],LOOP)
		var gap := maxf(0.,ahead-6.7)
		var offset: Vector3 = gt.position-frame.origin
		var reach := -offset.dot(frame.basis.z)
		var width: float = 1.55+(gt.spec.extent.x+.045)*absf(axis.x.dot(frame.basis.x))+(gt.spec.extent.z+.05)*absf(axis.z.dot(frame.basis.x))
		if reach>0. and absf(offset.dot(frame.basis.x))<width:
			gap = minf(gap,maxf(0.,reach-3.4-gt.spec.extent.z))
		if not gt.occupied and pedestrian.y<2.8:
			offset = pedestrian-frame.origin
			if absf(offset.dot(frame.basis.x))<2.03 and offset.dot(frame.basis.z)<0.:
				gap = minf(gap,maxf(0.,-offset.dot(frame.basis.z)-3.52))
		var remaining := RUN-fposmod(along[i],RUN+BEND)
		var decel := 4.2 if wet else 5.6
		var desired := minf(7. if wet else 8.6,2.54+maxf(0.,remaining)*.46)
		var target := minf(desired,sqrt(2.*decel*gap))
		var brake: bool = target<speed[i] or target==0.
		speed[i] = move_toward(speed[i],target,dt*(decel if brake else 2.24))
		var step := minf(speed[i]*dt,gap)
		var next := fposmod(along[i]+step,LOOP)
		var test := sample(next)
		var reserved: bool = gt.passage_side!=0 and touches(test,gt.position+axis.x*gt.passage_side*1.94,axis.x,axis.z,.99,1.35)
		if gt.coach.extended() and touches(test,gt.position+axis.z*3.295,axis.x,axis.z,1.03,.59):
			reserved = true
		if reserved or touches(test,gt.position,axis.x,axis.z,gt.spec.extent.x+.045,gt.spec.extent.z+.03) or (not gt.occupied and pedestrian.y<2.8 and touches(test,pedestrian,Vector3.RIGHT,Vector3.BACK,.48,.48)):
			speed[i] = 0.
			step = 0.
			brake = true
		else:
			if next<along[i] or (along[i]<RUN+BEND and next>=RUN+BEND): _relief(i,eye)
			along[i] = next
			frames[i] = test
		vans[i].basis = frames[i].basis
		_present(i,frames[i].origin,eye,step,brake,dt,wet)
		if vans[i].visible:
			var mat := vans[i].material_override as ShaderMaterial
			mat.set_shader_parameter("turn",float(remaining<9. and blink_clock<.37))
			mat.set_shader_parameter("wheel_angle",.49*(1.-smoothstep(-.68,.9,remaining))*smoothstep(-BEND,-BEND+1.,remaining))

# Reassign only outside the rendered radius on the remote turnaround.
# Preserve the two moving obstacles, voice pool, lane times and transforms.
const DUTY := [
	["shuttle","compact","tourer","hatch"],
	["hybrid","taxi","quattro","electric"]
]
const LACQUER := ["983c32","408279","d19738","435a77","827063"]
var shifts := [0,0]

func _relief(i: int, eye: Vector3):
	if vans[i].visible or frames[i].origin.distance_squared_to(eye)<(LIMIT+8.)*(LIMIT+8.): return
	shifts[i] = (shifts[i]+1)%DUTY[i].size()
	models[i] = DUTY[i][shifts[i]]
	var shell := Street.new(models[i],Visual.mobile(),Color(LACQUER[shifts[i]+i]),4.87)
	shell.finish.set_shader_parameter("snow",0.)
	bodies[i] = shell
	shell.mount(vans[i],false)
	vans[i].material_override = shell.finish
	var hit := hulls[i].get_child(0) as CollisionShape3D
	hit.shape.size = shell.dimensions
	hit.position.y = shell.dimensions.y*.5
	vans[i].get_child(0).scale = Vector3(shell.dimensions.x/2.22,1.,shell.dimensions.z/4.88)
	flags[i] = -1

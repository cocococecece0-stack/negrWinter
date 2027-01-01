extends RefCounted
## One set of casts per resident car. Input/output use the physics world's
## coordinates, never the Reach chart's untranslated parking record.
var shape:=BoxShape3D.new()
var door:=BoxShape3D.new()
var cast:=PhysicsShapeQueryParameters3D.new()
var handle:=PhysicsShapeQueryParameters3D.new()
var floor_y:=PackedFloat32Array([0.,0.,0.,0.])
var up:=0.
var bank:=0.
var grade:=0.
var lift:=0.
var last_rejection:=""

func configure(body:StaticBody3D):
	for p in [cast,handle]:
		p.collision_mask=1
		p.exclude=[body.get_rid()]
		p.margin=.014
	cast.shape=shape
	handle.shape=door

func reject(why:String)->bool:
	last_rejection=why
	return false

func test(body,p:Vector3,yaw:float,spec:Dictionary,from:Vector3,sweep:bool)->bool:
	last_rejection=""
	var axes:=Basis(Vector3.UP,yaw)
	var extent:Vector3=spec.extent
	var wheelbase:float=spec.rear-spec.front
	var track:float=spec.track
	for i in 4:
		var wheel:=p+axes*Vector3(track*(-1. if i<2 else 1.),0.,spec.rear if i%2 else spec.front)
		var y:float=body.contact(wheel)
		if not is_finite(y) or y+body.G.SHIFT[body.reach.frame].y<body.G.SEA+.04: return reject("ground")
		floor_y[i]=y
	var rise:float=(floor_y[0]+floor_y[2]-floor_y[1]-floor_y[3])*.5
	var crossfall:float=(floor_y[2]+floor_y[3]-floor_y[0]-floor_y[1])*.5
	grade=atan2(rise,wheelbase)
	bank=atan2(crossfall,2.*track)
	up=(floor_y[0]+floor_y[2])*.5+rise*spec.front/wheelbase
	if absf(grade)>.36 or absf(bank)>.31 or absf(floor_y[0]+floor_y[3]-floor_y[2]-floor_y[1])>.56: return reject("grade")
	if sweep and absf(up-from.y)>.27: return reject("step")
	p.y=up
	var tilt:=axes*Basis(Vector3.RIGHT,grade)*Basis(Vector3.BACK,bank)
	lift=(extent.y+.205)*.5
	var dimensions:=Vector3(2.*extent.x,extent.y-.205,2.*extent.z)
	if shape.size!=dimensions: shape.size=dimensions
	var space:PhysicsDirectSpaceState3D=body.get_world_3d().direct_space_state
	cast.transform=Transform3D(tilt,p+tilt.y*lift)
	cast.motion=Vector3.ZERO
	if not space.intersect_shape(cast,1).is_empty(): return reject("hull")
	if sweep and from.distance_squared_to(p)>.01:
		cast.transform.origin+=from-p
		cast.motion=p-from
		var travel:=space.cast_motion(cast)
		cast.motion=Vector3.ZERO
		if travel.size()!=2 or travel[0]<.9999: return reject("sweep")
	return true

func door_clear(body,side:int)->bool:
	if side not in [-1,1]: return false
	body.car.walkers.scan(body.global_position,0.)
	var spec:Dictionary=body.car.spec
	var hinge:Vector3=spec.hinge*Vector3(side,1,1)
	var base:=Transform3D(Basis(Vector3.UP,body.car.heading),body.global_position)
	var space:PhysicsDirectSpaceState3D=body.get_world_3d().direct_space_state
	# Eight overlapping samples of the *swept* leaf, not only its end point.
	door.size=Vector3(.156+spec.width*.14,.86,spec.width+.025)
	for n in 8:
		var turn:=Basis(Vector3.UP,side*.98*n/7.)
		handle.transform=base*Transform3D(turn,hinge+turn*Vector3(-.044*side,.13,spec.width*.5))
		if not space.intersect_shape(handle,1).is_empty(): return reject("door")
		for z in [-.4,0.,.4]:
			if body.car.walkers.blocks(handle.transform*Vector3(0.,0.,spec.width*z),.19):return reject("walker")
	return true

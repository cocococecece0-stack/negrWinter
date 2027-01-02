extends RefCounted
## Pacific GT game tuning. Local metres, seconds, radians. Grip is supplied
## by the scene, not inferred from the colour of the rendered road.
enum Road { ASPHALT, RAIN, SNOW, ICE }
const GRIP := [1., .74, .56, .34]
const HEIGHT := .445
const RADIUS := .438
var road_query:=Callable()
var vicinity:=preload("vehicle_registry/vicinity.gd").new()
var motor_on:=false
var rpm:=0.
var gear:=0
var idle_time:=0.
var yielding:=false
var traction:=-1.
var _shift_lock:=0.
var pedal := 0.
var slip := 0.
var yaw_rate := 0.
var pitch := 0.
var roll := 0.
var pitch_speed := 0.
var roll_speed := 0.
var braking := false
var rear_lock := 0.
var suspension := preload("suspension.gd").new()

# Expedition vehicles can read the same contact classifier as the
# pedestrian. The opening boulevard has no Climate node and its own rain.
static func surface_at(climate, at: Vector3, wet: bool, fallback: Road) -> Road:
	if is_instance_valid(climate):
		match climate.contact.surface(at,climate):
			&"ice": return Road.ICE
			&"snow": return Road.SNOW
			&"wet": return Road.RAIN
			_: return Road.ASPHALT
	return Road.RAIN if wet and fallback==Road.ASPHALT else fallback

func reset():
	motor_on=false
	rpm=0.
	gear=0
	idle_time=0.
	_shift_lock=0.
	yielding=false
	traction=-1.
	pedal = 0.
	slip = 0.
	yaw_rate = 0.
	pitch = 0.
	roll = 0.
	pitch_speed = 0.
	roll_speed = 0.
	braking = false
	rear_lock = 0.

# Four axes of the oriented body and the city's axis-aligned obstacles.
# One broad phase per step, independent of the number of wheels.
static func blocked(car, p: Vector3, right: Vector3, rear: Vector3, extent:=Vector3.ZERO) -> bool:
	if extent==Vector3.ZERO: extent=car.spec.extent
	var rx := absf(right.x)
	var rz := absf(right.z)
	var half_x := rx*extent.x+rz*extent.z
	var half_z := rz*extent.x+rx*extent.z
	if car.convoy and car.convoy.occupied_at(p,right,rear,extent.x+.035,extent.z+.02): return true
	for entry in car.handling.vicinity.query(car.city,p,maxf(half_x,half_z)):
		var b: AABB = entry[0]
		if b.position.x > p.x+half_x or b.end.x < p.x-half_x: continue
		if b.position.z > p.z+half_z or b.end.z < p.z-half_z: continue
		if b.position.y >= p.y+extent.y or b.end.y <= p.y+.21 or not entry[1].visible: continue
		var delta := p-b.get_center()
		if absf(right.dot(delta)) > extent.x+.5*(rx*b.size.x+rz*b.size.z): continue
		if absf(rear.dot(delta)) <= extent.z+.5*(rz*b.size.x+rx*b.size.z): return true
	return false

# Time of entry into the Minkowski difference of two oriented footprints.
# Continuous translation on all four axes. For a turn, enclose the arc in
# the mid-angle rectangle plus the maximum displacement of a corner. Split
# only intervals with possible contact, down to <0.5 mm of angular error.
static func _hit(delta: Vector3, travel: Vector3, yaw: float, turn: float, size: Vector3,
		obstacle: Basis, w: float, length: float) -> float:
	var frame := Basis(Vector3.UP,yaw+turn*.5)
	var margin := absf(turn)*.5*Vector2(size.x,size.z).length()
	var enter := 0.
	var leave := 1.
	for axis: Vector3 in [frame.x,frame.z,obstacle.x,obstacle.z]:
		var r := absf(axis.dot(frame.x))*size.x+absf(axis.dot(frame.z))*size.z+margin
		r += absf(axis.dot(obstacle.x))*w+absf(axis.dot(obstacle.z))*length
		var s := axis.dot(delta)
		var v := axis.dot(travel)
		if absf(v)<.0000001:
			if absf(s)>r: return 1.
			continue
		var a := (-r-s)/v
		var b := (r-s)/v
		enter = maxf(enter,minf(a,b))
		leave = minf(leave,maxf(a,b))
		if enter>leave: return 1.
	if margin<.0005: return enter
	var half := travel*.5
	var first := _hit(delta,half,yaw,turn*.5,size,obstacle,w,length)
	if first<1.: return .5*first
	return .5+.5*_hit(delta+half,half,yaw+turn*.5,turn*.5,size,obstacle,w,length)

static func sweep_body(car, travel: Vector3, turn: float) -> float:
	var size: Vector3 = car.spec.extent
	var p: Vector3 = car.position
	var mid := p+travel*.5
	var radius := Vector2(size.x,size.z).length()
	var reach := radius+.5*travel.length()
	var fraction := 1.
	for entry in car.handling.vicinity.query(car.city,mid,reach):
		var b: AABB = entry[0]
		if b.position.x>mid.x+reach or b.end.x<mid.x-reach: continue
		if b.position.z>mid.z+reach or b.end.z<mid.z-reach: continue
		if b.position.y>=p.y+size.y or b.end.y<=p.y+.21 or not entry[1].visible: continue
		fraction = minf(fraction,_hit(p-b.get_center(),travel,car.heading,turn,size,Basis.IDENTITY,b.size.x*.5,b.size.z*.5))
	if car.convoy:
		for van: Transform3D in car.convoy.frames:
			if mid.distance_squared_to(van.origin)>pow(reach+2.8,2): continue
			fraction = minf(fraction,_hit(p-van.origin,travel,car.heading,turn,
				size+Vector3(.035,0,.02),van.basis,1.19,2.49))
	if fraction>=1.: return 1.
	# Leave room for float precision and steering away on the next step.
	return maxf(0.,fraction-.002/maxf(.001,travel.length()+radius*absf(turn)))

# Stop/start uses existing pedals. This state is intentionally transient:
# the registry restores a braked chassis, never held input or stored torque.
func _engine(car,dt:float,speed:float,request:float,brake:bool):
	if speed<.05 and brake and absf(request)<.04: idle_time+=dt
	else: idle_time=0.
	motor_on=car.occupied and not car.swinging and idle_time<3.5
	_shift_lock=maxf(0.,_shift_lock-dt)
	var target:=0.
	if not motor_on:
		gear=0
	elif car.spec.key=="vector":
		gear=-1 if car.velocity<-.05 else 1
		target=speed*9.*60./(TAU*car.spec.radius)
	else:
		if car.velocity<-.05 or (speed<.05 and request<0.): gear=-1
		elif speed<.5 or gear<=0: gear=1
		var shaft:float=speed*60./(TAU*car.spec.radius)
		const REDUCTION:=[0.,13.6,8.7,5.9,4.15,3.23]
		if gear>0 and _shift_lock<=0.:
			var before:=gear
			if shaft*REDUCTION[gear]>4100. and gear<5:gear+=1
			elif shaft*REDUCTION[gear]<1700. and gear>1:gear-=1
			if before!=gear:_shift_lock=.31
		target=maxf(820.+380.*absf(pedal),shaft*REDUCTION[absi(gear)])
	rpm=lerpf(rpm,minf(6800.,target),1.-exp(-dt*11.))

func integrate(car, dt: float, stick: Vector3, brake: bool, boost: bool, road: Road):
	var grip: float = GRIP[road]*car.spec.get("grip",1.)
	# Winter tyres keep their advantage off dry tarmac only.
	if car.spec.key=="country" and road in [Road.SNOW,Road.ICE]:
		grip *= 1.18
	var request := clampf(-stick.z,-1.,1.)
	var turn := clampf(-stick.x,-1.,1.)
	var old: float = car.velocity
	var speed := absf(old)
	# Rear lock builds and releases progressively. A stationary car stays
	# stopped until release, with no reversal through zero.
	rear_lock = move_toward(rear_lock,float(car.handbrake),dt*(6. if car.handbrake else 3.5))
	braking = brake or car.handbrake or request*old < -.075
	_engine(car,dt,speed,request,braking)
	var demand := 0. if braking or yielding or (car.occupied and not motor_on) else request*(.36+.64*absf(request))
	pedal = lerpf(pedal,demand,1.-exp(-dt*(22. if braking else 12.)))
	var top := (27. if boost else 20.) if pedal>=0. else 7.
	var mass: float = car.spec.mass/1580.
	var front: float = car.spec.drive
	top *= .57+.43*car.spec.power
	var target := 0. if braking else pedal*top
	# Smooth the tyre response on a wet/dry boundary, but start on the
	# actual contact and keep the same substeps for the two input rates.
	traction=grip if traction<0. or speed<.1 else lerpf(traction,grip,1.-exp(-dt*13.))
	grip=traction
	var acceleration := 10.4-4.3*clampf(speed/top,0.,1.)
	acceleration *= car.spec.power/pow(mass,.32)
	acceleration *= 1.-absf(front-.5)*(1.-grip)*.39
	if not braking and _shift_lock>.20: acceleration*=.79
	if braking:
		acceleration = 12.8*car.spec.get("brake",1.)/pow(mass,.23)
		if car.handbrake and not brake: acceleration *= .53
	elif absf(request)<.02: acceleration = car.spec.get("coast",3.8)
	car.velocity = move_toward(old,target,dt*grip*acceleration)
	var v: float = (car.velocity+old)*.5
	# Small corrections on packed snow: pick up the rack sooner and centre
	# without an extra swing. Leave tyre limits, braking and free slides alone.
	var winter:=0.
	if road==Road.SNOW and not braking:
		winter=(1.-smoothstep(9.,16.,speed))*(1.-rear_lock)*(1.-smoothstep(.32,.82,absf(turn)))
	car.steering = move_toward(car.steering,turn*(.58+.42*absf(turn)),dt*(4.1+1.2*winter))
	var ratio: float = 2.702*car.spec.get("lock",1.)/(car.spec.rear-car.spec.front)
	var lock := 1.-.39*smoothstep(5.,26.,speed)
	var yaw_target: float = clampf(v*.163*ratio,-1.24,1.24)*car.steering*sqrt(grip)*lock
	yaw_target *= 1.-front*.13*absf(pedal)*(1.-grip)
	yaw_target *= 1.+.31*rear_lock*smoothstep(2.,8.,speed)
	var response:=5.+8.*grip+winter*(5.2 if absf(turn)<.04 else 2.6)
	yaw_rate = lerpf(yaw_rate,yaw_target,1.-exp(-dt*response/sqrt(mass)))
	var slide := maxf(0.,1.-grip)*.34+.28*rear_lock+(.15 if braking else .018)
	# Countersteering and releasing the rear lock progressively restore
	# lateral grip. Never snap the heading or zero the car's forward speed.
	var catch:=smoothstep(.04,.22,absf(slip))*maxf(0.,signf(slip)*turn)*(1.-rear_lock)
	var angle := -yaw_rate*slide*(1.+(.28-front)*.41)*smoothstep(2.,12.,speed)
	slip = lerpf(slip,clampf(angle,-.245-.118*rear_lock,.245+.118*rear_lock),1.-exp(-dt*(4.+7.*grip+6.*catch)))
	yaw_rate*=exp(-dt*catch*2.4)
	var yaw: float = car.heading+yaw_rate*dt if speed>.05 else car.heading
	var rear := Vector3(sin(yaw),0,cos(yaw))
	var right := Vector3(rear.z,0,-rear.x)
	var next: Vector3 = car.position-(rear*cos(slip)+right*sin(slip))*v*dt
	var walker_limit:=1.
	if not car.walkers.nearby.is_empty():
		walker_limit=car.walkers.passage(car.global_position,next-car.position,car.heading,yaw-car.heading,car.spec.extent)
	yielding=yielding or walker_limit<1.
	if road_query.is_valid():
		if not yielding and road_query.call(next-car.position,yaw):
			car.heading=yaw
			car.wheel_roll=fposmod(car.wheel_roll+v*dt/car.spec.radius,TAU)
		else:
			car.velocity=0.
			slip=0.
			yaw_rate=0.
	else:
		var travel: Vector3 = next-car.position
		var turn_delta: float = yaw-car.heading
		var fraction := 1.
		if absf(next.x)>1075. or absf(next.z)>1075.: fraction = 0.
		elif travel.length_squared()>0. or turn_delta!=0.: fraction = sweep_body(car,travel,turn_delta)
		fraction=minf(fraction,walker_limit)
		car.position += travel*fraction
		car.heading += turn_delta*fraction
		car.wheel_roll = fposmod(car.wheel_roll+v*dt*fraction/car.spec.radius,TAU)
		if fraction<1.:
			car.velocity = 0.
			slip = 0.
			yaw_rate = 0.
	suspension.update(car,dt)
	# Damped weight transfer. Keep all four contact patches on the road.
	var load := clampf((car.velocity-old)/dt,-13.,11.)
	pitch_speed += ((load*.00155-pitch)*210.-pitch_speed*24.)*dt
	roll_speed += ((clampf(-yaw_rate*v*.0016,-.032,.032)-roll)*180.-roll_speed*21.)*dt
	pitch = clampf(pitch+dt*pitch_speed,-.022,.022)
	roll = clampf(roll+dt*roll_speed,-.032,.032)

func pose(car):
	var tilt := Basis(Vector3.RIGHT,pitch+suspension.slope)*Basis(Vector3.BACK,roll+suspension.bank)
	car.basis = Basis(Vector3.UP,car.heading)*tilt
	if suspension.patch: suspension.patch.basis = tilt.transposed()
	for i in car.wheels.size():
		var wheel: Node3D = car.wheels[i]
		var toe := 0.
		if wheel.position.z<0.:
			toe = car.spec.get("lock",1.)*(1.-.39*smoothstep(5.,26.,absf(car.velocity)))*car.steering*(.458-.093*car.steering*signf(wheel.position.x))
		var compression := (tilt*Vector3(wheel.position.x,HEIGHT,wheel.position.z)).y-HEIGHT
		var offset := suspension.floor_y[i]-suspension.heave
		var travel: float = car.spec.get("travel",.068)
		# Solve for hub height in the tilted body basis. Under compression
		# the wheel must not pass through a raised shoulder.
		var lift := (offset-compression)/maxf(.9,tilt.y.y)
		wheel.position.y = HEIGHT+maxf(-travel,lift)
		wheel.basis = tilt.transposed()*Basis(Vector3.UP,toe)
		wheel.get_child(0).rotation.x = -car.wheel_roll

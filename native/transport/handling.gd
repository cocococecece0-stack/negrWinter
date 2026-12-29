extends RefCounted
## Pacific GT game tuning. Local metres, seconds, radians. Grip is supplied
## by the scene, not inferred from the colour of the rendered road.
enum Road { ASPHALT, RAIN, SNOW, ICE }
const GRIP := [1., .74, .56, .34]
const HEIGHT := .445
const RADIUS := .438
var pedal := 0.
var slip := 0.
var yaw_rate := 0.
var pitch := 0.
var roll := 0.
var pitch_speed := 0.
var roll_speed := 0.
var braking := false
var suspension := preload("suspension.gd").new()

func reset():
	pedal = 0.
	slip = 0.
	yaw_rate = 0.
	pitch = 0.
	roll = 0.
	pitch_speed = 0.
	roll_speed = 0.
	braking = false

# Four axes of the oriented body and the city's axis-aligned obstacles.
# One broad phase per step, independent of the number of wheels.
static func blocked(car, p: Vector3, right: Vector3, rear: Vector3, extent:=Vector3.ZERO) -> bool:
	if extent==Vector3.ZERO: extent=car.spec.extent
	var rx := absf(right.x)
	var rz := absf(right.z)
	var half_x := rx*extent.x+rz*extent.z
	var half_z := rz*extent.x+rx*extent.z
	if car.convoy and car.convoy.occupied_at(p,right,rear,extent.x+.035,extent.z+.02): return true
	for entry in car.city.solids:
		var b: AABB = entry[0]
		if b.position.x > p.x+half_x or b.end.x < p.x-half_x: continue
		if b.position.z > p.z+half_z or b.end.z < p.z-half_z: continue
		if b.position.y >= extent.y or b.end.y <= .21 or not entry[1].visible: continue
		var delta := p-b.get_center()
		if absf(right.dot(delta)) > extent.x+.5*(rx*b.size.x+rz*b.size.z): continue
		if absf(rear.dot(delta)) <= extent.z+.5*(rz*b.size.x+rx*b.size.z): return true
	return false

func integrate(car, dt: float, stick: Vector3, brake: bool, boost: bool, road: Road):
	var grip: float = GRIP[road]
	var request := clampf(-stick.z,-1.,1.)
	var turn := clampf(-stick.x,-1.,1.)
	var old: float = car.velocity
	var speed := absf(old)
	braking = brake or request*old < -.075
	var demand := 0. if braking else request*(.36+.64*absf(request))
	pedal = lerpf(pedal,demand,1.-exp(-dt*(22. if braking else 12.)))
	var top := (27. if boost else 20.) if pedal>=0. else 7.
	var mass: float = car.spec.mass/1580.
	var front: float = car.spec.drive
	top *= .57+.43*car.spec.power
	var target := 0. if braking else pedal*top
	var acceleration := 10.4-4.3*clampf(speed/top,0.,1.)
	acceleration *= car.spec.power/pow(mass,.32)
	acceleration *= 1.-absf(front-.5)*(1.-grip)*.39
	if braking: acceleration = 12.8/pow(mass,.23)
	elif absf(request)<.02: acceleration = 3.8
	car.velocity = move_toward(old,target,dt*grip*acceleration)
	var v: float = (car.velocity+old)*.5
	car.steering = move_toward(car.steering,turn*(.58+.42*absf(turn)),dt*4.1)
	var ratio: float = 2.702/(car.spec.rear-car.spec.front)
	var lock := 1.-.39*smoothstep(5.,26.,speed)
	var yaw_target: float = clampf(v*.163*ratio,-1.24,1.24)*car.steering*sqrt(grip)*lock
	yaw_target *= 1.-front*.13*absf(pedal)*(1.-grip)
	yaw_rate = lerpf(yaw_rate,yaw_target,1.-exp(-dt*(5.+8.*grip)/sqrt(mass)))
	var slide := (1.-grip)*.34+(.15 if braking else .018)
	var angle := -yaw_rate*slide*(1.+(.28-front)*.41)*smoothstep(2.,12.,speed)
	slip = lerpf(slip,clampf(angle,-.245,.245),1.-exp(-dt*(4.+7.*grip)))
	var yaw: float = car.heading+yaw_rate*dt if speed>.05 else car.heading
	var rear := Vector3(sin(yaw),0,cos(yaw))
	var right := Vector3(rear.z,0,-rear.x)
	var next: Vector3 = car.position-(rear*cos(slip)+right*sin(slip))*v*dt
	if absf(next.x)>1075. or absf(next.z)>1075. or blocked(car,next,right,rear):
		# Approach the true contact point even if the first blocked step
		# was long. Never rotate a stopped corner through the obstacle.
		if absf(next.x)<=1075. and absf(next.z)<=1075. and not blocked(car,car.position,right,rear):
			var safe: Vector3 = car.position
			for j in 9:
				var mid := safe.lerp(next,.5)
				if blocked(car,mid,right,rear): next = mid
				else: safe = mid
			car.position = safe
			car.heading = yaw
		car.velocity = 0.
		slip = 0.
		yaw_rate = 0.
	else:
		car.heading = yaw
		car.position = next
		car.wheel_roll = fposmod(car.wheel_roll+v*dt/car.spec.radius,TAU)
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
			toe = (1.-.39*smoothstep(5.,26.,absf(car.velocity)))*car.steering*(.458-.093*car.steering*signf(wheel.position.x))
		var compression := (tilt*Vector3(wheel.position.x,HEIGHT,wheel.position.z)).y-HEIGHT
		var offset := suspension.floor_y[i]-suspension.heave
		wheel.position.y = HEIGHT+clampf(offset-compression,-.068,.068)
		wheel.basis = tilt.transposed()*Basis(Vector3.UP,toe)
		wheel.get_child(0).rotation.x = -car.wheel_roll

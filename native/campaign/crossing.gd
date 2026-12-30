extends "res://native/aurelia_walker.gd"
## A member of the shift, owned by this pier. Follow the existing ramp
## timeline in its other lane. Only footsteps contribute to the walk cycle.
const Passage = preload("res://native/transport/passage.gd")
var distance := 0.
var ashore := 0.
var side := 0.
var landed := false

func embark(port):
	name = "TicketPassenger"
	port.add_child(self)
	setup(Color("b88e50"),11,"Dock")
	process_physics_priority = 40
	# Kinematic deck, no world-ground IK through the water. NPC walk clips remain active.
	airborne = true
	side = port.from_side
	place(port,0.)

func _physics_process(dt: float):
	var port = get_parent()
	if port.city.scene.transit.opened: return
	if not landed and not port.aboard: landed = true
	place(port,dt)
	if landed and ashore>=1.: set_physics_process(false)

func place(port, dt: float):
	var t: float = port.DURATION if landed else port.elapsed
	var x := -.66 if port.entry.x>=0 else .66
	var pier := Vector3(x,.9,side*12.)
	var path := Passage.ferry_rider(t,pier,side,port.boat.position)
	# The character origin is at the sole, the rider anchor at the capsule centre.
	path.x = x
	path.y -= .95
	if landed:
		ashore = minf(1.,ashore+dt/2.45)
		path.z -= side*2.85*smoothstep(0.,1.,ashore)
		path.x += signf(x)*1.4*smoothstep(.4,1.,ashore)
	var on_deck := minf(t,port.DURATION-t)>.86
	var step := 0. if dt<=0. or on_deck else position.distance_to(path)
	distance += step
	position = path
	rotation.y = (0. if side>0. else PI)+PI*smoothstep(.72,1.,ashore)
	pose(distance,minf(3.,step/maxf(dt,.001)))

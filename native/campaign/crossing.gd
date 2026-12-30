extends "res://native/aurelia_walker.gd"
## A member of the shift, owned by this pier. Follow the existing ramp
## timeline in its other lane. Only footsteps contribute to the walk cycle.
const Passage = preload("res://native/transport/passage.gd")
var distance := 0.
var ashore := 0.
var side := 0.
var landed := false
var escorting := false
var along := 0.

func join(aboard: bool):
	escorting=aboard
	if escorting: set_physics_process(true)

# The port owns the last stretch of the handrail. Stop at the end of
# that stretch, or wait for the player if they double back to the ramp.
func _quay(port, dt: float):
	var player: Vector3=port.to_local(port.city.scene.player.global_position)
	var ahead:=clampf(player.x-2.,0.,18.)
	var end:=Vector3(ahead,-.09,-14.85*side)
	var old:=position
	if player.z*side< -10. and player.distance_to(position)>1.7:
		position=position.move_toward(end,dt*2.3)
	var stride_m:=old.distance_to(position)
	along+=stride_m
	distance+=stride_m
	rotation.y=lerp_angle(rotation.y,-PI*.5 if position.x>=old.x else PI*.5,1.-exp(-8.*dt))
	pose(distance,stride_m/maxf(dt,.001))
	if position.x>=17.99:
		busy=true
		set_physics_process(false)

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
	if landed and ashore>=1. and escorting:
		_quay(port,dt)
		return
	if not landed and not port.aboard: landed = true
	place(port,dt)
	if landed and ashore>=1. and not escorting: set_physics_process(false)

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

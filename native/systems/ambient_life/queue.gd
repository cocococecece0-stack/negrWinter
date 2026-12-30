extends RefCounted
## A slot owns one approach and one destination. Parallel approaches end
## at different places in the queue. No path assignment during camera pans.
const Walker=preload("res://native/aurelia_walker.gd")
const LANES={
	"north":["Winter",[-8.6,38.2,-8.6,30.3,-10.04,30.3]],
	"mill":["Winter",[2010.5,119.,2010.5,112.6,2011.6,112.6]],
	"pier":["Office",[6954.4,280.,6954.4,267.,6952.,267.],[6955.5,278.,6955.5,267.6,6953.,267.6]],
	"cafe":["Office",[8355.,14.1,8364.8,14.1,8364.8,19.3],[8357.,15.4,8363.5,15.4,8363.5,19.3],[8386.,14.7,8377.,14.7,8377.,19.2]],
	"canal":["Dock",[12033.,16.,12024.,16.,12024.,13.36],[12013.,15.9,12022.,15.9,12022.,13.36]],
	"stalls":["Dock",[11963.,-17.2,11971.,-17.2,11971.,-21.6],[11986.,-17.,11978.,-17.,11978.,-21.6],[12036.,-17.1,12045.,-17.1,12045.,-13.35]],
	"market":["Guild",[15993.,70.,15993.,74.6,15993.,76.],[15994.3,67.,15994.3,73.,15994.3,75.9],[16009.,70.,16007.,70.,16007.,76.5]],
	"archive":["Guild",[16151.,8.,16151.,-16.,16151.,-21.]]
}
const COLORS=["594334","3c5560","6a3731","745f45"]
var actor: Walker
var path: PackedVector3Array
var path_index:=1
var direction:=1
var walk:=0.
var wait:=0.
var pace:=0.
var phase:=0.
var clock:=0.
var last_speed:=0.
var key: String
var blocked_time:=0.

func setup(owner: Node3D,id: String,i: int,seconds:float):
	key=id
	var seed_id:=posmod(id.hash()+13*i,101)
	var lane:Array=LANES[id][i+1]
	var floor_y:=31.9 if id=="archive" else -.09
	for j in [0,2,4]: path.append(Vector3(lane[j],floor_y,lane[j+1]))
	actor=Walker.new()
	actor.name="Visitor%d"%i
	actor.setup(Color(COLORS[seed_id%4]),seed_id%12,LANES[id][0])
	owner.add_child(actor)
	pace=.84+.07*(seed_id%6)
	phase=fposmod(seconds+seed_id*7.3,96.)
	actor.position=path[0].lerp(path[1],fmod(phase*.03,.97))
	actor.rotation.y=actor.position.direction_to(path[1]).signed_angle_to(Vector3.FORWARD,Vector3.DOWN)
	wait=fmod(phase,2.4)

func tick(dt:float,eye:Vector3,wet:bool,dark:bool,others:Array):
	clock+=dt
	var dist:=actor.global_position.distance_squared_to(eye)
	if clock<(.4 if dist>2601. else .05): return
	dt=clock
	clock=0.
	phase=fmod(phase+dt,96.)
	var stay:=wet or phase>(58. if dark else 75.)
	var to:=path[path_index]-actor.position
	if to.length()<.015:
		if path_index==2:
			actor.engaged=true
			if stay:
				actor.pose(walk,0.)
				return
			direction=-1
			wait=6.+float(actor.person_id%6)
		elif path_index==0:
			direction=1
			wait=2. if wet else 5.
		path_index+=direction
		to=path[path_index]-actor.position
	wait=maxf(0.,wait-dt)
	if wait>0.:
		actor.pose(walk,0.)
		return
	actor.engaged=false
	var heading:=atan2(-to.x,-to.z)
	actor.rotation.y=rotate_toward(actor.rotation.y,heading,dt*3.1)
	var step:=minf(to.length(),dt*pace*(1.14 if wet else 1.))
	var next:=actor.global_position+to.normalized()*step
	var blocked:=next.distance_squared_to(eye)<1.71 or absf(angle_difference(heading,actor.rotation.y))>.37
	for other in others:
		if other!=self and next.distance_squared_to(other.actor.global_position)<.69:
			blocked=true
	if dist<1600. and not blocked:
		var q:=PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*.84,next+to.normalized()*.43+Vector3.UP*.84)
		blocked=not actor.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if blocked:
		blocked_time+=dt
		if blocked_time>3.:
			path_index-=direction
			direction=-direction
			blocked_time=0.
		actor.pose(walk,0.)
		return
	blocked_time=0.
	actor.position+=to.normalized()*step
	walk+=step
	actor.pose(walk,step/dt)

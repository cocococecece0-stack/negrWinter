extends Node3D
## One optional work site on the east side of each terminal.
const Walker = preload("res://native/aurelia_walker.gd")
const STEEL := Color("204053")
const GOLD := Color("efb654")
const JADE := Color("359585")
const RUST := Color("bf503d")
const KEY := "xinhai_yards"
const DESK := Vector3(24,0,0)
var bit: int
var title: String
var board := Label3D.new()
var machine := Node3D.new()
var workers: Array[Node3D] = []
var goals := [1,2]
var pauses := [0.,1.]
var strides := [0.,0.]
var powered := false
var running := false
var clock := 0.
var reverse_time:=0.
var van
var crane: MeshInstance3D
var terminal

func _solid(city, at: Vector3, size: Vector3):
	var body := StaticBody3D.new()
	add_child(body)
	city._solid(body,at,size)

func setup(city, flag: int):
	bit = flag
	title = "Полив" if bit==1 else "Тельфер"
	var parts := []
	var cargo := []
	var accent := JADE if bit==1 else RUST
	var console := DESK + Vector3(0,.54,-1.35)
	parts.append([console,Vector3(2,1.26,.76),STEEL,3])
	parts.append([console+Vector3.UP*.62,Vector3(2.15,.14,.88),GOLD,3])
	_solid(city,console,Vector3(2,1.26,.76))
	add_child(board)
	board.position = console+Vector3.UP*1.45
	board.font_size = 42
	board.pixel_size = .005
	board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	board.visibility_range_end = 45.
	# Clear aisles on both sides of the work bay and down the centre.
	for side in [-1,1]:
		var bed := Vector3(32,.36,side*6.)
		parts.append([bed,Vector3(14,.9,4),STEEL,3])
		_solid(city,bed,Vector3(14,.9,4))
		for edge in [-1,1]:
			var foot := bed+Vector3(6.65*edge,2.9,0)
			parts.append([foot,Vector3(.4,5.2,.4),accent,3])
		parts.append([bed+Vector3.UP*5.45,Vector3(14,.3,.38),GOLD,3])
		for row in 6:
			var at := bed+Vector3(row*2.-5.,.5,0)
			if bit==1:
				parts.append([at,Vector3(1.8,.3,3.6),GOLD,3])
			else:
				parts.append([at+Vector3.UP*.7,Vector3(1.9,1.55,3.5),GOLD if row%2 else RUST,3])
		cargo.append([Vector3(0,5.8,side*6.),Vector3(1.,.7,.85),accent,3])
		if bit==1:
			cargo.append([Vector3(0,4.,side*6.),Vector3(.24,.2,3.6),STEEL,3])
			cargo.append([Vector3(0,4.87,side*6.),Vector3(.15,1.7,.15),STEEL,3])
			for jet in 8:
				cargo.append([Vector3(0,2.8,side*6.+jet*.44-1.54),Vector3(.035,2.2,.035),Color("74dedb"),3])
		var worker := Walker.new()
		add_child(worker)
		worker.setup(accent if side<0 else GOLD,0 if side<0 else 1,"Dock")
		worker.position = _point(0 if side<0 else 1,side)
		worker.busy = true
		workers.append(worker)
	cargo.append([Vector3(0,6.2,0),Vector3(.6,.46,13.),accent,3])
	add_child(machine)
	machine.position.x = 32.
	if bit==1:
		van=preload("res://native/transport/service.gd").new()
		van.yard=true
		van.models.assign(["freight"])
		add_child(van)
	if bit==2:
		# The moving bridge follows the existing actuator. Keep the original
		# pedestal collider, interaction distance, workers and cargo beds.
		var iron = preload("res://native/xinhai_shipyard_steel.gd")
		crane = iron.place(machine,iron.new().hoist(),"TravellingCrane",108.)
		var port := preload("res://native/xinhai_shipyard.gd").new()
		van = preload("res://native/transport/service.gd").new()
		van.yard = true
		add_child(van)
		port.name = "Shipyard"
		port.city = city
		add_child(port)
		terminal = port
		port.install_console(console-Vector3.UP*.54)
		board.position.y = 2.49
	else:
		city._batch(machine,cargo,city.basic)
		city._batch(self,parts,city.basic)
	if bit==1:
		var gardens := preload("res://native/xinhai_gardens.gd").new()
		gardens.name = "Gardens"
		gardens.city = city
		add_child(gardens)
		terminal = gardens

func refresh(grid: int, mask: int):
	powered = (grid & bit)!=0
	running = (grid & mask & bit)!=0
	if not running: reverse_time=0.
	if bit==2:
		var panel := get_node("Pendant") as MeshInstance3D
		if panel.material_override: sync_panel(panel.material_override)
	machine.visible = running or bit==2
	board.text = title+"\n"+("Нет питания" if (grid & bit)==0 else ("Работает" if running else "Остановлено"))

func sync_panel(surface: ShaderMaterial):
	surface.set_shader_parameter("powered",powered)
	surface.set_shader_parameter("travelling",running)

func near(p: Vector3) -> bool:
	return p.y>=0. and p.y<2.5 and absf(p.x-DESK.x)<1.8 and absf(p.z)<2.

func _point(index: int, side: int) -> Vector3:
	return Vector3([14.,22.,32.,40.][index],-.09,side*3.)

func advance(dt: float, visitor: Vector3):
	visible = visitor.length_squared()<125.*125.
	if van: van.yard_step(dt,visitor,running,get_parent().sky.mode==3)
	if not visible: return
	if running:
		var back:=minf(dt,reverse_time)
		reverse_time-=back
		clock = fposmod(clock+dt-2.*back,12.)
		var travel := 5.5*sin(clock*TAU/12.)
		machine.position.x = 32.+travel
		if crane:
			terminal.sync_forks(clock)
			var stroke := .83*(1.-smoothstep(3.7,5.5,absf(travel)))
			crane.set_instance_shader_parameter("hoist",Vector2(travel,stroke))
	for i in 2:
		var actor := workers[i]
		var side := 2*i-1
		var aim := _point(goals[i],side)
		var offset := aim-actor.position
		var speed := 1.55 if running else 1.2
		var gap := visitor-actor.position
		if gap.length_squared()<2.25:
			if gap.x*gap.x+gap.z*gap.z>.01:
				actor.rotation.y = rotate_toward(actor.rotation.y,atan2(-gap.x,-gap.z),dt*4.)
			actor.pose(strides[i],0.)
			continue
		if pauses[i]>0.:
			pauses[i] -= dt
			actor.rotation.y = rotate_toward(actor.rotation.y,PI if side>0 else 0.,dt*4.)
			actor.pose(strides[i],0.)
			continue
		var yaw := -signf(offset.x)*PI*.5
		actor.rotation.y = rotate_toward(actor.rotation.y,yaw,dt*4.)
		if absf(angle_difference(actor.rotation.y,yaw))>.18:
			actor.pose(strides[i],0.)
			continue
		var travel := minf(speed*dt,offset.length())
		actor.position = actor.position.move_toward(aim,travel)
		strides[i] += travel
		actor.pose(strides[i],speed)
		if actor.position.is_equal_approx(aim):
			pauses[i] = 1.5 if running else 3.
			goals[i] = posmod(goals[i]+(-1 if side<0 else 1),4)

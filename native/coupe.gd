extends Node3D
## Drivable CARLA coach on the existing persistent vehicle controller.
## Collision uses the same visible scene bounds as the courier.
const Handling = preload("res://native/transport/handling.gd")
const Coach = preload("res://native/transport/garage/coach.gd")
const Catalog = preload("res://native/transport/garage/catalog.gd")
var hold:=preload("transport/vehicle_registry/hold.gd").new()
var registry:=preload("transport/vehicle_registry/garage.gd").new()
var interior:=preload("transport/vehicle_registry/interior.gd").new()
signal telemetry(state: Dictionary)
var strapped := false
var preferred_view:=false
var report_clock:=0.
var coach: Coach=Coach.new()
var spec: Dictionary=Coach.GT
var handling := Handling.new()
var walkers:=preload("transport/vehicle_registry/walkers.gd").new()
var surface := Handling.Road.ASPHALT
var road_contact := Handling.Road.ASPHALT
var climate: Node
var audio := preload("res://native/transport/audio.gd").new()
var convoy
var city
var occupied := false
var leaves := {}
var swinging := 0
var elapsed := 0.
var swing := 0.

var cockpit := false
var steering := 0.
var column := Node3D.new()
var gauge := Node3D.new()
var sweep := 0.
var damp := false
var blades: Array[Node3D] = []
var velocity := 0.0
var heading := 0.0
var wheels: Array[Node3D] = []
var head: Array[SpotLight3D] = []
var high_beam := false
var handbrake := false
var lever := false
var last_l := false
var wheel_roll := 0.0
var paint := StandardMaterial3D.new()
var glass := StandardMaterial3D.new()
var rubber := StandardMaterial3D.new()
var metal := StandardMaterial3D.new()
var light_material := StandardMaterial3D.new()
var tail_material := StandardMaterial3D.new()


# The courier controller uses world AABBs. Reserve the door arc as well as
# the standing capsule against the same solids and the moving traffic OBBs.
var path: PackedVector3Array
var approach := 0.
var pedals: Array[Node3D] = []
var passage_side := 0

func _enter_tree():
	walkers.watch(get_tree())

func _exit_tree():
	walkers.detach(get_tree())

func clear_segment(a: Vector3, b: Vector3) -> bool:
	var count := maxi(1,ceili(a.distance_to(b)/.18))
	for i in count+1:
		if blocked(a.lerp(b,float(i)/count),.405): return false
	return true

func corridor(side: int, start: Vector3, entering: bool) -> PackedVector3Array:
	walkers.scan(global_position,0.)
	var seat_z: float = spec.seat.z-.064
	var sill := to_global(Vector3(1.38*side,0,.49+seat_z))
	var step := to_global(Vector3(1.87*side,0,.72+seat_z))
	var curb := to_global(Vector3(2.35*side,0,seat_z))
	sill.y = 0.
	step.y = 0.
	curb.y = 0.
	if not clear_segment(step,sill) or not clear_segment(curb,step): return []
	var pivot: Node3D = leaves[side]
	for i in 7:
		var axis := Basis(Vector3.UP,side*.98*i/6.)
		for j in 5:
			var local := pivot.position+axis*Vector3(0,0,spec.width*.25*j)
			if blocked(to_global(local),.205): return []
	var points := PackedVector3Array([start if entering else curb])
	if entering:
		var at := to_local(start)
		if absf(at.y)>.8: return []
		if absf(at.x)<1.48 and absf(at.z)>spec.extent.z-.01:
			points.append(to_global(Vector3(2.35*side,-position.y,signf(at.z)*maxf(absf(at.z),spec.extent.z+.47))))
		elif at.x*side<1.31: return []
		if points[-1].distance_to(curb)>.01: points.append(curb)
		for i in points.size()-1:
			if not clear_segment(points[i],points[i+1]): return []
	points.append(step)
	points.append(sill)
	return points

func access(side: int, hero: Node3D, entering: bool) -> bool:
	if hold.key or swinging or coach.extended() or absf(velocity)>.12: return false
	coach.set_far(false)
	var points := corridor(side,hero.position,entering)
	if points.is_empty() and not entering:
		side = -side
		points = corridor(side,hero.position,false)
	if points.is_empty(): return false
	park()
	path = points
	occupied = entering
	cockpit = entering and preferred_view
	passage_side = side
	approach = 0.
	for i in path.size()-3: approach += path[i].distance_to(path[i+1])/3.5
	swinging = side
	elapsed = -approach
	swing = .98
	coach.click()
	return true

func passage(dt: float, hero, camera: Camera3D):
	var old: Vector3 = hero.position
	var side := swinging
	hinges(dt)
	var t := clampf(elapsed,0.,.93)
	var seat := to_global(spec.seat)
	var foot := path[-3]
	if elapsed<0.:
		var distance := (approach+elapsed)*3.5
		for i in path.size()-3:
			var length := path[i].distance_to(path[i+1])
			foot = path[i].lerp(path[i+1],clampf(distance/maxf(length,.001),0.,1.))
			distance -= length
			if distance<0.: break
	else:
		var u := t if occupied else .93-t
		foot = foot.lerp(path[-2],smoothstep(0.,.29,u))
		foot = foot.lerp(path[-1],smoothstep(.29,.39,u))
		foot = foot.lerp(seat,smoothstep(.39,.6,u))
	hero.position = foot
	hero.visible = (t if occupied else .93-t)<.394
	if hero.visible:
		var stride := (foot-old)/maxf(dt,.001)
		if stride.length_squared()>.01: hero.rotation.y = atan2(-stride.x,-stride.z)
		hero.animate(dt,stride.limit_length(4.),false,false,0.,true,false)
	var eye := to_global(Vector3(3.48*side,2.04,3.85))
	if camera.position.distance_squared_to(position)<100.:
		eye = camera.position.lerp(eye,1.-exp(-dt*11.))
	var focus := to_global(Vector3(.77*side,1.,.09))
	for entry in handling.vicinity.query(city,focus,focus.distance_to(eye)+.16):
		if not entry[1].visible: continue
		var box: AABB = entry[0]
		var hit = box.grow(.16).intersects_segment(focus,eye)
		if hit!=null: eye = hit.lerp(focus,.05)
	camera.position = eye
	if eye.distance_squared_to(focus)>.001: camera.look_at(focus)
	coach.pilot(not hero.visible)
	if not swinging: passage_side = 0

func hinges(dt: float):
	if not swinging: return
	elapsed += dt
	var cycle := smoothstep(0.,.3,elapsed)*(1.-smoothstep(.61,.93,elapsed))
	leaves[swinging].rotation.y = swinging*swing*cycle
	if elapsed>=.93:
		coach.click()
		swinging = 0

# Only committed poses go to disk. A moving vehicle resumes braked.
func checkpoint() -> Dictionary:
	registry.mark(self,position)
	return {registry.FIELD:registry.record().duplicate(true),"p":position,"yaw":heading,"aboard":occupied,"view":cockpit if occupied else preferred_view,"model":spec.key,"case_strapped":strapped}

func cargo_action(at: Vector3) -> String:
	if spec.key!="courier" or occupied or swinging or absf(velocity)>.01: return ""
	var local := to_local(at)
	if absf(local.y)>.68 or absf(local.x)<1.25 or absf(local.x)>2.13 or local.z<3.02 or local.z>4.38: return ""
	if coach.travel>0. and coach.travel<coach.STROKE: return "Лоток движется"
	if not coach.deployed: return "Выдвинуть груз"
	if local.x>0.: return "Убрать груз"
	return "Снять ремни" if strapped else "Стянуть ремни"

func selector(at: Vector3) -> bool:
	if cargo_action(at)!="": return true
	if coach.extended(): return false
	if occupied or swinging or absf(velocity)>.01: return false
	var local:=to_local(at)
	return absf(local.x)<.94 and absf(local.y)<.65 and local.z>3.45 and local.z<5.08

func cycle(at: Vector3) -> bool:
	if hold.key or not selector(at): return false
	if cargo_action(at)!="":
		coach.set_far(false)
		if not coach.operate(at): return false
		telemetry.emit(status())
		return true
	registry.mark(self,position)
	var start:=Catalog.lookup(spec.key)
	for step_index in range(1,Catalog.Fleet.size()):
		if Catalog.try_model(self,(start+step_index)%Catalog.Fleet.size(),position,heading):
			pick_up()
			telemetry.emit(status())
			return true
	return false

func pick_up():
	hold.load_step(0.,0.,0.,true)
	registry.choose(spec.key)
	preferred_view=registry.current.view
	strapped=registry.current.strapped
	registry.finish(self)

func workshop(request:String)->bool:
	if not registry.service(self,request): return false
	telemetry.emit(status())
	return true

func status() -> Dictionary:
	return {"vehicle_id":registry.active,"condition":registry.current.duplicate(),"cabin":coach.cabin.snapshot(coach),"id":spec.key,"name":spec.name,"speed_mps":velocity,"heading_rad":heading,"occupied":occupied,
		"motor_on":handling.motor_on,"rpm":handling.rpm,"slip_rad":handling.slip,"gear":handling.gear,
		"yielding":handling.yielding,"grip":maxf(0.,handling.traction),"surface":road_contact,"handbrake":handbrake,"high_beam":high_beam,"door":swinging,"boot_open":hold.amount,"latched":not swinging and not coach.extended() and hold.key.is_empty(),
		"case_strapped":strapped,"tray":coach.travel,"braking":handling.braking,"lamps":head[0].visible,
		"steering":steering,"wet":damp,"cockpit":cockpit,"can_exit":occupied and not swinging and absf(velocity)<=.12 and
		(not corridor(-1,position,false).is_empty() or not corridor(1,position,false).is_empty())}

func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("p") is Vector3 or not data.get("yaw") is float: return false
	var p: Vector3 = data.p
	var angle: float = data.yaw
	if not p.is_finite() or not is_finite(angle) or absf(p.y)>.19 or maxf(absf(p.x),absf(p.z))>1075.: return false
	var index:=Catalog.lookup(data.get("model","pacific"))
	if not Catalog.try_model(self,index,p,angle):
		# Saved pose now occupied by a delivery or a changed solid.
		if data.get("aboard")!=true: return false
		angle=0.
		var found:=false
		for z in [23.,35.,11.,47.,59.]:
			p=Vector3(3.5,0.,z)
			if Catalog.try_model(self,index,p,angle):
				found=true
				break
		if not found: return false
	registry.load_book(data.get(registry.FIELD),spec.key)
	pick_up()
	strapped = data.get("case_strapped",false)==true
	park()
	position = p
	heading = angle
	handling.suspension.update(self,0.)
	handling.pose(self)
	occupied = data.get("aboard")==true
	preferred_view = data.get("view")==true
	cockpit = occupied and preferred_view
	coach.pilot(occupied)
	interior.sync(self,0.)
	return occupied


func material(m: StandardMaterial3D, c: Color, roughness: float, metallic: float):
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metallic


func mesh_piece(mesh: Mesh, mat: Material, p: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	parent.add_child(instance)
	instance.position = p
	return instance


func box_piece(p: Vector3, size: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh_piece(mesh, mat, p, parent)


func configure(world):
	city = world
	if get_parent(): climate = get_parent().get_node_or_null("Climate")
	position = Vector3(3.5,.03,23.0)
	material(paint,Color("547479"),.245,.60)
	paint.clearcoat_enabled=true
	paint.clearcoat=.29
	paint.clearcoat_roughness=.19
	material(glass,Color(.19,.29,.34,.245),.115,.26)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	material(rubber,Color("1a1d20"),.86,.02)
	material(metal,Color("b1b8bf"),.31,.78)
	material(light_material,Color("c5daf7"),.23,.18)
	light_material.emission_enabled=true
	light_material.emission=Color("c5daf7")
	light_material.emission_energy_multiplier=1.15
	material(tail_material,Color("923338"),.29,.19)
	tail_material.emission_enabled=true
	tail_material.emission=Color("df293d")
	tail_material.emission_energy_multiplier=1.35
	add_child(coach)
	coach.build(self,spec)
	pick_up()
	handling.suspension.bind(self)
	handling.suspension.update(self,0.)
	handling.pose(self)


func blocked(pos: Vector3, radius: float = 1.04) -> bool:
	if walkers.blocks(pos,radius): return true
	if convoy and convoy.occupied_at(pos,Vector3.RIGHT,Vector3.BACK,radius,radius): return true
	for entry in handling.vicinity.query(city,pos,radius):
		if not entry[1].visible:
			continue
		var b: AABB = entry[0]
		if absf(pos.x - b.get_center().x) > b.size.x * .5 + radius or absf(pos.z - b.get_center().z) > b.size.z * .5 + radius:
			continue
		if pos.x > b.position.x - radius and pos.x < b.end.x + radius and pos.z > b.position.z - radius and pos.z < b.end.z + radius and b.position.y < 1.40 and b.end.y > .24:
			return true
	return false


func focus_lamps(high: bool):
	high_beam = high
	light_material.emission_energy_multiplier = 1.55 if high else 1.08
	for lamp in head:
		lamp.rotation.x = -.045 if high else -.123
		lamp.spot_angle = 17. if high else 29.
		lamp.spot_range = 41. if high else 21.
		lamp.light_energy = 2.12 if high else 1.36

func park():
	if hold.key: hold.reset(self)
	lever = false
	handbrake = false
	last_l = Input.is_physical_key_pressed(KEY_L)
	focus_lamps(false)
	coach.reset_bay()
	handling.suspension.spacing = 0.
	if occupied: preferred_view=cockpit
	if swinging: leaves[swinging].rotation.y = 0.
	swinging = 0
	passage_side = 0
	for pedal in pedals: pedal.rotation.x = 0.
	occupied = false
	audio.silence()
	handling.reset()
	handling.suspension.update(self,0.)
	steering = 0.
	column.rotation.z = 0.
	gauge.rotation.z = 2.18
	handling.pose(self)
	cockpit = false
	velocity = 0.
	sweep = 0.
	for blade in blades: blade.rotation.z = 0.
	for lamp in head: lamp.visible = false
	tail_material.emission_energy_multiplier = 1.4
	coach.sync(0.)
	if registry.active!=registry.id(spec.key): pick_up()
	interior.sync(self,0.)

func step(dt: float, direction: Vector3, brake: bool, boost: bool, wet := false):
	if dt<=0.: return
	walkers.scan(global_position,dt)
	if occupied:
		var key := Input.is_physical_key_pressed(KEY_L)
		if key and not last_l: focus_lamps(not high_beam)
		last_l = key
	handbrake = occupied and (lever or Input.is_physical_key_pressed(KEY_X))
	var start:=global_position
	if wet!=damp:
		damp = wet
		paint.roughness = .193 if wet else .245
		paint.clearcoat_roughness = .116 if wet else .19
		glass.roughness = .087 if wet else .115
		registry.finish(self)
	road_contact = Handling.surface_at(climate,global_position,wet,surface)
	var road := road_contact
	handling.yielding=false
	var steps := maxi(1,ceili(dt*60.-.00001))
	for i in steps:
		var old := velocity
		handling.integrate(self,dt/steps,direction,brake,boost,road)
		if coach.tray: coach.load_step(dt/steps,(velocity-old)*steps/dt,handling.yaw_rate*velocity)
		else: hold.load_step(dt/steps,(velocity-old)*steps/dt,handling.yaw_rate*velocity,strapped)
	handling.pose(self)
	handling.suspension.marks(self,dt,road)
	column.rotation.z = steering*2.13
	if pedals.size()==2:
		pedals[0].rotation.x = move_toward(pedals[0].rotation.x,.27 if handling.braking else 0.,dt*3.)
		pedals[1].rotation.x = .21*absf(handling.pedal)
	sweep = fposmod(sweep+dt*4.51,TAU) if coach.precipitation(dt,wet) else move_toward(sweep,TAU if sweep>PI else 0.,dt*6.)
	for blade in blades: blade.rotation.z = -.557*(1.-cos(sweep))
	gauge.rotation.z = 2.18-4.36*absf(velocity)/28.
	tail_material.emission_energy_multiplier = 3.0 if handling.braking else 1.4
	if occupied:
		if handling.motor_on: audio.road(self,velocity,handling.braking,road==Handling.Road.RAIN,dt,spec.key=="vector")
		elif audio.active: audio.silence()
	coach.sync(dt)
	registry.advance(self,global_position.distance_to(start),dt)
	interior.sync(self,dt)
	for l in head:
		l.visible = occupied
	report_clock-=dt
	if report_clock<=0. and telemetry.has_connections():
		report_clock=.1
		telemetry.emit(status())

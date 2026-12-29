extends Node3D
## Original non-combat touring coupe; native Godot geometry and PBR materials.
## Collision uses the same visible scene bounds as the courier.
const Handling = preload("res://native/transport/handling.gd")
var handling := Handling.new()
var surface := Handling.Road.ASPHALT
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
var instrument: ShaderMaterial
var sweep := 0.
var damp := false
var blades: Array[Node3D] = []
var velocity := 0.0
var heading := 0.0
var wheels: Array[Node3D] = []
var head: Array[OmniLight3D] = []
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

func clear_segment(a: Vector3, b: Vector3) -> bool:
	var count := maxi(1,ceili(a.distance_to(b)/.18))
	for i in count+1:
		if blocked(a.lerp(b,float(i)/count),.405): return false
	return true

func corridor(side: int, start: Vector3, entering: bool) -> PackedVector3Array:
	var sill := to_global(Vector3(1.38*side,0,.49))
	var step := to_global(Vector3(1.87*side,0,.72))
	var curb := to_global(Vector3(2.35*side,0,0))
	sill.y = 0.
	step.y = 0.
	curb.y = 0.
	if not clear_segment(step,sill) or not clear_segment(curb,step): return []
	var pivot: Node3D = leaves[side]
	for i in 7:
		var axis := Basis(Vector3.UP,side*.98*i/6.)
		for j in 5:
			var local := pivot.position+axis*Vector3(0,0,.368*j)
			if blocked(to_global(local),.205): return []
	var points := PackedVector3Array([start if entering else curb])
	if entering:
		var at := to_local(start)
		if absf(at.y)>.8: return []
		if absf(at.x)<1.48 and absf(at.z)>2.24:
			points.append(to_global(Vector3(2.35*side,-position.y,signf(at.z)*maxf(absf(at.z),2.72))))
		elif at.x*side<1.31: return []
		if points[-1].distance_to(curb)>.01: points.append(curb)
		for i in points.size()-1:
			if not clear_segment(points[i],points[i+1]): return []
	points.append(step)
	points.append(sill)
	return points

func access(side: int, hero: Node3D, entering: bool) -> bool:
	if swinging or absf(velocity)>.12: return false
	var points := corridor(side,hero.position,entering)
	if points.is_empty() and not entering:
		side = -side
		points = corridor(side,hero.position,false)
	if points.is_empty(): return false
	park()
	path = points
	occupied = entering
	passage_side = side
	approach = 0.
	for i in path.size()-3: approach += path[i].distance_to(path[i+1])/3.5
	swinging = side
	elapsed = -approach
	swing = .98
	return true

func passage(dt: float, hero, camera: Camera3D):
	var old: Vector3 = hero.position
	var side := swinging
	hinges(dt)
	var t := clampf(elapsed,0.,.93)
	var seat := to_global(Vector3(-.35,.24,.06))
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
	for entry in city.solids:
		if not entry[1].visible: continue
		var box: AABB = entry[0]
		var hit = box.grow(.16).intersects_segment(focus,eye)
		if hit!=null: eye = hit.lerp(focus,.05)
	camera.position = eye
	if eye.distance_squared_to(focus)>.001: camera.look_at(focus)
	if not swinging: passage_side = 0

func hinges(dt: float):
	if not swinging: return
	elapsed += dt
	var cycle := smoothstep(0.,.3,elapsed)*(1.-smoothstep(.61,.93,elapsed))
	leaves[swinging].rotation.y = swinging*swing*cycle
	if elapsed>=.93: swinging = 0

# Only committed poses go to disk. A moving vehicle resumes braked.
func checkpoint() -> Dictionary:
	return {"p":position,"yaw":heading,"aboard":occupied,"view":cockpit}

func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("p") is Vector3 or not data.get("yaw") is float: return false
	var p: Vector3 = data.p
	var angle: float = data.yaw
	if not p.is_finite() or not is_finite(angle) or absf(p.y)>.19 or maxf(absf(p.x),absf(p.z))>1075.: return false
	var frame := Basis(Vector3.UP,angle)
	if Handling.blocked(self,p,frame.x,frame.z): return false
	park()
	position = p
	heading = angle
	handling.suspension.update(self,0.)
	handling.pose(self)
	occupied = data.get("aboard")==true
	cockpit = occupied and data.get("view")==true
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
	position = Vector3(3.5,.03,23.0)
	material(paint,Color("547479"),.245,.60)
	paint.clearcoat_enabled=true
	paint.clearcoat=.42
	paint.clearcoat_roughness=.19
	material(glass,Color(.15,.23,.25,.43),.115,.26)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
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
	preload("res://native/transport/pacific_gt_art.gd").new().build(self)
	handling.suspension.bind(self)
	handling.suspension.update(self,0.)
	handling.pose(self)


func blocked(pos: Vector3, radius: float = 1.04) -> bool:
	if convoy and convoy.occupied_at(pos,Vector3.RIGHT,Vector3.BACK,radius,radius): return true
	for entry in city.solids:
		if not entry[1].visible:
			continue
		var b: AABB = entry[0]
		if absf(pos.x - b.get_center().x) > b.size.x * .5 + radius or absf(pos.z - b.get_center().z) > b.size.z * .5 + radius:
			continue
		if pos.x > b.position.x - radius and pos.x < b.end.x + radius and pos.z > b.position.z - radius and pos.z < b.end.z + radius and b.position.y < 1.40 and b.end.y > .24:
			return true
	return false


func park():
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
	if instrument: instrument.set_shader_parameter(&"kmh",0.)
	handling.pose(self)
	cockpit = false
	velocity = 0.
	sweep = 0.
	for blade in blades: blade.rotation.z = 0.
	for lamp in head: lamp.visible = false
	tail_material.emission_energy_multiplier = 1.4

func step(dt: float, direction: Vector3, brake: bool, boost: bool, wet := false):
	if dt<=0.: return
	if wet!=damp:
		damp = wet
		paint.roughness = .193 if wet else .245
		paint.clearcoat_roughness = .116 if wet else .19
		glass.roughness = .087 if wet else .115
	var road := Handling.Road.RAIN if wet and surface==Handling.Road.ASPHALT else surface
	var steps := maxi(1,ceili(dt*60.-.00001))
	for i in steps:
		handling.integrate(self,dt/steps,direction,brake,boost,road)
	handling.pose(self)
	column.rotation.z = steering*2.13
	if pedals.size()==2:
		pedals[0].rotation.x = move_toward(pedals[0].rotation.x,-.27 if handling.braking else 0.,dt*3.)
		pedals[1].rotation.x = -.21*absf(handling.pedal)
	sweep = fposmod(sweep+dt*4.51,TAU) if wet else move_toward(sweep,TAU if sweep>PI else 0.,dt*6.)
	for blade in blades: blade.rotation.z = -.557*(1.-cos(sweep))
	gauge.rotation.z = 2.18-4.36*absf(velocity)/28.
	if instrument: instrument.set_shader_parameter(&"kmh",absf(velocity)*3.6)
	tail_material.emission_energy_multiplier = 3.0 if handling.braking else 1.4
	if occupied: audio.road(self,velocity,handling.braking,wet,dt)
	for l in head:
		l.visible = occupied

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


func access(side: int):
	if not leaves.has(side): return
	# Keep the other side latched. Check the swept edge against street solids.
	if swinging and swinging!=side: leaves[swinging].rotation.y = 0.
	swinging = side
	elapsed = 0.
	var edge := to_global(Vector3(side*1.87,.65,.27))
	swing = .23 if blocked(edge,.37) else .88

func hinges(dt: float):
	if not swinging: return
	elapsed += dt*(1.+minf(absf(velocity)*2.,6.))
	var cycle := smoothstep(0.,.31,elapsed)*(1.-smoothstep(.47,.93,elapsed))
	leaves[swinging].rotation.y = swinging*swing*cycle
	if elapsed>=.93: swinging = 0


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
	preload("res://native/coupe_model.gd").new().build(self)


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
	occupied = false
	audio.silence()
	handling.reset()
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
	sweep = fposmod(sweep+dt*4.51,TAU) if wet else move_toward(sweep,TAU if sweep>PI else 0.,dt*6.)
	for blade in blades: blade.rotation.z = -.557*(1.-cos(sweep))
	gauge.rotation.z = 2.18-4.36*absf(velocity)/28.
	tail_material.emission_energy_multiplier = 3.0 if handling.braking else 1.4
	if occupied: audio.road(self,velocity,handling.braking,wet,dt)
	for l in head:
		l.visible = occupied

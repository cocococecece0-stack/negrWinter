extends Node3D
## Original non-combat touring coupe; native Godot geometry and PBR materials.
## Collision uses the same visible scene bounds as the courier.
var city
var occupied := false
var cockpit := false
var steering := 0.
var column := Node3D.new()
var gauge := Node3D.new()
var sweep := 0.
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
	material(glass,Color(.15,.23,.25,.43),.13,.26)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	material(rubber,Color("1a1d20"),.91,.02)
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
	occupied = false
	cockpit = false
	velocity = 0.
	sweep = 0.
	for blade in blades: blade.rotation.z = 0.
	for lamp in head: lamp.visible = false
	tail_material.emission_energy_multiplier = 1.4

func step(dt: float, direction: Vector3, brake: bool, boost: bool, wet := false):
	var throttle := clampf(-direction.z, -1.0, 1.0)
	var top := 27.0 if boost else 20.0
	var target := throttle * (top if throttle >= 0.0 else 7.0)
	if brake:
		target = 0.0
	var rate := 12.5 if brake else (9.5 if absf(throttle) > .1 else 5.0)
	velocity = move_toward(velocity, target, rate * (.74 if wet else 1.) * dt)
	steering = move_toward(steering,-direction.x,dt*4.1)
	column.rotation.z = steering*2.13
	sweep = fposmod(sweep+dt*4.51,TAU) if wet else move_toward(sweep,TAU if sweep>PI else 0.,dt*6.)
	for blade in blades: blade.rotation.z = -.557*(1.-cos(sweep))
	if absf(velocity) > .15:
		heading += steering * clampf(absf(velocity) / 6., .25, 1.25) * dt * (1.0 if velocity > 0.0 else -1.0)
	var old := position
	var next := position + Vector3(-sin(heading), 0, -cos(heading)) * velocity * dt
	next = next.clamp(Vector3(-1075, .03, -1075), Vector3(1075, .03, 1075))
	if not blocked(next):
		position = next
	else:
		velocity = 0.
	rotation.y = heading
	wheel_roll = fposmod(wheel_roll+signf(velocity)*old.distance_to(position)/.43,TAU)
	for wheel in wheels:
		var toe := 0.
		if wheel.position.z<0.:
			toe = steering*(.458-.093*steering*signf(wheel.position.x))
		wheel.basis = Basis(Vector3.UP,toe)*Basis(Vector3.RIGHT,-wheel_roll)
	gauge.rotation.z = 2.18-4.36*absf(velocity)/28.
	tail_material.emission_energy_multiplier = 3.0 if brake else 1.4
	for l in head:
		l.visible = occupied

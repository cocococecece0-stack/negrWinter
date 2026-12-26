extends Node3D
## Original non-combat touring coupe; native Godot geometry and PBR materials.
## Collision uses the same visible scene bounds as the courier.
var city
var occupied := false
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


# Rounded cross-section loft: silhouette is geometry, not an image.
func shell(sections: Array, mat: Material):
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertices: Array[Vector3] = []
	for sec in sections:
		var z: float = sec[0]
		var width: float = sec[1]
		var low: float = sec[2]
		var high: float = sec[3]
		for k in 16:
			var a := TAU * k / 16.0
			vertices.append(Vector3(cos(a) * width, lerpf(low, high, (sin(a) + 1.0) * .5), z))
	for j in range(sections.size() - 1):
		for k in 16:
			var a := j * 16 + k
			var b := j * 16 + (k + 1) % 16
			var c := a + 16
			var d := b + 16
			for index in [a, b, c, b, d, c]:
				surf.add_vertex(vertices[index])
	surf.generate_normals()
	surf.index()
	mesh_piece(surf.commit(), mat, Vector3.ZERO)


func configure(world):
	city = world
	position = Vector3(3.5, .03, 23.0)
	material(paint, Color("124b62"), .23, .78)
	material(glass, Color("243e4d"), .12, .43)
	material(rubber, Color("11161c"), .86, .02)
	material(metal, Color("b1bdcb"), .29, .82)
	material(light_material, Color("c2ebff"), .23, .2)
	light_material.emission_enabled = true
	light_material.emission = Color("b5defc")
	light_material.emission_energy_multiplier = 2.0
	material(tail_material, Color("c52036"), .25, .2)
	tail_material.emission_enabled = true
	tail_material.emission = Color("fa3348")
	tail_material.emission_energy_multiplier = 1.4
	# Body and separate panoramic cabin.
	shell([[-2.25, .70, .42, .72], [-1.85, .99, .29, .90], [-.90, 1.04, .26, .97], [.65, 1.04, .26, .98], [1.78, .94, .32, .86], [2.18, .68, .45, .72]], paint)
	shell([[-1.0, .63, .84, 1.02], [-.69, .78, .91, 1.39], [0., .83, .94, 1.50], [.65, .75, .92, 1.44], [1.16, .56, .84, 1.02]], glass)
	for side in [-1, 1]:
		box_piece(Vector3(side * .93, .37, -.02), Vector3(.12, .13, 3.1), metal)
		box_piece(Vector3(side * .84, .76, -2.11), Vector3(.44, .115, .11), light_material)
		box_piece(Vector3(side * .79, .75, 2.05), Vector3(.48, .10, .08), tail_material)
		box_piece(Vector3(side * .94, .93, -.5), Vector3(.26, .13, .23), paint)
		for z in [-1.35, 1.28]:
			var pivot := Node3D.new()
			add_child(pivot)
			pivot.position = Vector3(side * .91, .45, z)
			var tyre := CylinderMesh.new()
			tyre.top_radius = .43
			tyre.bottom_radius = .43
			tyre.height = .29
			tyre.radial_segments = 28
			var wheel := mesh_piece(tyre, rubber, Vector3.ZERO, pivot)
			wheel.rotation.z = PI * .5
			var rim := CylinderMesh.new()
			rim.top_radius = .27
			rim.bottom_radius = .27
			rim.height = .055
			rim.radial_segments = 24
			var rim_piece := mesh_piece(rim, metal, Vector3(side * .16, 0, 0), pivot)
			rim_piece.rotation.z = PI * .5
			wheels.append(pivot)
		var l := OmniLight3D.new()
		add_child(l)
		l.position = Vector3(side * .69, .78, -2.00)
		l.light_color = Color("cee6ff")
		l.omni_range = 5.0
		l.light_energy = .55
		l.shadow_enabled = false
		l.visible = false
		head.append(l)
	box_piece(Vector3(0, .54, -2.18), Vector3(.79, .21, .08), rubber)
	box_piece(Vector3(0, .61, 2.15), Vector3(.57, .12, .055), metal)
	box_piece(Vector3(0, .38, 1.96), Vector3(1.1, .11, .1), metal)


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


func step(dt: float, direction: Vector3, brake: bool, boost: bool):
	var throttle := clampf(-direction.z, -1.0, 1.0)
	var top := 27.0 if boost else 20.0
	var target := throttle * (top if throttle >= 0.0 else 7.0)
	if brake:
		target = 0.0
	velocity = move_toward(velocity, target, (24.0 if brake else (9.5 if absf(throttle) > .1 else 5.0)) * dt)
	if absf(velocity) > .15:
		heading -= direction.x * clampf(absf(velocity) / 6., .25, 1.25) * dt * (1.0 if velocity > 0.0 else -1.0)
	var next := position + Vector3(-sin(heading), 0, -cos(heading)) * velocity * dt
	next = next.clamp(Vector3(-1075, .03, -1075), Vector3(1075, .03, 1075))
	if not blocked(next):
		position = next
	else:
		velocity = 0.
	rotation.y = heading
	wheel_roll += velocity * dt / .43
	for wheel in wheels:
		wheel.rotation.x = -wheel_roll
	tail_material.emission_energy_multiplier = 3.0 if brake else 1.4
	for l in head:
		l.visible = occupied

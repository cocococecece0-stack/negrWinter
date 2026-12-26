extends RefCounted
## Static fittings use one vertex-coloured surface per room.
const OAK = Color("946846")
const EDGE = Color("49372c")
const IRON = Color("39494e")
const LINEN = Color("d6cdb6")
const TEAL = Color("3e706d")
const RED = Color("a04936")
var surface := SurfaceTool.new()
var cube := BoxMesh.new()
var cushion := SphereMesh.new()
var tin := CylinderMesh.new()
var room: Node3D

func piece(p: Vector3, size: Vector3, colour: Color, mesh: PrimitiveMesh = cube):
	var data := mesh.get_mesh_arrays()
	for idx in data[Mesh.ARRAY_INDEX]:
		surface.set_color(colour.srgb_to_linear())
		surface.set_normal((data[Mesh.ARRAY_NORMAL][idx] / size).normalized())
		surface.add_vertex(p + data[Mesh.ARRAY_VERTEX][idx] * size)

func solid(p: Vector3, size: Vector3):
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = p
	room.add_child(body)

func table(x: float, z: float, width: float, height: float):
	piece(Vector3(x,height,z),Vector3(width,.085,.84),OAK)
	for side in [-1,1]:
		for end in [-1,1]:
			piece(Vector3(x+side*(width*.5-.09),height*.5,z+end*.32),Vector3(.07,height,.07),IRON)
	solid(Vector3(x,height*.5,z),Vector3(width,height+.08,.84))

func build(parent: Node3D, label: String):
	room = parent
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	cushion.radial_segments = 12
	cushion.rings = 6
	cushion.height = 1
	tin.radial_segments = 10
	tin.rings = 1
	tin.height = 1
	var flat := label.begins_with("Flat")
	var accent := TEAL if label in ["Flat 01","Shop"] else RED
	# Skirting, entrance frame, radiator and pendant shade.
	for side in [-1,1]:
		piece(Vector3(3.85*side,.12,0),Vector3(.08,.18,6.8),EDGE)
		piece(Vector3(.79*side,1.29,3.36),Vector3(.14,2.58,.16),OAK)
	piece(Vector3(0,2.58,3.36),Vector3(1.72,.14,.16),OAK)
	piece(Vector3(0,.12,-3.33),Vector3(7.8,.18,.08),EDGE)
	for i in 12:
		piece(Vector3(-.62+i*.11,.43,-3.22),Vector3(.085,.62,.15),LINEN)
	piece(Vector3(0,2.99,0),Vector3(.02,.32,.02),IRON)
	piece(Vector3(0,2.84,0),Vector3(.52,.12,.52),accent,tin)
	piece(Vector3(0,2.77,0),Vector3(.44,.035,.44),LINEN,tin)
	# Back shelves with books, stock or parts bins.
	for s in [-1,1]:
		piece(Vector3(-2.27+s*1.10,1.15,-2.86),Vector3(.08,2.3,.62),EDGE)
	solid(Vector3(-2.27,1.15,-2.86),Vector3(2.28,2.3,.62))
	for j in 5:
		var y := .23+j*.50
		piece(Vector3(-2.27,y,-2.86),Vector3(2.2,.06,.60),OAK)
		if j == 4: continue
		for i in (10 if flat else 5):
			var tint: Color = [accent,LINEN,IRON,OAK][(i+j*3)%4]
			if flat:
				var h := .22 + .045*((i*3+j)%5)
				piece(Vector3(-3.22+i*.20,y+.03+h*.5,-2.72),Vector3(.16,h,.26),tint)
			elif label == "Shop":
				piece(Vector3(-3.1+i*.41,y+.18,-2.74),Vector3(.24,.30,.24),tint,tin)
				piece(Vector3(-3.1+i*.41,y+.18,-2.74),Vector3(.25,.10,.25),LINEN,tin)
			else:
				piece(Vector3(-3.1+i*.41,y+.17,-2.74),Vector3(.38,.28,.36),tint)
				piece(Vector3(-3.1+i*.41,y+.19,-2.55),Vector3(.16,.05,.02),LINEN)
	if flat:
		piece(Vector3(1.9,.04,-.7),Vector3(3.18,.02,3.5),accent)
		for s in [-1,1]:
			piece(Vector3(1.9,.052,-.7+s*1.58),Vector3(3,.005,.056),LINEN)
		var bed := label == "Flat 02"
		var depth := 1.86 if bed else .91
		piece(Vector3(2,.26,-1.8),Vector3(2.68,.4,depth),EDGE)
		piece(Vector3(2,.57,-1.8),Vector3(2.7,.29,depth),LINEN if bed else accent)
		piece(Vector3(2,.82,-1.8-depth*.47),Vector3(2.72,.96,.18),OAK if bed else accent)
		for s in [-1,1]:
			piece(Vector3(2+s*.68,.82,-1.8-depth*.24),Vector3(.89,.32,.52),LINEN,cushion)
		solid(Vector3(2,.38,-1.8),Vector3(2.7,.76,depth))
		table(-2.25,.74,1.76,.78)
		piece(Vector3(-2.42,.85,.71),Vector3(.50,.04,.34),LINEN)
		piece(Vector3(-1.75,.91,.7),Vector3(.16,.18,.16),accent,tin)
	else:
		table(1.98,-2.5,2.83,.91)
		if label == "Workshop":
			piece(Vector3(2,1.76,-3.25),Vector3(2.9,1.39,.09),EDGE)
			for i in 7:
				var x := .89+i*.36
				piece(Vector3(x,1.70,-3.16),Vector3(.05,.54,.05),IRON)
				piece(Vector3(x,1.95,-3.16),Vector3(.22,.09,.08),LINEN)
				piece(Vector3(x,1.49,-3.16),Vector3(.083,.21,.08),accent)
			piece(Vector3(2.6,1.13,-2.46),Vector3(.89,.37,.48),RED)
			piece(Vector3(2.6,1.21,-2.46),Vector3(.90,.035,.49),IRON)
		else:
			table(-1.83,1.08,2.7,.98)
			piece(Vector3(-1.4,1.18,1.07),Vector3(.58,.31,.45),IRON)
			piece(Vector3(-1.4,1.43,1.07),Vector3(.44,.23,.09),TEAL)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .79
	surface.set_material(mat)
	surface.index()
	var instance := MeshInstance3D.new()
	instance.name = "Fittings"
	instance.mesh = surface.commit()
	instance.visibility_range_end = 31
	room.add_child(instance)

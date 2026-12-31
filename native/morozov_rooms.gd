extends RefCounted
## Static fittings use one vertex-coloured surface per room.
const OAK = Color("946846")
const EDGE = Color("49372c")
const IRON = Color("39494e")
const LINEN = Color("d6cdb6")
const TEAL = Color("3e706d")
const RED = Color("a04936")
const Kit = preload("res://native/architecture_mesh.gd")
var m := Kit.new()
var cube := BoxMesh.new()
var cushion := SphereMesh.new()
var tin := CylinderMesh.new()
var room: Node3D

func piece(p: Vector3, size: Vector3, colour: Color, mesh: PrimitiveMesh = cube):
	var finish := Kit.ASH if colour==OAK or colour==EDGE else Kit.METAL if colour==IRON else Kit.PAINT
	if mesh==cube:
		if size.y<.03 and size.x>2.: finish = Kit.CLOTH
		if p.x>1. and absf(p.z+1.8)<.01 and size.y>.27 and colour!=EDGE: finish = Kit.CLOTH
		m.box(p,size,colour,finish)
		return
	var data := mesh.get_mesh_arrays()
	var start := m.vertices.size()
	for i in data[Mesh.ARRAY_VERTEX].size():
		m.vertices.append(p+data[Mesh.ARRAY_VERTEX][i]*size)
		m.normals.append((data[Mesh.ARRAY_NORMAL][i]/size).normalized())
		m.colors.append(colour)
		m.finishes.append(Vector2(Kit.CLOTH if mesh==cushion else Kit.METAL,0))
	for index in data[Mesh.ARRAY_INDEX]:
		m.indices.append(start+index)
		m.distant.append(start+index)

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
	m.lod_error = .046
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
				if j<3: continue # real bread display installed under Fittings below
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
		# Study seating is the streamed Poly Haven settee in this exact footprint.
		if bed:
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
		else:
			table(-1.83,1.08,2.7,.98)
			piece(Vector3(-1.4,1.18,1.07),Vector3(.58,.31,.45),IRON)
			piece(Vector3(-1.4,1.43,1.07),Vector3(.44,.23,.09),TEAL)
	preload("res://native/morozov_joinery.gd").dress(m,label,accent)
	var instance := Kit.place(room,m.bake(),"Fittings",31.)
	if label=="Workshop":
		# The vice handle hangs past the front edge of the .91 m worktop.
		# Parenting under Fittings keeps the closed-room cull for both tools.
		var prop = preload("res://native/street_prop.gd")
		prop.mount(instance,"bench_vice_01",Vector3(1.22,.953,-2.27),14.,1.38,0.,false)
		prop.mount(instance,"metal_toolbox",Vector3(2.67,.953,-2.47),16.,1.34,-.11,false)
	# Door and breaker state can be restored independently for each room.
	instance.material_override = instance.mesh.surface_get_material(0).duplicate()
	var zone := ["Flat 01","Flat 02","Shop","Workshop"].find(label)+1
	instance.material_override.set_shader_parameter("suite",float(zone))
	if label=="Shop":
		preload("res://native/morozov_reference/north_detail.gd").interior(instance,parent.get_parent().world)

extends RefCounted
## Preserve imported tangent frames inside the existing single-surface kits.
## Negative U marks atlas vertices. RGB encodes the signed tangent, A its hand.
const Kit = preload("res://native/architecture_mesh.gd")
var parts := {}

func _init():
	var root: Node = load("res://assets/aurelia_art/fixtures.glb").instantiate()
	for label in ["Cover","Planter","CameraCase"]:
		var obj := root.find_child(label,true,false) as MeshInstance3D
		parts[label] = obj.mesh.surface_get_arrays(0)
	root.free()

func append(m: Kit, label: String, at: Vector3, frame := Basis.IDENTITY):
	var data: Array = parts[label]
	var pose := m.pose*Transform3D(frame,at)
	var normal := pose.basis.inverse().transposed()
	var start := m.vertices.size()
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tangent: PackedFloat32Array = data[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	for i in vertices.size():
		var t := (pose.basis*Vector3(tangent[4*i],tangent[4*i+1],tangent[4*i+2])).normalized()*.5
		m.vertices.append(pose*vertices[i])
		m.normals.append((normal*normals[i]).normalized())
		m.colors.append(Color(.5+t.x,.5+t.y,.5+t.z,step_hand(tangent[4*i+3])))
		m.finishes.append(Vector2(-1.-uv[i].x,uv[i].y))
	for index in data[Mesh.ARRAY_INDEX]:
		m.indices.append(start+index)
		if not m.fine_detail: m.distant.append(start+index)

static func step_hand(value: float) -> float:
	return 1. if value>0. else 0.

static func condenser(m: Kit, x: float, y: float):
	var p := Vector3(x,y,.266)
	var steel := Color("686f70")
	m.box(p,Vector3(.98,.77,.449),Color("bbbeb7"),Kit.METAL)
	var start := m.vertices.size()
	var a := Vector3(.48,0,0)
	var b := Vector3(0,.375,0)
	var q := p+Vector3.BACK*.229
	m.face(q-a-b,q+a-b,q+a+b,q-a+b,Color.WHITE,Kit.METAL)
	var t := m.pose.basis.x*.5
	for i in 4:
		m.colors[start+i] = Color(.5+t.x,.5+t.y,.5+t.z,1.)
		m.finishes[start+i] = Vector2(-1.504-(.492 if i in [1,2] else 0.),.496 if i<2 else .004)
	for side in [-1.,1.]:
		var base := p+Vector3(side*.328,-.409,0)
		m.box(base,Vector3(.071,.053,.583),steel,Kit.METAL)
		m.beam(base+Vector3(0,0,.158),base+Vector3(0,-.31,-.266),.04,.036,steel)
		m.jamb(base+Vector3(0,-.15,-.251),Vector3(.115,.51,.059),steel,Kit.METAL)

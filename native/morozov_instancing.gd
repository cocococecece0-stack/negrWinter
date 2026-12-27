extends RefCounted
## Static transforms grouped by material. Repack only when a whole module changes.
var groups := {}
var batches := {}
var cube := BoxMesh.new()
var visible_count := 0

func box(mat: Material, at: Vector3, size: Vector3, section: Node3D = null, rotation := Basis.IDENTITY):
	if not groups.has(mat): groups[mat] = []
	var transform := Transform3D(rotation*Basis.from_scale(size),at)
	if section: transform = section.transform * transform
	groups[mat].append([section,transform])

func build(parent: Node3D):
	for mat in groups:
		var batch := MultiMeshInstance3D.new()
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = cube
		mesh.instance_count = groups[mat].size()
		batch.multimesh = mesh
		batch.material_override = mat
		parent.add_child(batch)
		batches[mat] = mesh
	refresh()

func refresh():
	visible_count = 0
	for mat in groups:
		var mesh: MultiMesh = batches[mat]
		var n := 0
		for piece in groups[mat]:
			if piece[0]!=null and not piece[0].visible: continue
			mesh.set_instance_transform(n,piece[1])
			n += 1
		mesh.visible_instance_count = n
		visible_count += n

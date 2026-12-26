extends RefCounted
## Each tile owns three culled batches. Mesh LODs come from the GLB importer.
const PROPS := ["painted_wooden_bench", "metal_trash_can", "fire_hydrant"]
var meshes := {}
var finishes := {}

func _init():
	for id in PROPS:
		var source: Node = load("res://assets/scans/%s.glb" % id).instantiate()
		var model: MeshInstance3D = source.find_children("*","MeshInstance3D",true,false)[0]
		meshes[id] = model.mesh
		source.free()
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/%s_diff_1k.jpg" % id)
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/%s_nor_gl_1k.jpg" % id)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = .76
		finishes[id] = mat

func furnish(body: StaticBody3D, manager, station: bool):
	for id in PROPS:
		var placements: Array[Transform3D] = []
		for side in [-1,1]:
			for end in [-1,1]:
				var pos := Vector3(10.6*side,-.09,21.0*end)
				var size := Vector3(.5,.84,1.96)
				var stretch := 1.68
				if id == "metal_trash_can":
					if station and side == -1 and end == 1: continue
					pos.z = 23.4*end
					size = Vector3(.56,.91,.78)
					stretch = 1.
				elif id == "fire_hydrant":
					pos = Vector3(7.95*side,-.09,13.0*end)
					size = Vector3(.31,.8,.28)
					stretch = 1.
				var basis := Basis(Vector3.UP,-side*PI*.5) * Basis.from_scale(Vector3(stretch,1,1))
				placements.append(Transform3D(basis,pos))
				manager._solid(body,pos+Vector3.UP*size.y*.5,size)
		var batch := MultiMeshInstance3D.new()
		batch.name = id
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = meshes[id]
		batch.multimesh.instance_count = placements.size()
		for i in placements.size():
			batch.multimesh.set_instance_transform(i,placements[i])
		batch.material_override = finishes[id]
		batch.visibility_range_end = 115
		batch.visibility_range_end_margin = 8
		body.add_child(batch)

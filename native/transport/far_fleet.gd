extends RefCounted
## One opaque surface beyond the cabin LOD. Same lens triangles and hub
## locations as the hero meshes. Tyre profile from morozov_winter/wheel.py.
const PROFILE := [Vector2(-.108,.429),Vector2(.101,.438),Vector2(.156,.366),Vector2(.162,.289),Vector2(.141,.246),Vector2(.137,0.)]
const SIDES := 12

static func append(skin: SurfaceTool, car: Node):
	for lens in ["Optic","Tail"]:
		var source := car.find_child(lens,true,false) as MeshInstance3D
		var data := source.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for k in ids:
			skin.set_normal(normals[k])
			skin.set_uv(Vector2.ZERO)
			skin.set_uv2(Vector2(5. if lens=="Optic" else 6.,0.))
			skin.add_vertex(vertices[k])
	for side: float in [-1.,1.]:
		for axle: float in preload("res://native/coupe_model.gd").WHEEL_Z:
			for row in range(1,PROFILE.size()):
				var a: Vector2 = PROFILE[row-1]
				var b: Vector2 = PROFILE[row]
				for k in SIDES:
					var corners := [0,1,2] if row==PROFILE.size()-1 else [0,1,2,2,1,3]
					for corner in corners:
						var pt := a if (corner&1)==0 else b
						var angle: float = (k+(corner>>1))*TAU*side/SIDES
						var rim := Vector3(0,cos(angle),sin(angle))
						skin.set_normal((Vector3.RIGHT*(a.y-b.y)*side+rim*(b.x-a.x)).normalized())
						skin.set_uv(Vector2(pt.y,angle))
						skin.set_uv2(Vector2(7. if row<4 else 8.,0.))
						skin.add_vertex(Vector3(side*(.83+pt.x),.442,axle)+rim*pt.y)

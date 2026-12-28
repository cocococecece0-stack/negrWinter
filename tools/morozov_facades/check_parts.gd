extends SceneTree
## Validate the actual OBJ importer, profile ordering, finish tags and LOD.
const Kit = preload("res://native/architecture_mesh.gd")
const Parts = preload("res://native/morozov_facades/parts.gd")

func _initialize():
	var parts := Parts.new()
	for name in ["reveal","parapet","scupper"]:
		var last := 0
		for profile in ["mobile_far","mobile","pc"]:
			var data := parts.arrays(profile,name)
			var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			assert(v.size()==n.size() and v.size()==uv.size())
			assert(indices.size()>last and indices.size()%3==0)
			last = indices.size()
			var bounds := AABB(v[0],Vector3.ZERO)
			for i in v.size():
				assert(v[i].is_finite() and absf(n[i].length()-1.)<.001)
				assert(uv[i].is_finite() and uv[i].x>=Parts.CASING and uv[i].x<Parts.DECK+1)
				bounds = bounds.expand(v[i])
			for k in range(0,indices.size(),3):
				var a := indices[k]
				var b := indices[k+2]
				var c := indices[k+1]
				assert((v[b]-v[a]).cross(v[c]-v[a]).dot(n[a])>1.e-8)
				assert(absf((uv[b]-uv[a]).cross(uv[c]-uv[a]))>1.e-10)
				assert(floori(uv[a].x)==floori(uv[b].x) and floori(uv[a].x)==floori(uv[c].x))
			print(profile," ",name," tris=",indices.size()/3," ",bounds)
	for mobile in [false,true]:
		var m := Kit.new()
		m.lod_error = .105
		for face in 4:
			var basis := Basis(Vector3.UP,face*PI*.5)
			m.pose = Transform3D(basis,basis.z*10.)
			for part in ["reveal","parapet","scupper"]:
				parts.stamp(m,mobile,part,Vector3.ZERO,Color.WHITE)
		assert(m.distant.size()>0 and m.distant.size()<m.indices.size())
		var mesh := m.bake()
		assert(mesh.get_surface_count()==1 and mesh.surface_get_array_index_len(0)==m.indices.size())
		assert(mesh.get_aabb().size.x>22. and mesh.get_aabb().size.z>22.)
	print("FACADE_PARTS_PASS ",parts.sources.size()," imported modules")
	quit()

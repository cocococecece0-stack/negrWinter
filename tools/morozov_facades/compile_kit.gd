extends SceneTree
## Use this script's absolute path in an isolated Godot project containing the
## three imported GLBs. Only the indexed, UV-mapped ASCII parts go in Git.
const PROFILES := ["mobile_far","mobile","pc"]
const PARTS := ["Reveal","Parapet","Scupper"]

func _initialize():
	var args := OS.get_cmdline_user_args()
	assert(args.size()==1 and args[0].is_absolute_path())
	var dst := args[0]
	assert(DirAccess.make_dir_recursive_absolute(dst)==OK)
	var previous := {}
	for profile in PROFILES:
		var asset: PackedScene = load("res://"+profile+".glb")
		var model := asset.instantiate()
		for part in PARTS:
			var node := model.find_child(part,true,false) as MeshInstance3D
			assert(node and node.mesh and node.scale.is_equal_approx(Vector3.ONE))
			var out := dst.path_join(profile+"_"+part.to_lower()+".obj")
			var count := _write_obj(out,part,node.mesh)
			assert(count>previous.get(part,0))
			previous[part] = count
			print(profile," ",part," tris=",count," bounds=",node.mesh.get_aabb())
		model.free()
	print("FACADE_GLB_PASS ",PROFILES.size()*PARTS.size()," modules")
	quit()

func _write_obj(path: String, part: String, mesh: Mesh) -> int:
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file)
	file.store_line("# Morozov, metres, +Y up, +Z exterior. Authored in modules.py.")
	file.store_line("# Finish in integer U. Recover UV0.x as (fract(U)-0.5)*8.")
	file.store_line("o "+part)
	var first := 1
	var count := 0
	for n in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(n)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var tags: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		assert(verts.size()==uv.size() and verts.size()==tags.size() and normals.size()==verts.size())
		assert(not indices.is_empty() and indices.size()%3==0)
		file.store_line("# "+mesh.surface_get_material(n).resource_name)
		for i in verts.size():
			var v := verts[i]
			var normal := normals[i]
			var slot := roundi(tags[i].x)
			assert(slot>=11 and slot<=15 and is_equal_approx(tags[i].x,float(slot)))
			assert(v.is_finite() and normal.is_normalized() and uv[i].is_finite() and absf(uv[i].x)<3.99)
			file.store_line("v %.6f %.6f %.6f" % [v.x,v.y,v.z])
			file.store_line("vt %.7f %.7f" % [float(slot)+.5+uv[i].x*.125,1.-uv[i].y])
			file.store_line("vn %.6f %.6f %.6f" % [normal.x,normal.y,normal.z])
		for k in range(0,indices.size(),3):
			# Godot is clockwise. OBJ is counterclockwise.
			var x := indices[k]
			var y := indices[k+2]
			var z := indices[k+1]
			assert((verts[y]-verts[x]).cross(verts[z]-verts[x]).dot(normals[x])>1.e-8)
			assert(absf((uv[y]-uv[x]).cross(uv[z]-uv[x]))>1.e-9)
			var line := "f"
			for i in [first+x,first+y,first+z]: line += " %d/%d/%d" % [i,i,i]
			file.store_line(line)
			count += 1
		first += verts.size()
	file.close()
	return count

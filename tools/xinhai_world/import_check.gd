extends SceneTree
## Validate the actual reimported Godot arrays, not just the glTF manifest.
const ROOT := "res://assets/xinhai_world/"
const FAMILIES := ["lanterns","instruments","counters","station","express","tea","market"]

func _initialize():
	call_deferred("_run")

func _inspect(id: String) -> Dictionary:
	var packed := load(ROOT+id+".glb") as PackedScene
	var scene := packed.instantiate()
	var result := {}
	var total := 0
	for part in scene.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh = part.mesh
		assert(part.transform.is_equal_approx(Transform3D.IDENTITY))
		assert(not result.has(part.name))
		assert(mesh.get_surface_count()==1)
		var arrays := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var code: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var color: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		assert(indices.size()>0 and indices.size()%3==0)
		assert(v.size()==n.size() and v.size()*4==t.size() and v.size()==uv.size())
		assert(v.size()==code.size() and v.size()==color.size())
		var darkest := 1.
		for i in v.size():
			assert(v[i].is_finite() and uv[i].is_finite() and code[i].is_finite())
			assert(n[i].is_normalized() and is_finite(t[4*i]))
			assert(absf(code[i].x-roundf(code[i].x))<.025)
			assert(code[i].y>=-.002 and code[i].y<=1.002)
			darkest = minf(darkest,color[i].a)
		if part.name!="SafetyGlass": assert(darkest<.99)
		for k in range(0,indices.size(),3):
			var a := indices[k]
			var b := indices[k+1]
			var c := indices[k+2]
			assert((v[b]-v[a]).cross(v[c]-v[a]).length_squared()>1.0e-20,str(part.name))
		var triangles := indices.size()/3
		total += triangles
		result[part.name] = [triangles,mesh.get_aabb()]
		print("PROP ",id," ",part.name," triangles=",triangles," vertices=",v.size(),
			" min_AO=",snapped(darkest,.01)," bounds=",mesh.get_aabb())
	assert(total>0)
	print("IMPORT ",id," total=",total," parts=",result.size())
	scene.free()
	return result

func _run():
	for family in FAMILIES:
		var close := _inspect(family+"_mobile")
		var far := _inspect(family+"_mobile_far")
		var desktop := _inspect(family+"_pc")
		assert(close.size()==far.size() and close.size()==desktop.size())
		for id in close:
			assert(far[id][0]<close[id][0] and close[id][0]<=desktop[id][0],str(id))
			var size: Vector3 = close[id][1].size
			for other in [desktop[id],far[id]]:
				var shift: Vector3 = other[1].get_center()-close[id][1].get_center()
				assert(shift.length()<.025+size.length()*.05,str(id))
				assert((other[1].size-size).length()<.05+size.length()*.1,str(id))
	for pixels in [1024,2048]:
		for name in ["base","normal","orm"]:
			var path: String = ROOT+"loom_"+name+"_"+str(pixels)+".jpg"
			var tex := load(path) as Texture2D
			assert(tex.get_width()==pixels and tex.get_height()==pixels)
			var data := ConfigFile.new()
			assert(data.load(path+".import")==OK)
			assert(data.get_value("params","mipmaps/generate"))
			assert(data.get_value("params","compress/high_quality"))
			for format in ["astc","bptc"]:
				var file: String = data.get_value("remap","path."+format)
				assert(FileAccess.file_exists(file))
				assert(FileAccess.get_size(file)>pixels*pixels)
	print("PASS: Xinhai imported models, profiles, UVs, tangents, AO and VRAM formats")
	quit()

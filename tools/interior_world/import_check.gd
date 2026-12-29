extends SceneTree
## No readback. Inspect the imported render buffers and the actual resource recipes.
const ROOT := "res://assets/interior_world/"
var issues := []

func check(valid: bool, label: String):
	if not valid: issues.append(label)

func _initialize():
	for channel in ["diff","arm","nor_gl","tray_diff","tray_arm","tray_nor_gl"]:
		var path: String = ROOT+channel+".jpg"
		var plate: Texture2D = load(path)
		check(plate.get_size()==Vector2(1024,1024),channel+" atlas")
		var recipe := ConfigFile.new()
		check(recipe.load(path+".import")==OK,channel+" recipe")
		check(recipe.get_value("params","mipmaps/generate"),channel+" mips")
		check(recipe.get_value("params","compress/mode")==2,channel+" vram")
		check(recipe.has_section_key("remap","path.astc"),channel+" astc")
		if channel.ends_with("nor_gl"):
			check(recipe.get_value("params","compress/normal_map")==1 and not recipe.get_value("params","process/normal_map_invert_y"),"NormalGL")
	for family in ["","tray_"]:
		var counts := {}
		for variant in ["mobile","mobile_far","pc"]:
			var model: Node = load(ROOT+family+variant+".glb").instantiate()
			var parts := model.find_children("*","MeshInstance3D",true,false)
			check(parts.size()==(13 if family=="" else 4),"nodes")
			var triangles := 0
			var kinds := {}
			var darkest := 1.
			for ob in parts:
				var mesh: Mesh = ob.mesh
				check(mesh.get_surface_count()==1,str(ob.name)+" batches")
				var arrays := mesh.surface_get_arrays(0)
				var n: int = arrays[Mesh.ARRAY_VERTEX].size()
				check(arrays[Mesh.ARRAY_NORMAL].size()==n and arrays[Mesh.ARRAY_TANGENT].size()==4*n,str(ob.name)+" TBN")
				check(arrays[Mesh.ARRAY_TEX_UV].size()==n,str(ob.name)+" UV")
				if family=="":
					check(arrays[Mesh.ARRAY_COLOR].size()==n and arrays[Mesh.ARRAY_TEX_UV2].size()==n,str(ob.name)+" finish")
					for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV2]:
						kinds[roundi(uv.x)] = true
						darkest = minf(darkest,1.-2.*minf(uv.y,1.-uv.y))
				else:
					check(absf(mesh.get_aabb().position.y)<.002,str(ob.name)+" support")
				triangles += arrays[Mesh.ARRAY_INDEX].size()/3
			if family=="":
				for i in [0,1,2,4,5]: check(kinds.has(i),"missing atlas cell "+str(i))
				if variant!="mobile_far": check(darkest>.4 and darkest<.93,"corner AO "+str(darkest))
			counts[variant] = triangles
			print("IMPORT ",family,variant," ",parts.size()," meshes ",triangles," tris minAO=",darkest)
			model.free()
		check(counts.mobile_far<counts.mobile and counts.mobile<counts.pc,"tier progression")
	print("IMPORT_CHECK ",issues)
	quit(0 if issues.is_empty() else 1)

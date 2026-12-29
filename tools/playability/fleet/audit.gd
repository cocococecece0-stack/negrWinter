extends SceneTree
## Godot-imported attributes and instanced counts (the two front wheel
## resources each serve two axles). One visual LOD is visible at a time.
const ROOT := "res://assets/transport/pacific/"
func _initialize():
	for profile in ["mobile","pc","far"]:
		var imported: Node = load(ROOT+profile+".glb").instantiate()
		var count := 0
		var bounds := AABB()
		var parts := {}
		var zero := 0
		for node: MeshInstance3D in imported.find_children("*","MeshInstance3D",true,false):
			var mesh := node.mesh
			assert(not parts.has(node.name) and mesh.get_surface_count()==1)
			parts[node.name]=mesh
			var data := mesh.surface_get_arrays(0)
			var pos: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var norm: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
			assert(pos.size()==norm.size() and pos.size()==uv.size() and data[Mesh.ARRAY_TANGENT].size()==pos.size()*4)
			for j in pos.size():
				assert(pos[j].is_finite() and norm[j].is_normalized() and uv[j].is_finite())
			for j in range(0,idx.size(),3):
				var a := pos[idx[j]]
				if (pos[idx[j+1]]-a).cross(pos[idx[j+2]]-a).length_squared()<1e-20: zero+=1
			if not node.name.begins_with("Rim"):
				var aabb := mesh.get_aabb()
				if node.name=="Steer": aabb.position+=Vector3(-.379,.891,-.403)
				bounds=bounds.merge(aabb)
			else: assert(absf(mesh.get_aabb().size.y-.658)<.04)
			count+=idx.size()/3*(2 if node.name.begins_with("Rim") else 1)
		assert(parts.has_all(["Coach","LeafL","LeafR","Panes","RimL","RimR","LightL","LightR","Beam","Tail"]))
		if profile!="far": assert(parts.has_all(["InnerL","InnerR","Steer","Trim"]))
		assert(count<{"mobile":35000,"far":4000,"pc":83000}[profile])
		assert(bounds.size.x<=2.15 and bounds.size.z<4.5 and bounds.size.y<1.51)
		assert(zero==0)
		print(profile," imported ",parts.size()," parts, ",count," triangles, collapsed ",zero,", ",bounds)
		imported.free()
	for n in ["liner","liner_gl","liner_orm"]:
		var t: Texture2D = load(ROOT+n+".png")
		assert(t.get_size()==Vector2(1024,1024))
		var ini:=ConfigFile.new()
		assert(ini.load(ROOT+n+".png.import")==OK)
		assert(ini.get_value("params","mipmaps/generate") and ini.has_section_key("remap","path.astc") and ini.has_section_key("remap","path.bptc"))
		if n=="liner_gl": assert(ini.get_value("params","process/normal_map_invert_y"))
	print("PASS Pacific imported GLBs, UV/tangents and 1K maps")
	quit()

extends SceneTree

func _initialize():
	for group in ["winter","salon","dock","guild"]:
		var path: String = "res://assets/streetside/"+group
		for channel in ["_diff","_nor_gl","_arm"]:
			var plate := load(path+channel+".jpg") as Texture2D
			assert(plate.get_size()==Vector2(1024,1024))
			var cfg := ConfigFile.new()
			assert(cfg.load(path+channel+".jpg.import")==OK)
			assert(cfg.get_value("params","mipmaps/generate"))
			for codec in ["astc","bptc"]:
				var file = cfg.get_value("remap","path."+codec)
				assert(FileAccess.file_exists(file))
				assert(FileAccess.get_file_as_bytes(file).size()>1398000)
		var kit = load(path+".glb").instantiate()
		var nodes = kit.find_children("*","MeshInstance3D",true,false)
		assert(nodes.size()==8)
		for part in nodes:
			var mesh: Mesh = part.mesh
			assert(mesh.get_surface_count()==1)
			var box := mesh.get_aabb()
			var data := mesh.surface_get_arrays(0)
			print(group," ",part.name," ",mesh.surface_get_array_index_len(0)/3," ",box)
			assert(absf(box.position.y)<.002 and part.transform.is_equal_approx(Transform3D.IDENTITY))
			assert(data[Mesh.ARRAY_TANGENT].size()==4*data[Mesh.ARRAY_VERTEX].size())
			var tile: Vector2 = (data[Mesh.ARRAY_TEX_UV][0]*2.).floor()
			for uv in data[Mesh.ARRAY_TEX_UV]:
				assert((uv*2.).floor()==tile)
		kit.free()
	print("STOCK_PASS")
	quit()

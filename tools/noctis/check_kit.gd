extends SceneTree
## Imported data checks and a short draw pass. Does not read back pixels.
const Kit = preload("res://assets/noctis/kit.gd")
const Market = preload("res://native/noctis_market.gd")
const Arcade = preload("res://native/noctis_architecture.gd")
const Profiles := ["mobile","pc","mobile_far"]

func _initialize():
	call_deferred("_run")

func _run():
	var mat := Kit.Finish.material()
	var count := 0
	for entry in mat.shader.get_shader_uniform_list():
		var tex = mat.get_shader_parameter(entry.name)
		if entry.name=="irradiance":
			assert(tex is Texture2D and tex.get_size()==Vector2(1024,1024))
			continue
		if tex is Texture2D:
			assert(tex.get_width()==1024 and tex.get_image().has_mipmaps())
			count += 1
	for channel in ["diff","nor_gl","arm"]:
		var atlas: Texture2D = Kit.Finish.stock().get_shader_parameter(channel)
		assert(atlas.get_width()==1024 and atlas.get_image().has_mipmaps())
		count += 1
	for channel in ["diff","nor_gl","arm"]:
		var sheet: Texture2D = Kit.Finish.stock("atelier").get_shader_parameter(channel)
		assert(sheet.get_size()==Vector2(2048,1024) and sheet.get_image().has_mipmaps())
		count += 1
	assert(count==21)
	for family in ["ironwork","cargo","benches","peal","atelier"]:
		var records := {}
		for profile in Profiles:
			var source := (load(Kit.Finish.ROOT+family+"_"+profile+".glb") as PackedScene).instantiate()
			for node in source.find_children("*","MeshInstance3D",true,false):
				assert(node.transform.is_equal_approx(Transform3D.IDENTITY))
				var mesh: Mesh = node.mesh
				assert(mesh.get_surface_count()==1)
				var data := mesh.surface_get_arrays(0)
				var n: int = data[Mesh.ARRAY_VERTEX].size()
				var tris: int = data[Mesh.ARRAY_INDEX].size()/3
				assert(tris>0 and data[Mesh.ARRAY_TANGENT].size()==4*n)
				var minimum := 1.
				for j in n:
					assert(data[Mesh.ARRAY_NORMAL][j].is_normalized())
					assert(data[Mesh.ARRAY_TEX_UV][j].is_finite())
					var tag: Vector2 = data[Mesh.ARRAY_TEX_UV2][j]
					assert(tag.x>=31.99 and tag.x<48.01 and absf(tag.x-roundf(tag.x))<.02)
					minimum = minf(minimum,data[Mesh.ARRAY_COLOR][j].a)
				assert(minimum<.99)
				if not records.has(node.name): records[node.name]=[]
				records[node.name].append(tris)
			source.free()
		for key in records:
			var entry: Array = records[key]
			assert(entry.size()==3 and entry[2]<entry[0] and entry[0]<=entry[1],str(key))
			print(key," Mobile / PC / Far ",entry)
	var site := Node3D.new()
	root.add_child(site)
	Market.square(site,0)
	Arcade.workshop(site,0)
	Market.distant(site,0)
	var procession := Node3D.new()
	site.add_child(procession)
	Market.procession(procession)
	var total := 0
	for batch in procession.get_children():
		total += batch.multimesh.instance_count
		assert(batch.get_node("Near").multimesh.instance_count==batch.multimesh.instance_count)
	assert(total==82)
	var cam := Camera3D.new()
	site.add_child(cam)
	cam.position = Vector3(5,1.62,60)
	cam.look_at(Vector3(0,4,80))
	for i in 6: await process_frame
	print("PASS: Noctis kit, ",count," maps, ",total," pivots, ",RenderingServer.get_current_rendering_method())
	quit()

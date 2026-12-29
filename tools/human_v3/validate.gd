extends SceneTree
## Import and binding audit. Also exercises the skin shader on Vulkan with no capture.
const Walker = preload("res://native/aurelia_walker.gd")
const Wardrobe = Walker.Wardrobe
func _initialize(): call_deferred("_run")

func _run():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0,1.,-3.)
	camera.look_at(Vector3.UP)
	var actor := Walker.new()
	root.add_child(actor)
	actor.setup(Color.WHITE,0,"Winter")
	actor.set_process(false)
	for profile in ["mobile","mobile_far","pc"]:
		var low := 100000
		var high := 0
		var ids := {}
		for id in 17:
			actor.is_player = id==16
			actor.outfit = ["Winter","Office","Dock","Guild"][(id/4)%4]
			actor.identify(id%4)
			actor._lod(profile)
			assert(actor.person_id==id)
			assert(actor.rig_size==(11 if profile=="mobile_far" else 13))
			var suit := actor.worn
			assert(suit.skin.get_bind_count()==actor.rig_size and suit.mesh.get_surface_count()==1)
			var arrays := suit.mesh.surface_get_arrays(0)
			var count := int(arrays[Mesh.ARRAY_INDEX].size()/3.)
			low = mini(low,count)
			high = maxi(high,count)
			assert(not ids.has(suit.mesh.resource_path))
			ids[suit.mesh.resource_path] = true
			var box := suit.mesh.get_aabb()
			assert(absf(box.position.y)<.02 and box.end.y>1.71 and box.end.y<1.94)
			assert(arrays[Mesh.ARRAY_TANGENT]!=null)
			var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for k in range(0,w.size(),4):
				assert(absf(w[k]+w[k+1]+w[k+2]+w[k+3]-1.)<.002)
			var mat: ShaderMaterial = actor.garment.material_override
			var layers := ["sheet"] if profile=="mobile_far" else ["portrait","details","cloth"]
			for label in layers:
				var image: Texture2D = mat.get_shader_parameter(label)
				assert(image and image.get_width()<=1024)
				if profile!="pc": assert(not "_pc" in image.resource_path)
				if profile!="mobile_far":
					assert(mat.get_shader_parameter(label+"_gl") and mat.get_shader_parameter(label+"_orm"))
			actor.pose(.13*id,1.2)
			actor._apply(.04)
			if id==16 and DisplayServer.get_name()!="headless":
				for frame in 3: await RenderingServer.frame_post_draw
		assert(Wardrobe.recent.size()<=4)
		if profile=="mobile_far": assert(high<=2300)
		print(profile," identities ",ids.size()," triangles ",low,"..",high)
	actor.free()
	print("PASS 51 GLB binds, weights, LOD, material triples and reuse cap")
	quit()

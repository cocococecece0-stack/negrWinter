extends SceneTree
func _initialize(): call_deferred("_run")
func _run():
	var sizes := {}
	for area in 4:
		for kind in ["diff","gl","orm"]:
			var plate := load("res://assets/authentic/%d_%s.jpg"%[area,kind]) as Texture2D
			assert(plate and plate.get_width()==1536 and plate.get_height()==1536)
		for tier in ["mobile","mobile_far"]:
			var root_model: Node = load("res://assets/authentic/%d_%s.glb"%[area,tier]).instantiate()
			var total := 0
			var n := 0
			for ob: MeshInstance3D in root_model.find_children("*","MeshInstance3D",true,false):
				assert(ob.transform.is_equal_approx(Transform3D.IDENTITY))
				var mesh := ob.mesh
				assert(mesh.get_surface_count()==1)
				var arrays := mesh.surface_get_arrays(0)
				for a in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_TANGENT,Mesh.ARRAY_NORMAL]:
					assert(arrays[a]!=null)
				var box := mesh.get_aabb()
				var count: int = arrays[Mesh.ARRAY_INDEX].size()/3
				for st in arrays[Mesh.ARRAY_TEX_UV]: assert(st.x>=0. and st.x<=1. and st.y>=0. and st.y<=1.)
				if str(ob.name).begins_with("Craft"):
					n+=1
					assert(absf(box.position.y)<.045)
					if tier=="mobile": sizes[ob.name]=box
					elif box.size.distance_to(sizes[ob.name].size)>.075: print("LOD delta ",ob.name," ",box," from ",sizes[ob.name])
				print("BUDGET ",ob.name," ",tier," ",count," ",box)
				total+=count
			assert(n==16)
			root_model.free()
			print("KIT ",area," ",tier," ",total)
	assert(sizes.size()==64)
	print("AUTHENTIC_IMPORT_PASS")
	quit()

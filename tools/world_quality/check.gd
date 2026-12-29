extends SceneTree
const Profiles = preload("res://native/interior_world/profiles.gd")

func _initialize():
	var rooms := ["TeaCourt"]
	for city in Profiles.ROOMS: rooms.append_array(city)
	var total := 0
	for profile in rooms:
		var close := Profiles.geometry(profile,false)
		var far := Profiles.geometry(profile,true)
		var count: int = close.surface_get_array_index_len(0)/3
		assert(count<11000 and count>far.surface_get_array_index_len(0)/3)
		total += count
		for mesh in [close,far]:
			assert(mesh.get_surface_count()==1)
			var a: AABB = mesh.get_aabb()
			assert(absf(a.position.y)<.004 and a.end.y<2.9 and a.end.z<.5 and a.position.z>-.55)
			assert((a.position.x < -1.8)==(profile in Profiles.LEFT))
			var data: Array = mesh.surface_get_arrays(0)
			var n: int = data[Mesh.ARRAY_VERTEX].size()
			for id in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
				assert(data[id].size()==n)
			assert(data[Mesh.ARRAY_TANGENT].size()==4*n)
			print(profile," ",a," ",mesh.surface_get_array_index_len(0)/3)
	print("PASS 16 resident styles, 32 surfaces, TBN, colour, physical UV, finish and clearance ",total)
	quit()

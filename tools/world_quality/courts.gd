extends SceneTree
const Arch = preload("res://native/noctis_architecture.gd")

func _initialize():
	var profiles := {}
	for i in 3:
		var body := Node3D.new()
		Arch.court(body,i)
		for n in ["CourtArcades","HangingCitadel"]:
			var m: Mesh = body.get_node(n).mesh
			assert(m.get_surface_count()==1)
			assert(m.surface_get_array_index_len(0)<=3*(6400 if n=="CourtArcades" else 920))
			if n=="CourtArcades": profiles[hash(m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])] = true
			print(i," ",n," ",m.surface_get_array_index_len(0)/3)
		body.free()
	assert(profiles.size()==3)
	print("PASS three distinct court meshes within triangle budgets")
	quit()

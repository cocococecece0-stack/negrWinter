extends SceneTree
const Kit=preload("res://native/world/details/kit.gd")
func _initialize():
	var node:=Kit.new()
	node.configure("Probe",0,["supply","frontage","contact","tower","exchange","winter","wayside","lock","restoration"])
	for key in ["Clay","Pail","Plywood","Granite","Shrine","Loggia","Lattice","Capstan","Canopy","ForgeRib","Oven","Coffee","Mile","LanternChip","ParapetBreach","CabinetWorks","FloePatch"]:
		assert(node.model.has(key) and node.model.has(key+"Far"),key)
	var tris:=0
	for key in node.model:
		var m:Mesh=node.model[key]
		assert(m.get_surface_count()==1)
		var a:=m.surface_get_arrays(0)
		for channel in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_TANGENT]:
			assert(a[channel]!=null,key)
		if key in ["Pail","Plywood","Clay"]:
			assert(absf(m.get_aabb().position.y)<.002)
			assert(m.surface_get_array_index_len(0)>node.model[key+"Far"].surface_get_array_index_len(0))
		tris+=m.surface_get_array_index_len(0)/3
	print("KITS ",node.model.size()," meshes both LODs ",tris," indexed triangles")
	node.free()
	quit()

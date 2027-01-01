extends "res://tools/interior_world/residences.gd"
## Counts inside the actual scene lease, before culling. These are not
## renderer draw calls. --measure additionally samples the game viewport.
func sample(tag:String):
	if not tag in A.BOOK.ROOMS: return
	var r=stream.active
	var triangles:=0
	var surfaces:=0
	for part in r.find_children("*","GeometryInstance3D",true,false):
		var mesh:Mesh
		var count:=1
		if part is MeshInstance3D: mesh=part.mesh
		elif part is MultiMeshInstance3D and part.multimesh:
			mesh=part.multimesh.mesh
			count=part.multimesh.instance_count
		if not mesh: continue
		for i in mesh.get_surface_count():
			var data:=mesh.surface_get_arrays(i)
			if not data: continue
			var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			triangles+=count*(indices.size() if not indices.is_empty() else data[Mesh.ARRAY_VERTEX].size())/3
			surfaces+=1
	var bulbs:=0
	for lamp in r.find_children("*","Light3D",true,false):
		if lamp.is_visible_in_tree(): bulbs+=1
	print("LEASE ",tag," triangles=",triangles," surfaces=",surfaces," lights=",bulbs," child_nodes=",r.find_children("*","",true,false).size()," cameras=",r.find_children("*","Camera3D",true,false).size()," subviewports=",r.find_children("*","SubViewport",true,false).size())
	super.sample(tag)

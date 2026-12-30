extends SceneTree
const Street=preload("res://native/transport/garage/street.gd")
func _initialize():
	var total:=0
	for id in Street.Axles:
		var bounds: AABB
		var tris: Array[int]=[]
		for tier in ["mobile","pc","far"]:
			var mesh:=Street.mesh(id,tier)
			assert(mesh.get_surface_count()==1)
			var box:=mesh.get_aabb()
			if tier=="mobile": bounds=box
			assert((box.position-bounds.position).length()<.015 and (box.end-bounds.end).length()<.015)
			var v:=mesh.surface_get_arrays(0)
			var wheel: Array[int]=[0,0,0,0]
			var low: Array[float]=[1.,1.,1.,1.]
			assert(v[Mesh.ARRAY_TANGENT]!=null and v[Mesh.ARRAY_TEX_UV]!=null)
			for i in v[Mesh.ARRAY_VERTEX].size():
				var pos: Vector3=v[Mesh.ARRAY_VERTEX][i]
				var tag: Vector2=v[Mesh.ARRAY_TEX_UV2][i]
				assert(pos.is_finite() and tag.x>0. and tag.x<1.)
				if absf(tag.y-.5)<.21: continue
				assert((tag.y<.5)==(pos.z<0.))
				var j:=int(pos.x>0.)+2*int(pos.z>0.)
				wheel[j]+=1
				low[j]=minf(low[j],pos.y)
			assert(wheel.min()>4 and low.max()<.012 and low.min()>-.012)
			tris.append(mesh.surface_get_array_index_len(0)/3)
			total+=1
		print(id," ",tris)
	print("PASS ",total," street meshes, one surface each, stable LOD and four tyre sets")
	quit()

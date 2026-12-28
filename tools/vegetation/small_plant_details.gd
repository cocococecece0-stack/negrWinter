extends SceneTree
## Production mesh/instances. Test actual dimensions and bend data, no rendered images.
const Sedge = preload("res://native/vegetation/sedge.gd")

func _initialize():
	var before := -1.
	var counts := PackedInt32Array()
	for site in 4:
		var patch := Node3D.new()
		var coords: Array[Vector3] = [Vector3.ZERO,Vector3(1.,0.,2.)]
		var plant := Sedge.batch(patch,site,coords,30.)
		var mesh := plant.multimesh.mesh
		assert(mesh.get_surface_count()==1 and plant.multimesh.instance_count==2)
		assert(mesh==Sedge._tuft(site)) # two live beds share one GPU resource
		var arr := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var ind: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		assert(not ind.is_empty() and ind.size()<=51*3)
		counts.append(ind.size()/3)
		var bb := mesh.get_aabb()
		assert(bb.size.y>.16 and bb.size.y<.7 and absf(bb.position.y)<.001)
		assert(site==0 or absf(bb.size.y-before)>.016)
		before = bb.size.y
		var roots := 0
		var tips := 0
		for i in verts.size():
			assert(uvs[i].y>=0. and uvs[i].y<=1.)
			if verts[i].y<.001:
				roots+=1
				assert(uvs[i].y==0.)
			elif uvs[i].y>.995: tips+=1
		assert(roots>=18 and tips>=10)
		for i in range(0,ind.size(),3):
			var p: Vector3 = verts[ind[i]]
			assert((verts[ind[i+1]]-p).cross(verts[ind[i+2]]-p).length_squared()>1e-12)
		assert(plant.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		print("SITE ",site," size=",bb.size," roots=",roots," tips=",tips," tris=",counts[-1])
		patch.free()
	assert(counts==PackedInt32Array([48,51,51,42]))
	print("PASS small planting forms; contact roots and mobile geometry budget")
	quit()
